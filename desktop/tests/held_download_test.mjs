// A download Chromium holds back [DownloadHold], in the real browser: a file a secure page sends over plain HTTP says so with its answers,
// Keep lands it, and Discard leaves nothing.
import { execFileSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { createServer } from "node:https";
import { out, pages, picture, quit, real, site, sleep, start, target, test, until } from "./browser.mjs";

const plain = `http://plain.example:${new URL(site).port}`;
for (const name of ["kept", "gone"]) pages[`/${name}.zip`] = { type: "application/zip", body: name };
execFileSync("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=secure.example", "-addext", "subjectAltName=DNS:secure.example", "-keyout", `${out}/key`, "-out", `${out}/cert`], { stdio: "ignore" });
const secure = createServer({ key: readFileSync(`${out}/key`), cert: readFileSync(`${out}/cert`) }, (_, r) => {
  r.writeHead(200, { "content-type": "text/html" });
  r.end(`<!doctype html><title>Secure</title><body style="background:#fff">${["kept", "gone"].map((n) => `<a id=${n} href="${plain}/${n}.zip">${n}</a>`).join(" ")}`);
}).listen(0, "127.0.0.1");
await new Promise((done) => secure.once("listening", done));
const from = `https://secure.example:${secure.address().port}/`;

test("held_download_test", async () => {
  const ui = await start("--host-resolver-rules=MAP *.example 127.0.0.1", "--ignore-certificate-errors");
  await real("tap Control_L+t");
  await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: from });
  await sleep(300);
  await real("tap Return");
  const page = await until("the secure page", () => target((url) => url === from));
  const shelf = `document.querySelector("aside[aria-label=Library]")`;
  const folder = `${process.env.HOME}/Downloads`, landed = () => (existsSync(folder) ? readdirSync(folder) : []);
  const answer = (name, title) => until(`${name}: ${title}`, () => ui.eval(`(() => { const row = [...${shelf}.querySelectorAll(".row")].find((r) => r.textContent.includes("${name}.zip")); const b = [...row?.querySelectorAll("button") ?? []].find((e) => e.textContent.trim() === "${title}"); b?.click(); return !!b && row.textContent.includes("Insecure download"); })()`));
  await page.eval("document.getElementById('kept').click()");
  await sleep(600);
  await real("tap Control_L+Shift_L+l");
  await until("the Library opens", () => ui.eval(`!!${shelf}`));
  await until("the file is held, and says why", () => ui.eval(`${shelf}.textContent.includes("Insecure download")`));
  picture("held");
  if (landed().includes("kept.zip")) throw new Error("it landed by itself");
  await answer("kept", "Keep");
  await until("kept, it lands", () => landed().includes("kept.zip") && readFileSync(`${folder}/kept.zip`, "utf8") === "kept");
  await until("and is held no more", () => ui.eval(`!${shelf}.textContent.includes("Insecure download")`));
  await page.eval("document.getElementById('gone').click()");
  await answer("gone", "Discard");
  await until("discarded, its row goes", () => ui.eval(`!${shelf}.textContent.includes("Insecure download")`));
  await sleep(500);
  if (landed().some((n) => n !== "kept.zip")) throw new Error(`left behind: ${landed()}`);
  picture("answered");
  await quit(ui);
  secure.close();
});
