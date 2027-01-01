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
  await until("its links", () => page.eval("!!document.getElementById('gone')"));
  const shelf = `document.querySelector("aside[aria-label=Library]")`;
  // Wine's person has a folder of their own, which may lead to this one.
  const people = `${process.env.WINEPREFIX ?? ""}/drive_c/users`;
  const folders = [`${process.env.HOME}/Downloads`, ...(process.env.WINEPREFIX ? readdirSync(people).map((who) => `${people}/${who}/Downloads`) : [])];
  const landed = () => folders.filter((f) => existsSync(f)).flatMap((f) => readdirSync(f).map((name) => `${f}/${name}`));
  const kept = () => landed().find((f) => f.endsWith("/kept.zip"));
  const row = (name) => `[...${shelf}.querySelectorAll("button")].filter((b) => b.textContent.trim() === "${name}")`;
  const held = (yes) => ui.eval(`${shelf}.textContent.includes("Insecure download") === ${yes}`);
  await page.eval("document.getElementById('kept').click()");
  await sleep(600);
  await real("tap Control_L+Shift_L+l");
  await until("the Library opens", () => ui.eval(`!!${shelf}`));
  await until("the file is held, and says why", () => held(true));
  await sleep(700);
  picture("held");
  if (kept()) throw new Error("it landed by itself");
  await until("Keep", () => ui.eval(`(() => { const b = ${row("Keep")}[0]; b?.click(); return !!b; })()`));
  await until("kept, it lands", () => !!kept() && readFileSync(kept(), "utf8") === "kept");
  await until("and is held no more", () => held(false));
  await page.eval("document.getElementById('gone').click()");
  await until("the next one is held too", () => held(true));
  await until("Discard", () => ui.eval(`(() => { const b = ${row("Discard")}[0]; b?.click(); return !!b; })()`));
  await until("discarded, its row goes", () => held(false));
  await sleep(500);
  if (landed().some((f) => /\.(zip|crdownload|tmp)$/.test(f) && !f.endsWith("/kept.zip"))) throw new Error(`left behind: ${landed()}`);
  picture("answered");
  await quit(ui);
});
