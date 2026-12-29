// Settings and a Little Window keep their own size while the browser's window is maximized, and after a restart.
// scripts/test-desktop-tiling.sh <package> <folder> labwc runs this on a Wayland desktop.
import { list, out, quit, sleep, start, Target, test, until } from "./browser.mjs";

process.env.CRA_PANELS = "1";
process.env.PLACED = "0";
const wayland = !!process.env.WAYLAND_DISPLAY;
const interfaces = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));
const size = (ui) => ui.eval("[innerWidth, innerHeight].join()");

test("own_size_test", async () => {
  let main = await start(...(wayland ? ["--ozone-platform=wayland"] : []));
  const send = (order) => main.eval(`craEngine.send(${JSON.stringify(JSON.stringify(order))})`);
  /** The size a window opens at, once it is still. */
  const opens = async (what, order) => {
    const known = (await interfaces()).map((t) => t.id);
    await send(order);
    let ui;
    await until(`${what} opens`, async () => { const t = (await interfaces()).find((t) => !known.includes(t.id)); return t && (ui = await Target.open(t.webSocketDebuggerUrl)); });
    await sleep(1200);
    const has = await size(ui);
    await ui.eval(`craEngine.send('{"do":"closeWindow"}')`);
    await until("and closes", async () => (await interfaces()).length === known.length);
    return has;
  };
  const windows = [["Settings", { do: "perform", title: "settings" }], ["a Little Window", { do: "perform", title: "newLittleWindow" }]];
  const own = [];
  for (const [what, order] of windows) own.push(await opens(what, order));
  const shape = await size(main);
  await send({ do: "zoomWindow" });
  await until("the browser's window is maximized", async () => (await size(main)) !== shape);
  await sleep(500);
  const same = async (when) => {
    for (const [i, [what, order]] of windows.entries()) {
      const has = await opens(`${what}, ${when},`, order);
      if (has !== own[i]) throw new Error(`${what}, ${when}, opens at ${has}, and at ${own[i]} when the browser's window is not maximized`);
    }
  };
  await same("over it");
  await quit();
  // Wine ends a program whose window is made maximized, as the browser's own is from here on.
  if (process.argv[2].endsWith("yor-in-wine")) return;
  main = await start(...(wayland ? ["--ozone-platform=wayland"] : []));
  await sleep(1000);
  console.log(`ok: the browser's window comes back at ${await size(main)}`);
  await same("after a restart");
  console.log(`ok: at ${own.join(" and ")}, each time; the browser's window was ${shape}, then ${await size(main)}`);
  await quit();
});
