// A download Chromium holds back [DownloadHold], in the real browser: an archive from a site without HTTPS says so with its answers,
// Keep lands it, and Discard leaves nothing.
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { go, pages, picture, quit, real, site, sleep, start, target, test, until } from "./browser.mjs";

// One of this computer's own addresses counts as safe.
const from = `http://plain.example:${new URL(site).port}/files`;
for (const name of ["kept", "gone"]) pages[`/${name}.zip`] = { type: "application/zip", body: name };
pages["/files"] = `<title>Files</title>${["kept", "gone"].map((n) => `<a id=${n} href="/${n}.zip">${n}</a>`).join(" ")}`;

test("held_download_test", async () => {
  const ui = await start("--host-resolver-rules=MAP *.example 127.0.0.1");
  await real("tap Control_L+t");
  await go(ui, from);
  const page = await until("the page", () => target((url) => url === from));
  const shelf = `document.querySelector("aside[aria-label=Library]")`;
  const folder = `${process.env.HOME}/Downloads`, landed = () => (existsSync(folder) ? readdirSync(folder) : []);
  const row = (name) => `[...${shelf}.querySelectorAll("button")].filter((b) => b.textContent.trim() === "${name}")`;
  const held = (yes) => ui.eval(`${shelf}.textContent.includes("Insecure download") === ${yes}`);
  await page.eval("document.getElementById('kept').click()");
  await sleep(600);
  await real("tap Control_L+Shift_L+l");
  await until("the Library opens", () => ui.eval(`!!${shelf}`));
  await until("the file is held, and says why", () => held(true));
  await sleep(700);
  picture("held");
  if (landed().includes("kept.zip")) throw new Error("it landed by itself");
  await until("Keep", () => ui.eval(`(() => { const b = ${row("Keep")}[0]; b?.click(); return !!b; })()`));
  await until("kept, it lands", () => landed().includes("kept.zip") && readFileSync(`${folder}/kept.zip`, "utf8") === "kept");
  await until("and is held no more", () => held(false));
  await page.eval("document.getElementById('gone').click()");
  await until("the next one is held too", () => held(true));
  await until("Discard", () => ui.eval(`(() => { const b = ${row("Discard")}[0]; b?.click(); return !!b; })()`));
  await until("discarded, its row goes", () => held(false));
  await sleep(500);
  if (landed().some((n) => n !== "kept.zip")) throw new Error(`left behind: ${landed()}`);
  picture("answered");
  await quit(ui);
});
