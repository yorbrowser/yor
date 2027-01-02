// The sidebar's New Tab under a real pointer, with the command bar open (#3240): a second click closes the bar, and over the bar of
// Ctrl+L it opens its own, as Ctrl+T does.
import { go, page, pages, picture, quit, real, site, sleep, start, test, titles, until } from "./browser.mjs";

pages["/one"] = "<title>One</title><h1>One</h1>";

test("new_tab_again_test", async () => {
  const ui = await start();
  const bar = () => ui.eval(`document.querySelector(".bar input")?.value ?? null`);
  const at = (selector) => ui.eval(`(() => { const r = document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect(); return [screenX + r.x + r.width / 2, screenY + r.y + r.height / 2].map(Math.round).join(" "); })()`);
  await real("tap Control_L+t");
  await go(ui, "/one");
  await page("/one");
  await until("the bar is gone", async () => (await bar()) === null);
  const press = async () => { await real(`click ${await at("button.new")}`); await sleep(500); };

  await press();
  if ((await bar()) !== "") throw new Error("a click opens an empty bar");
  await press();
  if ((await bar()) !== null) throw new Error("a second one closes it");
  await press();
  if ((await bar()) !== "") throw new Error("a third opens it again");
  await press();
  if ((await bar()) !== null) throw new Error("and a fourth closes it");
  console.log("ok: New Tab opens and closes its bar");

  await real("tap Control_L+l");
  await until("Ctrl+L has the address", async () => (await bar())?.includes(new URL(site).host));
  picture("address");
  await press();
  picture("new-tab");
  if ((await bar()) !== "") throw new Error(`over it, New Tab opens its own bar: ${JSON.stringify(await bar())}`);
  await press();
  if ((await bar()) !== null) throw new Error("which closes as well");
  // Elsewhere, a click only closes.
  await press();
  await real(`click ${await at("h1")}`);
  await sleep(500);
  if ((await bar()) !== null) throw new Error("a click beside it closes it");
  if ((await titles(ui)).filter((t) => t === "One").length !== 1) throw new Error("no tab was made");
  console.log("ok: and over the address's bar it opens its own");
  await quit();
});
