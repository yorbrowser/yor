// Where an extension's popup was dragged to is kept: one place for those under a button, another for those opened with no button,
// at the window's corner (#2434; popup_frame.cc, DesktopExtensionLook).
import { go, page, pages, picture, quit, real, sleep, start, target, test, until } from "./browser.mjs";

pages["/one"] = "<title>Page One</title><h1>One</h1>";
const folder = new URL("extension", import.meta.url).pathname;

// promise: #2434
test("popup_place_test", async () => {
  const ui = await start("--window-size=900,640", `--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  await page("/one");
  const worker = await until("its worker runs", () => target((url) => url.endsWith("/worker.js")));
  const tile = "document.querySelector('[aria-label=\"Cra test\"]')";
  const shown = () => target((url) => url.endsWith("/popup.html"));
  const opened = async (what) => {
    const popup = await until(what, shown);
    await sleep(700);
    return popup.eval("[screenX, screenY]");
  };
  const closed = async () => {
    await real("tap Escape");
    await until("Esc closes it", async () => !(await shown()));
  };
  const corner = async () => { await worker.eval("chrome.action.openPopup()"); return opened("one the extension opens"); };
  const button = async () => {
    if (!(await ui.eval(`!!${tile}`))) await ui.eval("document.querySelector('.sites').click()");
    await until("the Site Control Center lists it", () => ui.eval(`${tile}?.querySelector("img")?.naturalWidth === 56`));
    await sleep(300);
    const at = await ui.eval(`(() => { const r = ${tile}.getBoundingClientRect(); return [r.x + r.width / 2 + screenX + (outerWidth - innerWidth) / 2, r.y + r.height / 2 + screenY + (outerHeight - innerHeight) / 2].map(Math.round); })()`);
    await real(`click ${at[0]} ${at[1]}`);
    return opened("one a click opens");
  };
  // By its title bar, 34 high, clear of the lights.
  const drag = async ([x, y], [dx, dy]) => {
    const from = [x + 130, y + 17], to = [from[0] + dx, from[1] + dy];
    await real(`drag ${from.join(" ")} ${to.join(" ")}`);
    await sleep(300);
    await real(`release ${to.join(" ")}`);
    await sleep(400);
  };
  const is = (what, [x, y], [ax, ay]) => {
    if (Math.abs(x - ax) > 3 || Math.abs(y - ay) > 3) throw new Error(`${what}: at ${x}, ${y}, not ${ax}, ${ay}`);
    console.log(`ok: ${what}`);
  };

  const first = await corner();
  picture("corner");
  await drag(first, [140, 90]);
  picture("dragged");
  await closed();
  const under = await button();
  picture("button");
  await closed();
  is("one at the corner opens where that one was left", await corner(), [first[0] + 140, first[1] + 90]);
  await closed();
  is("one under the button still opens there", await button(), under);
  await drag(under, [70, 60]);
  await closed();
  is("and where it was left once it is dragged", await button(), [under[0] + 70, under[1] + 60]);
  await closed();
  is("which leaves the corner's alone", await corner(), [first[0] + 140, first[1] + 90]);
  await closed();
  await quit();
});
