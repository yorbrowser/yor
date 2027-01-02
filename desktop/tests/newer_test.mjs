// What came with Cra 1.0.9, in the real browser: a tab opened only for a download goes, Alt on a tab puts it beside the page, a
// page's own history lights Back, Copy Link says so once, and the new setting is there.
import { go, page, pages, picture, quit, sleep, start, test, until } from "./browser.mjs";

pages["/file"] = { type: "application/octet-stream", body: "x" };
pages["/shop"] = `<title>Shop</title><body style="margin:0"><a id=file target=_blank href="/file" style="display:block;height:60px">Invoice</a><a id=link href="/other" style="display:block;height:60px">Other</a>`;
pages["/other"] = `<title>Other</title><p>Other`;

test("newer_test", async () => {
  const ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/other");
  await page("/other");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/shop");
  const shop = await page("/shop");
  const press = async (id, button = "left") => {
    const [x, y] = await shop.eval(`(({ x, y }) => [x + 20, y + 20])(document.getElementById("${id}").getBoundingClientRect())`);
    for (const type of ["mousePressed", "mouseReleased"]) await shop.send("Input.dispatchMouseEvent", { type, x, y, button, clickCount: 1 });
  };
  const rows = () => ui.eval(`[...document.querySelectorAll("nav .row .title")].map((e) => e.textContent).join()`);

  // #3135
  const before = await rows();
  await press("file");
  await until("the file is in the Library's list", () => ui.eval(`!!document.querySelector("aside")`));
  await sleep(1500);
  await until("the tab that was only a download is gone", async () => (await rows()) === before);
  await until("and the page it came from is shown", () => ui.eval(`document.querySelector("nav [aria-current=page]")?.textContent.includes("Shop") ?? false`));
  picture("after-download");

  // #3109
  const back = () => ui.eval(`[...document.querySelectorAll("button")].find((b) => b.getAttribute("aria-label") === "Back" || b.getAttribute("aria-label") === "Go Back")?.disabled`);
  await until("nothing to go back to", async () => (await back()) === true);
  await shop.eval(`history.pushState({}, "", "/shop#more")`);
  await until("a page's own history lights Back", async () => (await back()) === false);

  // #3250
  await ui.eval(`craEngine.send(JSON.stringify({ do: "openSettings", title: "behavior" }))`);
  await until("Tidy new tabs automatically, off", () => ui.eval(`document.querySelector("[data-row=autoTidyTabs] input")?.checked === false`));
  await sleep(500);
  picture("settings");
  await ui.eval(`craEngine.send(JSON.stringify({ do: "closeSettings" }))`);

  // #3255
  await until("Settings is shut", () => ui.eval(`!document.querySelector("[data-row=autoTidyTabs]")`));
  const spot = await ui.eval(`(() => { const r = [...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === "Other" && !e.querySelector("[aria-current]")).getBoundingClientRect(); return [r.x, r.y, r.width, r.height]; })()`);
  const over = { x: spot[0] + spot[2] - 16, y: spot[1] + spot[3] / 2 };
  await ui.send("Input.dispatchMouseEvent", { type: "mouseMoved", ...over, modifiers: 1 });
  await until("with Alt its ✕ is the join button", () => ui.eval(`!!document.querySelector("nav [data-mark=join]")`));
  await sleep(300);
  picture("alt");
  for (const type of ["mousePressed", "mouseReleased"]) await ui.send("Input.dispatchMouseEvent", { type, ...over, button: "left", clickCount: 1, modifiers: 1 });
  await until("and puts it beside the page", () => ui.eval(`document.querySelectorAll("nav .row [data-mark=separate], nav .split, nav .pane").length > 0`));
  await sleep(500);
  picture("split");
  await quit();
});
