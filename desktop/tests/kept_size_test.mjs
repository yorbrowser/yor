// Settings and a Little Window open at their own size in a data folder whose last window was maximized, as Chromium remembers it.
import { mkdirSync, writeFileSync } from "node:fs";
import { list, out, quit, sleep, start, Target, test, until } from "./browser.mjs";

// Wine ends a program whose window is made maximized: own_size_test is its.
if (process.argv[2].endsWith("yor-in-wine")) { console.log("not here"); process.exit(0); }
process.env.CRA_PANELS = "1";
process.env.PLACED = "0";
mkdirSync(`${out}/data/Chromium/Default`, { recursive: true });
writeFileSync(`${out}/data/Chromium/Default/Preferences`, JSON.stringify({ browser: { window_placement: { left: 20, top: 20, right: 1220, bottom: 780, maximized: true, work_area_left: 0, work_area_top: 0, work_area_right: 1280, work_area_bottom: 1024 } } }));
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));

test("kept_size_test", async () => {
  const main = await start(...(process.env.WAYLAND_DISPLAY ? ["--ozone-platform=wayland"] : []));
  await sleep(1000);
  const whole = await main.eval("[innerWidth, innerHeight]");
  console.log(`ok: the browser's window is ${whole}`);
  for (const [title, width, height] of [["settings", 864, 650], ["newLittleWindow", 490, 329]]) {
    const known = (await interfaces()).map((t) => t.id);
    await main.eval(`craEngine.send(${JSON.stringify(JSON.stringify({ do: "perform", title }))})`);
    let ui;
    await until(`${title} opens`, async () => { const t = (await interfaces()).find((t) => !known.includes(t.id)); return t && (ui = await Target.open(t.webSocketDebuggerUrl)); });
    await sleep(1200);
    const has = await ui.eval("[innerWidth, innerHeight]");
    // Windows keeps the edges a window is resized by out of its page.
    if (Math.abs(has[0] - width) > 16 || Math.abs(has[1] - height) > 16) throw new Error(`${title} opens at ${has}`);
    console.log(`ok: at ${has}`);
    await ui.eval(`craEngine.send('{"do":"closeWindow"}')`);
    await until("and closes", async () => (await interfaces()).length === known.length);
  }
  await quit();
});
