// Duplicate Tab in the real browser (#1893): the copy loads at once, behind, with the tab's back and forward list and its session
// storage, a copy of its own; the tab's page stays as it is.
import { go, list, opened, page, pages, quit, shown, site, start, Target, test, until } from "./browser.mjs";

pages["/first"] = `<title>first</title><h1>first</h1><a id=on href="/form">on</a>`;
pages["/form"] = `<title>form</title><h1>form</h1><script>window.kept = 0</script>`;

test("duplicate_test", async () => {
  const ui = await start();
  const perform = (title) => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify({ do: "perform", title }))})`);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/first");
  await (await page("/first")).click("#on");
  const form = await page("/form");
  await until("the second page is shown", async () => (await shown(ui)) === "form");
  await form.eval(`window.kept = 1; sessionStorage.setItem("step", "two")`);
  const before = opened.length;
  await perform("duplicateTab");
  const copy = await until("the copy has a page of its own at once", async () => {
    for (const t of (await list()).filter((t) => t.url === `${site}/form`)) {
      const one = await Target.open(t.webSocketDebuggerUrl);
      if ((await one.eval(`document.readyState === "complete" && window.kept`)) === 0) return one;
      one.socket.close();
    }
  });
  if (opened.slice(before).some((a) => !a.endsWith("/form"))) throw new Error(`it asked for ${opened.slice(before)}`);
  await until("behind the tab", async () => (await form.eval(`document.visibilityState`)) === "visible" && (await copy.eval(`document.visibilityState`)) === "hidden");
  await until("with its session storage", async () => (await copy.eval(`sessionStorage.getItem("step")`)) === "two");
  await copy.eval(`sessionStorage.setItem("step", "three")`);
  await until("which is the copy's own", async () => (await form.eval(`sessionStorage.getItem("step")`)) === "two");
  await until("and its history", async () => (await copy.eval(`history.length`)) === (await form.eval(`history.length`)));
  copy.socket.close();
  await ui.eval(`[...document.querySelectorAll("nav .row")].filter((e) => e.querySelector(".title")?.textContent === "form")[1].querySelector(".open").click()`);
  await until("the copy is shown", async () => (await form.eval(`document.visibilityState`)) === "hidden");
  await perform("goBack");
  await until("Back goes where the tab came from", async () => (await shown(ui)) === "first");
  if ((await form.eval(`location.pathname + window.kept`)) !== "/form1") throw new Error("the tab's own page was touched");
  await quit();
});
