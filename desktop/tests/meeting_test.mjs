// Live Calendar's next meeting in the real browser (#3093): a row under the favorites, whose click opens the event in the favorite, Join
// the call in a tab, and ✕ puts it away for good. The calendar is this test's own.
import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { createServer } from "node:https";
import { list, out, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

execFileSync("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=calendar.google.com", "-keyout", `${out}/key.pem`, "-out", `${out}/cert.pem`], { stdio: "ignore" });
const at = (minutes) => new Date(Date.now() + minutes * 60000).toISOString().replace(/\.\d+Z/, "Z");
const event = (n, name, from, to) => ({ id: `${n}`, summary: name, htmlLink: `https://calendar.google.com/calendar/event?eid=${n}`, hangoutLink: `https://calendar.google.com/call/${n}`, start: { dateTime: at(from) }, end: { dateTime: at(to) } });
let events = [event(1, "Stand-up", -1, 30)];
const server = createServer({ key: readFileSync(`${out}/key.pem`), cert: readFileSync(`${out}/cert.pem`) }, (request, response) => {
  response.setHeader("Content-Type", "text/html");
  response.end(request.url.endsWith("/embed") ? `<title>Embed</title><script>window.gapi = { client: { request: () => Promise.resolve({ result: { items: ${JSON.stringify(events)} } }) } };</script>` : `<title>Calendar ${request.url}</title>`);
});

test("meeting_test", async () => {
  await new Promise((ready) => server.listen(0, "127.0.0.1", ready));
  const ui = await start(`--host-resolver-rules=MAP calendar.google.com 127.0.0.1:${server.address().port}`, "--ignore-certificate-errors");
  const tile = ".favorites button[data-tile]", row = "document.querySelector('[data-meeting]')";
  const urls = async () => (await list()).filter((t) => t.type === "page").map((t) => t.url);
  await until("a new tab", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "https://calendar.google.com/calendar/u/0/r" });
  await sleep(300);
  await ui.key("Enter", 13);
  await until("the calendar opens", () => ui.eval(`!!document.querySelector("nav .row.selected .title")?.textContent.includes("Calendar")`));
  await ui.click("nav .row.selected", "right");
  await until("its menu makes it a favorite", () => ui.eval(`(() => { const b = [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim() === "Add to Favorites"); b?.click(); return !!b; })()`));
  await until("the meeting is a row", () => ui.eval(`${row}?.textContent.includes("Stand-up")`));
  await sleep(400);
  picture("row");
  const place = await ui.eval(`(() => { const box = (e) => e.getBoundingClientRect(), m = box(${row}), f = box(document.querySelector("${tile}")), h = box(document.querySelector("h1")); return { under: m.y >= f.bottom, over: m.bottom <= h.y + 1, height: m.height, card: !!document.querySelector(".sitePreview") }; })()`);
  if (!place.under || !place.over || place.height > 60 || place.card) throw new Error(`where it is: ${JSON.stringify(place)}`);
  console.log("ok: under the favorites, over the space's name");
  /** As a person's pointer. */
  const press = async (selector) => { const spot = await ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`); await real(`move ${spot}`); await sleep(200); await real(`click ${spot}`); };

  await press("[data-meeting] .title");
  await until("its event opens in the favorite", async () => (await ui.eval(`!!document.querySelector("${tile}.selected")`)) && (await urls()).includes("https://calendar.google.com/calendar/event?eid=1"));
  if (!(await ui.eval(`!!${row}`))) throw new Error("the row went");
  await press("[data-meeting] .join");
  await until("Join opens the call in a tab", async () => (await urls()).includes("https://calendar.google.com/call/1"));
  await until("and the row goes", () => ui.eval(`!${row}`));
  picture("joined");

  // Another one, put away.
  events = [event(2, "Review", -1, 30)];
  const refresh = async () => { await ui.click(tile, "right");
    await until("Live Calendar ▸ Refresh", () => ui.eval(`(() => { const of = (name) => [...document.querySelectorAll("[role=menuitem]")].find((e) => e.textContent.trim().startsWith(name)); const r = of("Refresh"); if (r) { r.click(); return true; } of("Live Calendar")?.click(); return false; })()`)); };
  await refresh();
  await until("the next meeting has its row", () => ui.eval(`${row}?.textContent.includes("Review")`));
  const calls = (await urls()).length;
  // ✕ comes under the pointer.
  const over = await ui.eval(`(() => { const r = document.querySelector("[data-meeting] .title").getBoundingClientRect(); return [screenX + r.x + 10, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  await real(`move ${over}`);
  await until("✕ is there", () => ui.eval(`document.querySelector("[data-meeting] .dismiss").offsetWidth > 0`));
  await press("[data-meeting] .dismiss");
  await until("✕ puts it away", () => ui.eval(`!${row}`));
  await refresh();
  await sleep(2500);
  if (await ui.eval(`!!${row}`)) throw new Error("it came back");
  if ((await urls()).length !== calls) throw new Error("✕ opened something");
  console.log("ok: for good");
  await quit();
  server.close();
});
