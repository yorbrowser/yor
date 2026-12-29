// What an extension deletes of Chromium's history leaves Yor's own too: the archive no longer has the page (history.cc,
// Shell+HistoryDeletions.swift). One page first, then a time that ended before now, then everything.
import { mkdirSync, writeFileSync } from "node:fs";
import { go, inPlace, out, page, pages, picture, quit, real, site, start, target, test, until } from "./browser.mjs";

const names = ["walrus", "narwhal", "beluga", "orca"];
for (const name of names) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1>`;
const folder = `${out}/forgets`;
mkdirSync(folder);
writeFileSync(`${folder}/manifest.json`, JSON.stringify({ manifest_version: 3, name: "Forgets", version: "1", permissions: ["history"], background: { service_worker: "worker.js" } }));
writeFileSync(`${folder}/worker.js`, "chrome.runtime.onInstalled.addListener(() => {});");

// Visited often, so the bar has its page before its archived tab.
writeFileSync(`${out}/data/history.json`, JSON.stringify([{ url: `${site}/orca`, title: "orca", lastVisit: "2026-11-19T08:00:00Z", visitCount: 20, profiles: ["default"] }]));

test("history_deleted_test", async () => {
  const ui = await start(`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const worker = await until("its worker runs", () => target((url) => url.startsWith("chrome-extension://") && url.endsWith("/worker.js")));
  for (const name of names) {
    await real("tap Control_L+t");
    await go(ui, `/${name}`);
    await inPlace(ui, await page(`/${name}`));
  }
  const known = () => worker.eval(`chrome.history.search({ text: "" }).then((all) => all.map((p) => p.url).join(" "))`);
  await until("Chromium remembers them", async () => { const all = await known(); return names.every((name) => all.includes(`/${name}`)); });
  for (const name of names) {
    await send({ do: "closeTab", id: await ui.eval(`[...document.querySelectorAll("nav [data-row]")].find((r) => r.textContent.includes("${name}")).dataset.row`) });
  }
  // The bar's own cross takes the page out of the history and leaves its archived tab, as Cra's does.
  await real("tap Control_L+t");
  await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "orca" });
  await until("its row goes with its cross", async () => {
    const row = await ui.eval(`[...document.querySelectorAll(".bar .row")].findIndex((r) => r.textContent.includes("/orca") && !r.textContent.includes("Archived"))`);
    if (row < 0) throw new Error("no row");
    await send({ do: "barHover", n: row, x: Math.random() * 100, y: 1 });
    return ui.eval(`(() => { const cross = document.querySelector('.bar .row button'); cross?.click(); return !!cross; })()`);
  });
  await until("Chromium no longer has it", async () => !(await known()).includes("/orca"));
  await real("tap Escape");
  await send({ do: "library", title: "show", url: "archive" });
  const archived = async (want, what) => until(what, async () => {
    const got = await ui.eval(`${JSON.stringify(names)}.filter((name) => document.body.textContent.includes(name)).join(" ")`);
    if (got !== want) throw new Error(`"${got}"`);
    return true;
  });
  await archived("walrus narwhal beluga orca", "the archive has all four");
  await worker.eval(`chrome.history.deleteUrl({ url: "${site}/narwhal" })`);
  await archived("walrus beluga orca", "the page the extension deletes leaves it");
  picture("one");
  // A time in the middle (#2934): the page that was only there then goes, the ones before and after stay.
  await worker.eval(`chrome.history.getVisits({ url: "${site}/walrus" }).then((all) => chrome.history.deleteRange({ startTime: Math.min(...all.map((v) => v.visitTime)) - 1, endTime: Math.max(...all.map((v) => v.visitTime)) + 1 }))`);
  await archived("beluga orca", "a page of the time the extension deletes leaves it too, and no other");
  await worker.eval("chrome.history.deleteAll()");
  await archived("", "and all of it with all of them");
  await quit();
});
