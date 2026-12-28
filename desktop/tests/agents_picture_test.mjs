// While an agent pictures all of a page, Chromium lays that page out as small as the picture: the person who has it before them
// goes on seeing it as it was (#1834). So for a person's own picture of all of it.
import { Agent } from "./agent.mjs";
import { changed, go, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

// Ten times the longest side of a picture, which is taken at a tenth of its size.
pages["/long"] = "<title>Long</title><style>body{margin:0}#tall{height:12800px;background:linear-gradient(90deg,#c33 50%,#36c 50%)}</style><div id=tall>Long</div>";

test("agents_picture_test", async () => {
  const ui = await start();
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/long");
  const long = await page("/long");
  await send({ do: "openSettings", title: "agents" });
  await until("the settings have the agents", () => ui.eval(`!!document.querySelector(".status input")`));
  await ui.click(".status input");
  await send({ do: "closeSettings" });
  const agent = new Agent();
  await until("the agent is answered", () => agent.begin().then(() => true).catch(() => false));
  await agent.call("tabs_list", {}, true);
  await until("Yor asks about it", () => ui.eval(`document.querySelector("[role=alertdialog]")?.textContent.includes("Claude Code")`));
  await sleep(800);
  await ui.eval(`[...document.querySelectorAll("button")].find((b) => b.textContent.trim().startsWith("Allow")).click()`);
  const tabs = JSON.parse(await until("it sees the tab", () => agent.call("tabs_list").catch(() => "")));
  const tabId = tabs.find((t) => t.url === `${site}/long`).id;
  await sleep(500);

  const size = await long.eval("[innerWidth, innerHeight]");
  const [left, top] = await ui.eval(`(({ x, y }) => [screenX + (outerWidth - innerWidth) / 2 + x, screenY + (outerHeight - innerHeight) / 2 + y])(document.querySelector("main").getBoundingClientRect())`);
  // Of the page's left, clear of the agent's cursor in its middle and of the pill under it.
  const box = [left + size[0] * 0.15, top + size[1] * 0.45, size[0] * 0.2, size[1] * 0.35];
  const unseen = async (what, take) => {
    await real("keep");
    let ended, shown;
    const taken = take().finally(() => (ended = Date.now()));
    // A moment longer than it takes, for the page's way back.
    while (!shown && !(Date.now() - ended > 500)) shown = await changed(box);
    if (shown) picture("shrunk");
    await taken;
    if (shown) throw new Error(`${what}: the page changed before the person at ${shown}`);
    console.log(`ok: ${what}, and the person sees nothing of it`);
  };
  await unseen("an agent pictures all of the page", () => agent.call("page_screenshot", { tabId, fullPage: true }));
  await unseen("and a part larger than the window", () => agent.call("page_screenshot", { tabId, selector: "#tall" }));
  await until("the page has its own size again", async () => (await long.eval("[innerWidth, innerHeight]")).join() === size.join());
  // Nothing is left over it.
  await long.eval("tall.style.background = '#3a3'");
  await until("and shows what it does next", () => changed(box));
  picture("after");
  await quit();
});
