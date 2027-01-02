// Delete browsing data in the real browser, with a tab unloaded: its Back and Forward list goes as an open tab's does.
import { existsSync, readdirSync } from "node:fs";
import { go, opened, out, page, pages, picture, quit, real, shown, sleep, start, target, test, until } from "./browser.mjs";

for (const [name, next] of [["one", "two"], ["two", "three"], ["three"], ["four", "five"], ["five"]]) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1>${next ? `<a id=on href="/${next}">on</a>` : ""}`;

test("clear_unloaded_test", async () => {
  const ui = await start("--window-size=1000,800");
  const perform = (title) => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify({ do: "perform", title }))})`);
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`);
  const seen = async (path) => { const p = await page(path); await until(`${path} is the tab's`, async () => (await shown(ui)) === path.slice(1)); return p; };
  const on = async (path) => { const p = await seen(path); await p.click("#on"); p.socket.close(); };
  const open = async (text) => { await real("tap Control_L+t"); await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`)); await ui.send("Input.insertText", { text }); await sleep(500); await real("tap Return"); };
  const lists = () => (existsSync(`${out}/data/PageHistory`) ? readdirSync(`${out}/data/PageHistory`).filter((f) => f.endsWith(".json")).length : 0);

  for (const steps of [["/one", "/two", "/three"], ["/four", "/five"]]) {
    await real("tap Control_L+t");
    await go(ui, steps[0]);
    for (const step of steps.slice(0, -1)) await on(step);
    (await seen(steps.at(-1))).socket.close();
  }
  await row("three");
  await seen("/three").then((p) => p.socket.close());
  await perform("unloadTab");
  await until("Unload Tab leaves it", async () => (await shown(ui)) !== "three");
  await until("its list is kept in a file", async () => lists() > 0);
  await sleep(2500);

  await open("chrome://settings/clearBrowserData");
  const settings = await until("Delete browsing data", async () => { const found = await target((url) => url.startsWith("chrome://settings")); if (found && (await found.eval(`document.readyState === "complete"`))) return found; found?.socket.close(); });
  await sleep(1500);
  picture("clear");
  await until("its button is pressed", () => settings.eval(`(() => {
    const all = (root) => [...root.querySelectorAll("*")].flatMap((e) => [e, ...(e.shadowRoot ? all(e.shadowRoot) : [])]);
    const button = all(document).find((e) => e.id === "deleteButton" && !e.disabled && e.getBoundingClientRect().width);
    button?.click();
    return !!button;
  })()`));
  settings.socket.close();
  await sleep(3000);

  for (const [name, before] of [["three", "/two"], ["five", "/four"]]) {
    await row(name);
    (await seen(`/${name}`)).socket.close();
    const times = opened.length;
    picture(name);
    await perform("goBack");
    await sleep(2000);
    if ((await shown(ui)) !== name || opened.slice(times).some((a) => a.endsWith(before))) throw new Error(`${name} went back to ${await shown(ui)}`);
    console.log(`ok: nothing is behind ${name}`);
  }
  await quit();
});
