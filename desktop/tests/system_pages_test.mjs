// The pages Chromium makes itself, for an error and for a warning, have Yor's look and name; and the one without internet has its game,
// which nothing shows before the space bar. With no network but this computer's own. The pictures are kept.
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { createServer } from "node:https";
import { go, list, out, page, pages, quit, real, site, sleep, start, Target, test, until } from "./browser.mjs";

execFileSync("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", `${out}/key.pem`, "-out", `${out}/cert.pem`, "-days", "2", "-subj", "/CN=example.test"], { stdio: "ignore" });
const secure = createServer({ key: readFileSync(`${out}/key.pem`), cert: readFileSync(`${out}/cert.pem`) }, (_, r) => r.end("secret")).listen(0, "127.0.0.1");
await new Promise((done) => secure.once("listening", done));
pages["/first"] = "first";
const wine = process.argv[2].endsWith("yor-in-wine");

test("system_pages_test", async () => {
  const ui = await start("--host-resolver-rules=MAP example.com 127.0.0.1");
  await real("tap Control_L+t");
  await go(ui, "/first");
  await page("/first");
  const shown = async () => {
    for (const each of (await list()).filter((t) => t.type !== "browser" && (!t.url.startsWith("chrome://") || t.url.startsWith("chrome://network-error")))) {
      const t = await Target.open(each.webSocketDebuggerUrl);
      if (await t.eval("!document.hidden && innerWidth > 300").catch(() => false)) return t;
      t.socket.close();
    }
  };
  const need = (yes, what) => { if (!yes) throw new Error(what); console.log(`ok: ${what}`); };
  const shot = async (t, name) => { const { data } = await t.send("Page.captureScreenshot", { format: "png" }); writeFileSync(`${out}/${name}.png`, Buffer.from(data, "base64")); };
  const open = async (name, url, code) => {
    const was = await until("a page", shown);
    was.send("Page.navigate", { url }).catch(() => {});
    return until(`${name} has its page`, async () => { const t = await shown(); return t && await t.eval(`!!document.querySelector(".interstitial-wrapper h1") && document.body.textContent.includes("${code}")`) && t; });
  };
  const port = secure.address().port;
  for (const [name, url, code] of [["refused", "http://example.com:45999/", "ERR_CONNECTION_REFUSED"], ["missing", `${site}/missing`, "404"], ["certificate", `https://example.com:${port}/`, "example.com"]]) {
    const t = await open(name, url, code);
    const looks = await t.eval(`(() => {
      const button = document.querySelector("#reload-button, #primary-button"), icon = document.querySelector(".icon"), middle = (e) => { const r = e.getBoundingClientRect(); return Math.round(r.x + r.width / 2); };
      return { round: getComputedStyle(button).borderRadius, middle: Math.abs(middle(icon) - document.documentElement.clientWidth / 2) <= 1, title: getComputedStyle(document.querySelector("h1")).textAlign, over: document.documentElement.scrollWidth > innerWidth };
    })()`);
    need(JSON.stringify(looks) === JSON.stringify({ round: "10px", middle: true, title: "center", over: false }), `${name}: Yor's look (${JSON.stringify(looks)})`);
    for (const scheme of ["light", "dark"]) { await t.send("Emulation.setEmulatedMedia", { features: [{ name: "prefers-color-scheme", value: scheme }] }); await sleep(200); await shot(t, `${name}-${scheme}`); }
    if (await t.eval(`!!document.querySelector("#details-button")`)) {
      await t.click("#details-button");
      await until(`${name}: its details open`, () => t.eval(`document.querySelector("#details").getBoundingClientRect().height > 60`));
      await shot(t, `${name}-details`);
    }
    need(!/Chrom/.test(await t.eval("document.body.innerText")), `${name}: it speaks of no other browser`);
  }

  // By its address, as a person: the page has the keyboard without a click.
  await real("tap Control_L+t");
  // Wine says there is a network, and Chromium then looks into the name instead: there the page is asked for by its number.
  await go(ui, wine ? "chrome://network-error/-106" : "https://yorbrowser.com/");
  const t = await until("offline has its page", async () => { const t = await shown(); return t && await t.eval(`document.body.textContent.includes("ERR_INTERNET_DISCONNECTED")`) && t; });
  await sleep(600);
  need(await t.eval(`getComputedStyle(document.querySelector("#stack-game")).visibility === "hidden" && document.querySelector("h1").innerText`) === "No internet", "without internet: a page as the others, with no sign of the game");
  await shot(t, "offline");
  await real("tap space");
  await sleep(200);
  await shot(t, "offline-starts");
  await until("the space bar starts the game", () => t.eval(`document.body.classList.contains("playing")`));
  await sleep(900);
  await shot(t, "offline-game");
  // Let go too early: a piece is left, then nothing is under the next one.
  for (let i = 0; i < 3; i++) { await real("tap space"); await sleep(170); }
  await sleep(1500);
  await shot(t, "offline-over");
  await real("tap Escape");
  await until("Esc gives the page back", () => t.eval(`!document.body.classList.contains("playing") && getComputedStyle(document.querySelector("#stack-game")).visibility === "hidden"`));
  // Its best score is Chromium's to keep, as the dinosaur's: the page hears it again.
  await t.eval("window.errorPageController.updateEasterEggHighScore(7)");
  await sleep(300);
  await t.eval("location.reload()").catch(() => {});
  await sleep(1200);
  const again = await until("offline has its page again", async () => { const t = await shown(); return t && await t.eval(`!!document.querySelector("#stack-game")`) && t; });
  await again.eval("window.heard = undefined; { const was = window.initializeEasterEggHighScore; window.initializeEasterEggHighScore = (score) => { window.heard = score; was(score); }; }");
  await real("tap space");
  await until("the best score is kept", () => again.eval("window.heard === 7"));
  await quit();
});
