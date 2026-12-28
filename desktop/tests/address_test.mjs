// yor:// in the real browser: typed, from a page's link, from another program (what the desktop runs for x-scheme-handler/yor), and a
// chrome:// page shown by that name.
import { execFileSync } from "node:child_process";
import { go, list, out, page, pages, picture, quit, site, sleep, start, target, test, until } from "./browser.mjs";

pages["/links"] = `<title>Links</title><a id=version href="yor://version" style="display:block;font-size:40px">Version</a><a id=restart href="yor://restart" style="display:block;font-size:40px">Restart</a>
<a id=open href="yor://open?url=https://example.com/ordered" style="display:block;font-size:40px">Order</a><script>if (location.hash) location.href = "yor://history";</script>`;
const open = async (url) => (await list()).filter((t) => t.url.startsWith(url)).length;
const outside = (link) => execFileSync(process.argv[2], [...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean), link], { env: { ...process.env, CRA_DATA_DIR: `${out}/data` }, stdio: "ignore", timeout: 15000 });

test("address_test", async () => {
  const ui = await start("--host-resolver-rules=MAP *.test 127.0.0.1");
  const tell = (command) => ui.eval(`window.chrome.send("cra", [${JSON.stringify(JSON.stringify(command))}])`);
  await go(ui, "yor://downloads");
  await until("yor://downloads typed is Chromium's page", async () => (await open("chrome://downloads")) === 1);
  await until("under Yor's name in the address", () => ui.eval(`document.body.innerText.includes("yor://downloads") && !document.body.innerText.includes("chrome://")`));
  await sleep(300);
  picture("downloads");
  await tell({ do: "openBar" });
  await go(ui, "/links");
  const links = await page("/links");
  await links.click("#version");
  await until("a clicked yor://version opens the page", async () => (await open("chrome://version")) === 1);
  await until("which says Yor", async () => (await (await target((u) => u.startsWith("chrome://version"))).eval("document.title")).includes("Version"));
  await tell({ do: "openBar" });
  await go(ui, "/links#now");
  await sleep(1500);
  if (await open("chrome://history")) throw new Error("a page opened yor://history by itself");
  console.log("ok: a page can't without a click");
  const again = await page("/links#now");
  await again.click("#restart");
  await again.click("#open");
  await sleep(1500);
  if ((await list()).some((t) => /restart|example\.com\/ordered/.test(t.url))) throw new Error("a page gave the app an order");
  console.log("ok: nor give the app an order with one");
  outside("yor://extensions");
  await until("another program's opens the page", async () => (await open("chrome://extensions")) === 1);
  outside("yor://commandbar?query=reef%20fish");
  await until("yor://commandbar fills the bar", () => ui.eval(`document.querySelector(".bar input")?.value === "reef fish"`));
  outside("yor://dismiss");
  await until("yor://dismiss closes it", () => ui.eval(`document.querySelector(".bar input")?.value !== "reef fish"`));
  // A double click takes one part of the address (AddressWord): Chromium takes the whole of one in numbers.
  const twice = async (x, y) => {
    for (const clickCount of [1, 2]) {
      for (const type of ["mousePressed", "mouseReleased"]) await ui.send("Input.dispatchMouseEvent", { type, x, y, button: "left", clickCount });
      await sleep(90);
    }
  };
  const takes = (part) => until(`a double click takes ${part}`, () => ui.eval(`(() => { const i = document.activeElement; return i instanceof HTMLInputElement && i.value.slice(i.selectionStart, i.selectionEnd) === "${part}"; })()`));
  outside("yor://commandbar?query=192.168.1.20");
  await until("numbers in the bar", () => ui.eval(`document.querySelector(".bar input")?.value === "192.168.1.20"`));
  await sleep(500);
  await twice(...await ui.eval(`(() => { const i = document.querySelector(".bar input"), r = i.getBoundingClientRect(); return [r.x + 8, r.y + r.height / 2]; })()`));
  await takes("192");
  // On the address shown, which opens the bar over it at the first press: with the whole address, whose text is elsewhere.
  outside(`yor://commandbar?query=${encodeURIComponent(site.replace("127.0.0.1", "beta.reef.test") + "/links")}`);
  await until("the address in the bar", () => ui.eval(`document.querySelector(".bar input")?.value.includes("beta.reef.test")`));
  await ui.key("Enter", 13);
  for (const part of ["beta", "reef", "test"]) {
    const at = await until(`${part} is shown`, () => ui.eval(`(() => {
      if (document.querySelector(".bar")) return;
      const texts = document.createTreeWalker(document.querySelector("[data-address]"), NodeFilter.SHOW_TEXT), range = document.createRange();
      for (let text = texts.nextNode(); text; text = texts.nextNode()) {
        const i = text.data.indexOf("${part}");
        if (i < 0) continue;
        range.setStart(text, i);
        range.setEnd(text, i + ${part.length});
        const r = range.getBoundingClientRect();
        return [r.x + r.width / 2, r.y + r.height / 2];
      }
    })()`));
    await sleep(500);
    await twice(...at);
    await takes(part);
    outside("yor://dismiss");
  }
  outside("yor://quit");
  await sleep(1000);
  await until("yor://quit does nothing", async () => (await open("chrome://extensions")) === 1);
  await quit();
});
