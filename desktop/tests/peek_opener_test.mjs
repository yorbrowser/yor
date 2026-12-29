// A window that a page in a Peek opens is a tab, which is still the page Chromium made: it has its opener, and closes itself (#3020).
import { go, page, pages, picture, quit, real, start, target, site, test, titles, until } from "./browser.mjs";

Object.assign(pages, {
  "/ticket": "<title>Tickets</title><a id=l href=/peeked style='position:fixed;inset:0;font-size:40px'>A ticket</a>",
  "/peeked": "<title>Ticket</title><button id=b style='position:fixed;inset:0;font-size:40px' onclick=\"window.sent = window.open('/forward', '_blank')\">Forward</button>",
  "/forward": "<title>Forward</title><button id=b style='position:fixed;inset:0;font-size:40px' onclick='opener.document.title = \"Forwarded\"; window.close()'>Send</button>",
});

// promise: #3020
test("peek_opener_test", async () => {
  const ui = await start("--window-size=1000,700");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/ticket");
  await page("/ticket");
  const phase = () => ui.eval(`document.querySelector("[data-peek]")?.dataset.peek ?? ""`);
  const press = async (box) => {
    const [x, y] = await ui.eval(`(() => { const r = document.querySelector("${box}").getBoundingClientRect(); return [screenX + (outerWidth - innerWidth) / 2 + r.x + r.width / 2, screenY + (outerHeight - innerHeight) / 2 + r.y + r.height / 2].map(Math.round); })()`);
    await real(`click ${x} ${y}`);
  };
  await real("down Shift_L");
  await press("main");
  await real("up Shift_L");
  const ticket = await page("/peeked");
  await until("the Peek stands", async () => (await phase()) === "shown");
  await press("[data-peek]");
  const forward = await page("/forward");
  await until("its window is a tab", async () => (await titles(ui)).includes("Forward"));
  picture("opened");
  if (!(await forward.eval("!!window.opener && !opener.closed"))) throw new Error("it lost the page that opened it");
  if (!(await ticket.eval("!!window.sent && !sent.closed"))) throw new Error("and the page lost it");
  await press("main");
  await until("it answers the page and closes itself", async () => !(await target((url) => url === `${site}/forward`)));
  await until("with its tab", async () => !(await titles(ui)).includes("Forward"));
  if ((await ticket.eval("document.title")) !== "Forwarded") throw new Error("the page never got its answer");
  picture("closed");
  await quit();
});
