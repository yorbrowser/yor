// An incognito window opened from a space of another profile is of that profile: the extensions allowed in incognito there run,
// those of the other profile's don't, and the next start is Cra's own profile all the same.
import { go, list, pages, picture, quit, sleep, start, Target, target, test, until } from "./browser.mjs";

for (const name of ["one", "first", "second", "third", "again"]) pages[`/${name}`] = `<title>${name}</title><h1>${name}</h1>`;
const folder = new URL("extension", import.meta.url).pathname;
const flags = [`--load-extension=${folder}`, "--disable-features=DisableLoadExtensionCommandLineSwitch"];
const send = (ui, command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
const windows = async () => (await list()).filter((t) => t.url.startsWith("chrome://yor"));
const shown = (path) => target((url) => url.endsWith(path));
const runs = async (path) => (await shown(path))?.eval("document.readyState === 'complete' && (document.documentElement.dataset.extension ?? 'not')");

/** An incognito window from the space `ui` shows. */
async function incognito(ui) {
  const known = (await windows()).map((t) => t.id);
  await send(ui, { do: "perform", title: "newIncognitoWindow" });
  return until("an incognito window opens", async () => {
    const other = (await windows()).find((t) => !known.includes(t.id));
    const one = other && await Target.open(other.webSocketDebuggerUrl);
    if (await one?.eval(`!!document.querySelector(".bar input")`)) return one;
    one?.socket.close();
  });
}

test("incognito_profile_test", async () => {
  let ui = await start(...flags);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/one");
  await until("the extension runs in the first profile", async () => (await runs("/one")) === "here");
  const home = await ui.eval(`document.querySelector("footer .space").dataset.icon.split(" ")[1]`);
  await send(ui, { do: "createSpace", title: "Work", emoji: "💼" });
  await until("a second space", () => ui.eval(`document.querySelector("h1").textContent.includes("Work")`));
  const work = await ui.eval(`[...document.querySelectorAll("footer .space")].at(-1).dataset.icon.split(" ")[1]`);
  await send(ui, { do: "newProfile", title: "Office", ids: [work] });
  await sleep(500);

  // Allowed in incognito, in the second profile alone.
  await ui.key("t", 84, { ctrl: true });
  await until("its bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "chrome://extensions" });
  await ui.key("Enter", 13);
  const manager = await until("the extensions' page", async () => {
    const it = (await list()).find((t) => t.url.startsWith("chrome://extensions"));
    return it && Target.open(it.webSocketDebuggerUrl);
  });
  const mine = `(await chrome.developerPrivate.getExtensionsInfo({})).find((e) => e.name === "Cra test")`;
  const asks = (what) => manager.send("Runtime.evaluate", { expression: `(async () => { ${what} })()`, awaitPromise: true, returnByValue: true }).then((r) => r.result.value);
  await until("it is in the second profile", () => asks(`return !!${mine};`));
  // An extension from a folder starts again as that changes, and only in developer mode.
  await asks(`await chrome.developerPrivate.updateProfileConfiguration({ inDeveloperMode: true }); return true;`);
  await asks(`const it = ${mine}; await chrome.developerPrivate.updateExtensionConfiguration({ extensionId: it.id, incognitoAccess: true }); return true;`);
  await until("it is allowed in incognito there", () => asks(`const it = ${mine}; return !!it && it.incognitoAccess.isActive && it.state === "ENABLED";`));

  const hers = await incognito(ui);
  await go(hers, "/second");
  await until("from the second profile's space it runs", async () => (await runs("/second")) === "here");
  picture("second");
  await (await shown("/second")).eval("document.cookie = 'who=office; path=/'");

  await send(ui, { do: "focusSpace", id: home });
  await until("the first space", () => ui.eval(`!document.querySelector("h1").textContent.includes("Work")`));
  const his = await incognito(ui);
  await go(his, "/first");
  await sleep(1500);
  if ((await runs("/first")) !== "not") throw new Error("it runs in the first profile's incognito window");
  if ((await (await shown("/first")).eval("document.cookie")) !== "") throw new Error("the two incognito windows share their cookies");
  console.log("ok: from the first profile's space it doesn't, with cookies of its own");

  // Both at once: each still opens pages, and closes alone.
  await hers.key("t", 84, { ctrl: true });
  await go(hers, "/third");
  await until("the second's next tab is of its profile too", async () => (await runs("/third")) === "here" && (await (await shown("/third")).eval("document.cookie")) === "who=office");
  await his.key("w", 87, { ctrl: true, shift: true });
  await until("one closes", async () => (await windows()).length === 2);
  if ((await runs("/third")) !== "here") throw new Error("the other lost its page");

  // The window used last is the second profile's when Cra quits.
  await quit();
  ui = await start(...flags);
  await until("it starts again in one window", async () => (await windows()).length === 1);
  await until("with its spaces", () => ui.eval(`document.querySelectorAll("footer .space").length === 2`));
  await send(ui, { do: "focusSpace", id: home });
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/again");
  await until("whose first profile has its pages", async () => (await runs("/again")) === "here");
  await quit();
});
