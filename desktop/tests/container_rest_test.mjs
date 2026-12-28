// A container's extensions stop once it has had no page open for five minutes, and are back before its next one asks for anything; one with
// something in chrome.storage.session, as an unlocked password manager, stays up (#3000; profile_extensions.cc, ContainerRest). Ten
// minutes go by in a second here (CRA_SLEEP_SPEED).
import { cpSync, writeFileSync } from "node:fs";
import { go, inPlace, list, out, page, pages, picture, quit, real, settled, site, sleep, start, test, until, visits } from "./browser.mjs";

process.env.CRA_SLEEP_SPEED = "600";
// The tabs themselves stay awake.
writeFileSync(`${out}/data/settings.json`, JSON.stringify({ ...settled, tabSleepTimerEnabled: false }));
const kWork = "C0A7A1E5-0000-4000-8000-000000000002";
for (const name of ["plain", "boxed", "again", "vault", "last"]) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1>`;
const folders = ["ManifestV2Extension", "SessionExtension"].map((name) => {
  cpSync(new URL(`../../Tests/Fixtures/${name}`, import.meta.url), `${out}/${name}`, { recursive: true });
  return `${out}/${name}`;
});

// promise: #3000
test("container_rest_test", async () => {
  const ui = await start(`--load-extension=${folders.join(",")}`, "--disable-features=DisableLoadExtensionCommandLineSwitch");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav [data-row]")].find((r) => r.textContent.includes(${JSON.stringify(title)}))?.dataset.row`);
  const visit = async (path) => {
    await real("tap Control_L+t");
    await go(ui, path);
    return page(path);
  };
  // In the container: a tab moved there loads again.
  const box = async (path, search = "") => {
    pages[path + search] ??= pages[path];
    await inPlace(ui, await visit(path + search));
    delete visits[`127.0.0.1${path}${search}`];
    await send({ do: "act", id: await row(path.slice(1)), title: "moveToContainer", url: kWork });
    await until(`${path} is in the container`, () => visits[`127.0.0.1${path}${search}`] !== undefined);
    return page(path + search);
  };
  const close = async (title) => send({ do: "closeTab", id: await row(title) });
  /** The blocker's background pages: the space's own, and the container's. */
  const backgrounds = async () => (await list()).filter((t) => t.type === "background_page").length;
  const are = (n, what) => until(what, async () => { const now = await backgrounds(); if (now !== n) throw new Error(`${now} background pages`); return true; }, 20000);
  const vault = (on) => until("the page has the vault", () => on.eval("document.documentElement.dataset.vault"));

  await inPlace(ui, await visit("/plain"));
  await are(1, "the space has the blocker");
  await box("/boxed");
  await are(2, "and the container has it too");
  await sleep(4000);
  await are(2, "for as long as it has a page open");
  picture("open");
  await close("boxed");
  await are(1, "it rests once it has none, and the space's stays");

  // Its next page is one the blocker stops: it is up before the page asks.
  pages["/cra-mv2-probe"] = "<title>probe</title><h1>probe</h1>";
  await send({ do: "outsideLink", url: `ext+container:name=work&url=${encodeURIComponent(`${site}/cra-mv2-probe`)}` });
  await until("a link into the container asks", () => ui.eval(`document.body.textContent.includes("Open 127.0.0.1 in")`));
  await send({ do: "dialog", n: 0 });
  await are(2, "the container's next page has it back");
  await sleep(1500);
  if (visits["127.0.0.1/cra-mv2-probe"] !== undefined) throw new Error("the first page got past the blocker");
  console.log("ok: and the blocker stopped it");
  picture("stopped");
  await send({ do: "closeTab", id: await ui.eval(`document.querySelector("nav [aria-current=page]").closest("[data-row]").dataset.row`) });
  await are(1, "it rests again");

  // An open vault keeps its extension up.
  let held = await box("/vault", "?keep=opened");
  await until("the vault is opened", async () => (await vault(held)) === "opened");
  await close("vault");
  await are(1, "the blocker rests");
  await sleep(1500);
  held = await box("/last");
  if ((await vault(held)) !== "opened") throw new Error("the vault was locked");
  console.log("ok: the vault is open still");
  await quit();
});
