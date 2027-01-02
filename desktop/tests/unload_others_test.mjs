// Unload Other Tabs in the real browser, from the command bar: the pages out of sight are let go and load again when shown; the
// one on screen stays, and so do one with text typed in it and one that asks before it closes.
import { go, opened, page, pages, picture, quit, real, shown, sleep, start, test, until } from "./browser.mjs";

for (const name of ["First", "Second", "Form", "Asks", "Shown"])
  pages[`/${name.toLowerCase()}`] = `<title>${name}</title><h1>${name}</h1><textarea></textarea><script>window.kept = 0${name === "Asks" ? "; onbeforeunload = (e) => e.preventDefault()" : ""}</script>`;

test("unload_others_test", async () => {
  const ui = await start();
  // A page the tools look into stays: each is let go of before the command.
  const open = async (path, then = async () => {}) => { await ui.key("t", 84, { ctrl: true }); await go(ui, path); const p = await page(path); await p.eval("window.kept = 1"); await then(p); p.socket.close(); };
  const row = (title) => ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`);
  const times = (name) => opened.filter((a) => a.endsWith(`/${name.toLowerCase()}`)).length;
  const type = async (p) => { await p.click("textarea"); await p.send("Input.insertText", { text: "a letter" }); };
  await open("/first");
  await open("/second");
  await open("/form", type);
  await open("/asks", (p) => p.click("h1"));
  await open("/shown");
  await until("the last one is shown", async () => (await shown(ui)) === "Shown");

  await real("tap Control_L+t");
  await until("the bar", () => ui.eval(`!!document.querySelector(".bar input")`));
  await ui.send("Input.insertText", { text: "unload other tabs" });
  await until("offers the command", () => ui.eval(`document.querySelector(".bar .row.selected")?.textContent.includes("Unload Other Tabs")`));
  picture("command");
  await ui.key("Enter", 13);
  await sleep(4000);
  picture("unloaded");

  for (const name of ["First", "Second"]) {
    await row(name);
    await until(`${name} is shown`, async () => (await shown(ui)) === name);
    await until("it had gone, and is loaded again", () => times(name) === 2);
    const p = await page(`/${name.toLowerCase()}`);
    await until("a new page", async () => (await p.eval("window.kept")) === 0);
    p.socket.close();
  }
  for (const name of ["Form", "Asks", "Shown"]) {
    await row(name);
    await until(`${name} is shown`, async () => (await shown(ui)) === name);
    const p = await page(`/${name.toLowerCase()}`);
    if ((await p.eval("window.kept")) !== 1 || times(name) !== 1) throw new Error(`${name} was unloaded`);
    if (name === "Form" && (await p.eval(`document.querySelector("textarea").value`)) !== "a letter") throw new Error("its text is gone");
    if (name === "Asks") await p.eval("window.onbeforeunload = null");
    p.socket.close();
    console.log(`ok: ${name} stayed`);
  }
  await quit();
});
