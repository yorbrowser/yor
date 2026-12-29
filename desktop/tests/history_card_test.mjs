// chrome://history has no "Sync history" card (#1344): its button leads to a sign-in that serves Chrome alone.
import { go, picture, quit, sleep, start, target, test, until } from "./browser.mjs";

test("history_card_test", async () => {
  const ui = await start();
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "chrome://history");
  const history = await until("the page is there", () => target((url) => url.startsWith("chrome://history")));
  await until("with its list", () => history.eval(`!!document.querySelector("history-app")?.shadowRoot?.querySelector("#tabsContent")`));
  // It is asked for as the page opens, and comes a moment later.
  await sleep(2000);
  picture("history");
  if (await history.eval(`!!document.querySelector("history-app").shadowRoot.querySelector("history-sync-promo")`)) throw new Error("the card is there");
  console.log("ok: without the card");
  await quit();
});
