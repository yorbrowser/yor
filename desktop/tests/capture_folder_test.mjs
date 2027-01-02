// Save… of a capture, in the real browser and the system's own dialog (#3259): in Downloads the first time, then in the folder the
// last one was saved in, after a restart too.
import { mkdirSync, readdirSync } from "node:fs";
import { go, inPlace, out, page, pages, picture, quit, real, sleep, start, test, until } from "./browser.mjs";

pages["/red"] = `<title>Red</title><style>body{margin:0;background:#fff}div{position:absolute;left:100px;top:100px;width:200px;height:120px;background:#f00}</style><div></div>`;
const shots = `${out}/shots`, home = process.env.HOME;
const pictures = (folder) => { try { return readdirSync(folder).filter((f) => f.endsWith(".png")); } catch { return []; } };
const keys = { "/": "slash", ".": "period", "-": "minus", ":": "Shift_L+semicolon", "\\": "backslash" };
// Windows' dialog takes its own paths: under Wine, Z: is this computer's root.
const typed = process.argv[2].endsWith("yor-in-wine") ? `z:${shots.replaceAll("/", "\\")}\\one.png` : `${shots}/one.png`;

test("capture_folder_test", async () => {
  mkdirSync(shots);
  mkdirSync(`${home}/Downloads`, { recursive: true });
  let ui = await start("--window-size=1200,760");
  const at = (x, y) => ui.eval(`(({ x, y }) => [screenX + x + ${x}, screenY + y + ${y}].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`);
  /** A capture, and Save… with its keys: the dialog is up after it. */
  const save = async (name) => {
    await inPlace(ui, await page("/red"));
    await ui.eval(`document.querySelector(".sites").click()`);
    await until("the site's panel", () => ui.eval(`!!document.querySelector(".popover .actions")`));
    await ui.eval(`[...document.querySelectorAll(".popover .actions button")].find((b) => b.ariaLabel === "Capture a portion of this page").click()`);
    await until("the page's picture is up", () => ui.eval(`!!document.querySelector(".capture img")?.naturalWidth`));
    await real(`drag ${await at(50, 60)} ${await at(250, 200)}`);
    await real(`release ${await at(250, 200)}`);
    await until("the capture's menu", () => ui.eval(`!!document.querySelector(".capture .actions")`));
    await sleep(300);
    await real("tap Control_L+s");
    await sleep(2500);
    picture(name);
  };
  // Under Wine the keyboard doesn't come back to the window after the system's dialog: Escape is given to the interface itself.
  const wine = process.argv[2].endsWith("yor-in-wine"), escape = () => (wine ? ui.key("Escape", 27) : real("tap Escape"));
  const shut = async () => { for (let i = 0; i < 3 && (await ui.eval(`!!document.querySelector(".capture")`)); i++) { await escape(); await sleep(400); } };

  await real("tap Control_L+t");
  await go(ui, "/red");
  await save("first");
  // A place of the person's own, typed over the name.
  await real("tap Control_L+a");
  for (const c of typed) await real(`tap ${keys[c] ?? c}`);
  await sleep(300);
  picture("typed");
  await real("tap Return");
  await until("the capture is where it was asked", () => pictures(shots).includes("one.png"));
  await shut();

  await save("second");
  await real("tap Return");
  await until("the next is saved", () => pictures(shots).length + pictures(home).length + pictures(`${home}/Downloads`).length === 2);
  if (pictures(shots).length !== 2) throw new Error("not in the same folder");
  console.log(`ok: in the same folder, as ${pictures(shots).find((f) => f !== "one.png")}`);
  await shut();
  await quit();

  ui = await start("--window-size=1200,760");
  await until("the page is back", () => ui.eval(`document.querySelector("[aria-current=page]")?.textContent.includes("Red")`));
  await save("after-restart");
  // The name it offers is taken: another.
  await real("tap Control_L+a");
  for (const c of "three.png") await real(`tap ${keys[c] ?? c}`);
  await real("tap Return");
  await until("and after a restart", () => pictures(shots).includes("three.png"));
  await shut();
  await quit();
});
