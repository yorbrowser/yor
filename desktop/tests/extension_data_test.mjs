// An extension's settings and sign-in from another browser (Import ▸ Bring their settings and sign-ins), in the real browser: a
// made-up extension keeps some in one Chromium, they are imported while Yor runs, and then the extension is installed, as from
// the store: packed, under the ID it had, with no restart. It finds its chrome.storage and its IndexedDB, files and all.
// PART=unticked: the box is left alone, and it starts from nothing.
import { execFileSync, spawn } from "node:child_process";
import { createHash } from "node:crypto";
import { cpSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { list, out, picture, quit, real, settled, site, sleep, start, Target, target, test, until } from "./browser.mjs";

const unticked = process.env.PART === "unticked";
execFileSync("openssl", ["genpkey", "-algorithm", "RSA", "-pkeyopt", "rsa_keygen_bits:2048", "-out", `${out}/key.pem`], { stdio: "ignore" });
const key = execFileSync("openssl", ["pkey", "-in", `${out}/key.pem`, "-pubout", "-outform", "DER"]);
const id = [...createHash("sha256").update(key).digest("hex").slice(0, 32)].map((c) => String.fromCharCode(97 + parseInt(c, 16))).join("");
const manifest = { manifest_version: 3, name: "Keeps things", version: "1.0", permissions: ["storage", "unlimitedStorage"], background: { service_worker: "worker.js" } };
function extension(folder, more = {}) {
  mkdirSync(folder, { recursive: true });
  writeFileSync(`${folder}/manifest.json`, JSON.stringify({ ...manifest, ...more }));
  writeFileSync(`${folder}/page.html`, `<!doctype html><title>Keeps things</title><script src="page.js"></script>`);
  // As one signed in does when its worker starts: it reads at once.
  writeFileSync(`${folder}/worker.js`, `importScripts("page.js"); chrome.runtime.onInstalled.addListener(() => read().then((started) => chrome.storage.session.set({ started })));`);
  writeFileSync(`${folder}/page.js`, `
    const open = () => new Promise((done, fail) => { const r = indexedDB.open("vault", 2); r.onupgradeneeded = () => r.result.createObjectStore("items"); r.onsuccess = () => done(r.result); r.onerror = () => fail(r.error); });
    const ask = async (mode, what) => { const db = await open(); const r = what(db.transaction("items", mode).objectStore("items")); const got = await new Promise((done, fail) => { r.onsuccess = () => done(r.result); r.onerror = () => fail(r.error); }); db.close(); return got; };
    async function write() {
      await chrome.storage.local.set({ session: "signed in", long: "x".repeat(300000) });
      await chrome.storage.sync.set({ theme: "dark" });
      await ask("readwrite", (s) => s.put({ name: "the vault" }, "one"));
      await ask("readwrite", (s) => s.put(new Blob(["y".repeat(400000)]), "file"));
      return read();
    }
    async function read() {
      const local = await chrome.storage.local.get(), sync = await chrome.storage.sync.get(), one = await ask("readonly", (s) => s.get("one")), file = await ask("readonly", (s) => s.get("file"));
      return [local.session, local.long?.length, sync.theme, one?.name, file && (await file.text()).replace(/^y+$/, (t) => t.length)].join();
    }`);
}
const all = "signed in,300000,dark,the vault,400000", nothing = ",,,,", want = unticked ? nothing : all;

test("extension_data_test", async () => {
  // The other browser.
  extension(`${out}/unpacked`, { key: key.toString("base64") });
  await start(`--load-extension=${out}/unpacked`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const its = async () => {
    const t = await until("the extension's page", async () => { const made = await (await fetch(`http://127.0.0.1:9333/json/new?chrome-extension://${id}/page.html`, { method: "PUT" })).json(); await sleep(500); const t = await Target.open((await list()).find((e) => e.id === made.id).webSocketDebuggerUrl); return (await t.eval("location.href.endsWith('/page.html') && typeof read === 'function' && !!chrome.storage")) && t; });
    return t;
  };
  const wrote = await (await its()).eval("write()");
  if (wrote !== all) throw new Error(`written: ${wrote}`);
  await sleep(1500);
  await quit();
  // Under Wine the other browser keeps its things where Chrome for Windows does.
  const wine = process.argv[2].endsWith("yor-in-wine"), home = `${out}/home`, chrome = `${home}/${wine ? "AppData/Local/Google/Chrome/User Data" : ".config/google-chrome"}`;
  execFileSync("python3", [new URL("make_home.py", import.meta.url).pathname, home, new URL(site).port]);
  renameSync(`${out}/data`, `${out}/other`);
  if (wine) {
    mkdirSync(`${home}/AppData/Local/Google/Chrome`, { recursive: true });
    renameSync(`${home}/.config/google-chrome`, chrome);
  }
  for (const folder of ["Local Extension Settings", "Sync Extension Settings", "IndexedDB"]) cpSync(`${out}/other/Chromium/Default/${folder}`, `${chrome}/Default/${folder}`, { recursive: true });
  extension(`${chrome}/Default/Extensions/${id}/1.0_0`, { update_url: "https://clients2.google.com/service/update2/crx" });
  const preferences = existsSync(`${chrome}/Default/Preferences`) ? JSON.parse(readFileSync(`${chrome}/Default/Preferences`, "utf8")) : {};
  preferences.extensions = { settings: { [id]: { location: 1, state: 1, from_webstore: true, path: `${id}/1.0_0` } } };
  writeFileSync(`${chrome}/Default/Preferences`, JSON.stringify(preferences));
  // What the store would give.
  extension(`${out}/packed`);
  mkdirSync(`${out}/packer`);
  try { execFileSync(process.argv[2], [`--pack-extension=${out}/packed`, `--pack-extension-key=${out}/key.pem`, "--disable-gpu", ...(process.env.CHROME_FLAGS ?? "").split(" ").filter(Boolean)], { env: { ...process.env, CRA_DATA_DIR: `${out}/packer` }, timeout: 20000 }); } catch (e) { console.log(`packing: ${e.message}`); }
  if (!existsSync(`${out}/packed.crx`)) throw new Error("nothing was packed");

  // Yor, with the import on.
  mkdirSync(`${out}/data`);
  writeFileSync(`${out}/data/settings.json`, JSON.stringify(settled));
  Object.assign(process.env, { CRA_IMPORT_HOME: wine ? `Z:${home}` : home, CRA_IMPORT_KEYRING: "a secret in the keyring" });
  let ui = await start();
  const box = `document.querySelector("[role=dialog][aria-label=Import]")`;
  const button = (text, within = box) => until(`presses ${text}`, () => ui.eval(`(() => { const b = [...${within}.querySelectorAll("button")].find((e) => (e.getAttribute("aria-label") ?? e.textContent.trim()) === ${JSON.stringify(text)} && !e.disabled); b?.click(); return !!b; })()`));
  await ui.key(",", 188, { ctrl: true });
  await until("Settings opens", () => ui.eval(`(() => { const tab = document.querySelector("[role=tab]"); tab?.click(); return !!tab; })()`));
  await button("Import from another browser: Import…", "document");
  await until("the import", () => ui.eval(`!!${box}`));
  await sleep(500);
  await button("Chrome");
  await until("it is read", () => ui.eval(`${box}.textContent.includes("1 of 1 space")`));
  const data = `[...${box}.querySelectorAll("[role=checkbox]")].find((e) => e.textContent.includes("Bring their settings and sign-ins"))`;
  await until("its extensions are offered", async () => {
    if (await ui.eval(`!!${data}`)) return true;
    await ui.eval(`[...${box}.querySelectorAll("button")].find((e) => e.textContent.trim() === "Continue" && !e.disabled)?.click()`);
    await sleep(700);
    return false;
  });
  if ((await ui.eval(`${data}.getAttribute("aria-checked")`)) !== "false") throw new Error("it is ticked by itself");
  if (!unticked) await ui.eval(`${data}.click()`);
  await sleep(300);
  picture("extensions");
  await button("Import 1 Extension");
  await until("everything comes over", () => ui.eval(`${box}.textContent.includes("Everything is in place.")`));
  picture("imported");
  const place = `${out}/data/Chromium/Default/Local Extension Settings/${id}`;
  if (existsSync(place) === unticked) throw new Error(`its settings are ${unticked ? "there unasked" : "not in the profile"}`);
  await button("Continue");
  await sleep(700);
  await ui.eval(`[...(${box}?.querySelectorAll("button") ?? [])].find((e) => e.textContent.trim() === "Continue")?.click()`);
  await until("the import is over", () => ui.eval(`!${box}`));

  const installed = async () => {
    // Installed while Yor runs, through the installer the store uses: its file dragged onto chrome://extensions.
    await real("tap Control_L+t");
    await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text: "chrome://extensions" });
    await sleep(500);
    await real("tap Return");
    const manager = await until("chrome://extensions", () => target((url) => url.startsWith("chrome://extensions")));
    await sleep(1500);
    await manager.eval(`chrome.developerPrivate.updateProfileConfiguration({ inDeveloperMode: true })`);
    await sleep(500);
    const file = spawn("python3", [new URL("file_drag.py", import.meta.url).pathname, `${out}/packed.crx`, "40", "600"], { stdio: ["ignore", "pipe", "inherit"] });
    process.once("exit", () => file.kill());
    await new Promise((ready) => file.stdout.once("data", ready));
    await sleep(500);
    const middle = await ui.eval(`(({ x, y, width, height }) => [screenX + x + width / 2, screenY + y + height / 2].map(Math.round).join(" "))(document.querySelector("main").getBoundingClientRect())`);
    await real(`drag 80 620 ${middle}`);
    await sleep(700);
    picture("dragged");
    await real(`release ${middle}`);
    file.kill();
    await sleep(1500);
    picture("asked");
    await until("Yor asks", () => ui.eval(`document.querySelector("[role=alertdialog] h2")?.textContent.includes("Keeps things")`));
    await real("tap Return");
    await until("the extension is installed", () => manager.eval(`chrome.developerPrivate.getExtensionInfo("${id}").then((i) => i.state === "ENABLED", () => false)`));
    manager.socket.close();
  };
  if (wine) {
    // The image with Wine has nothing to drag a file with: the same extension, under the same ID, from its folder.
    await quit();
    ui = await start(`--load-extension=${out}/unpacked`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
    await sleep(2000);
  } else await installed();
  const page = await its(), got = await page.eval("read()"), started = await page.eval("chrome.storage.session.get('started').then((s) => s.started)");
  picture("installed");
  console.log(`its page reads ${got}; its worker, as it was installed, ${started}`);
  if (got !== want || started !== want) throw new Error(`not ${want}`);
  console.log(`ok: the extension ${unticked ? "starts from nothing" : "finds what it kept"}`);
  await page.eval(`chrome.storage.local.set({ session: "signed in again" })`);
  await sleep(1500);
  await quit();
  ui = await start(...(wine ? [`--load-extension=${out}/unpacked`, "--disable-features=DisableLoadExtensionCommandLineSwitch"] : []));
  const again = await (await its()).eval("read()");
  if (again !== want.replace(/^[^,]*/, "signed in again")) throw new Error(`after a restart: ${again}`);
  console.log("ok: and after a restart, with what it kept since");
  await quit();
});
