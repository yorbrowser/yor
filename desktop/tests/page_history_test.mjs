// Each tab's back and forward list in the real browser (#273): Back still goes where it went after Unload Tab, after the tab was
// closed and opened again, and after a restart; the tab opens where it was, with no other page asked for first.
import { existsSync, readdirSync } from "node:fs";
import { ended, go, list, opened, out, page, pages, quit, real, shown, site, sleep, start, Target, test, until } from "./browser.mjs";

const steps = ["one", "two", "three"];
for (const [n, name] of steps.entries()) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1><input id=field>${steps[n + 1] ? `<p><a id=on href="/${steps[n + 1]}">on</a>` : ""}`;
pages["/other"] = `<title>other</title><h1>other</h1>`;
pages["/secret"] = `<title>secret</title><h1>secret</h1>`;

test("page_history_test", async () => {
  let ui = await start();
  const perform = (title) => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify({ do: "perform", title }))})`);
  const seen = async (path) => { const p = await page(path); await until(`${path} is the tab's`, async () => (await shown(ui)) === path.slice(1)); return p; };
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`);
  /** The tab is on /three, and /two and /one are behind it; `asked`: what was opened for it. */
  const goesBack = async (when, since) => {
    (await seen("/three")).socket.close();
    const asked = opened.slice(since).map((a) => a.replace(/^[^/]*/, ""));
    if (asked.filter((a) => steps.includes(a.slice(1))).join() !== "/three") throw new Error(`${when}, it asked for ${asked}`);
    await perform("goBack");
    (await seen("/two")).socket.close();
    await perform("goBack");
    (await seen("/one")).socket.close();
    await perform("goForward");
    (await seen("/two")).socket.close();
    await perform("goForward");
    (await seen("/three")).socket.close();
    console.log(`ok: ${when}, Back and Forward go where they went`);
  };

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  await (await seen("/one")).click("#on");
  await (await seen("/two")).click("#on");
  (await seen("/three")).socket.close();

  let since = opened.length;
  await perform("unloadTab");
  await until("Unload Tab leaves it", async () => (await shown(ui)) !== "three");
  await sleep(500);
  await row("three");
  await goesBack("after Unload Tab", since);

  since = opened.length;
  await real("tap Control_L+w");
  await until("Ctrl+W closes it", () => ui.eval(`![...document.querySelectorAll("nav .title")].some((e) => e.textContent === "three")`));
  await real("tap Control_L+Shift_L+t");
  await goesBack("closed and opened again", since);

  // Typed in and left at once: the last word counts.
  const three = await page("/three");
  await three.click("#field");
  await three.send("Input.insertText", { text: "a letter" });
  await real("tap x");
  three.socket.close();
  since = opened.length;
  await real("down Control_L"); await real("tap q"); await sleep(300); await real("tap q"); await real("up Control_L");
  await ended();
  ui = await start();
  await until("what was typed is there after a restart", async () => (await (await page("/three")).eval(`document.querySelector("#field").value`)) === "a letterx");
  await goesBack("after a restart", since);

  // Nothing of an incognito page is written.
  const files = () => (existsSync(`${out}/data/PageHistory`) ? readdirSync(`${out}/data/PageHistory`).filter((f) => f.endsWith(".json")).sort().join() : "");
  await sleep(2500);
  const before = files();
  if (!before) throw new Error("no list was written");
  await perform("newIncognitoWindow");
  const incognito = await until("an incognito window", async () => {
    for (const t of (await list()).filter((t) => t.url.startsWith("chrome://yor"))) {
      const other = await Target.open(t.webSocketDebuggerUrl);
      if (await other.eval(`!!document.querySelector(".bar input")`)) return other;
      other.socket.close();
    }
  });
  await go(incognito, "/secret");
  (await page("/secret")).socket.close();
  await sleep(2500);
  if (files() !== before) throw new Error(`a list was written for ${site}/secret`);
  console.log("ok: an incognito page's is not written");
  await quit();
});
