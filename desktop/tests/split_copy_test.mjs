// A split made of a pinned tab in the real browser (#1113): its copy in Today goes on with the pinned tab's live page, with what is
// typed in it, its session storage and its Back; the pinned tab loads again when it is clicked.
import { go, opened, page, pages, quit, real, shown, start, test, until } from "./browser.mjs";

pages["/before"] = `<title>before</title><h1>before</h1><a id=on href="/kept">on</a>`;
pages["/kept"] = `<title>kept</title><h1>kept</h1><textarea></textarea><script>window.kept = 0</script>`;
pages["/right"] = `<title>right</title><h1>right</h1>`;

test("split_copy_test", async () => {
  const ui = await start();
  const send = (command) => ui.eval(`window.craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const panes = () => ui.eval(`[...document.querySelectorAll("[data-pane]")].map((e) => e.ariaLabel).join()`);
  const times = () => opened.filter((a) => a.endsWith("/kept")).length;
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/before");
  await (await page("/before")).click("#on");
  const kept = await page("/kept");
  await until("its page is shown", async () => (await shown(ui)) === "kept");
  await send({ do: "perform", title: "pinTab" });
  await kept.eval(`window.kept = 1; sessionStorage.setItem("step", "two")`);
  await kept.click("textarea");
  await kept.send("Input.insertText", { text: "a letter" });

  await real("tap Control_L+Alt_L+Shift_L+equal");
  await go(ui, "/right");
  await until("the split has both", async () => (await panes()) === "kept,right");
  await until("the page is the same, on screen", async () => (await kept.eval(`[window.kept, sessionStorage.getItem("step"), document.querySelector("textarea").value, document.visibilityState].join()`)) === "1,two,a letter,visible");
  if (times() !== 1) throw new Error("it was loaded again");
  await kept.click("h1");
  await until("a click in it gives it the focus", () => ui.eval(`document.querySelector("[data-pane][aria-current]")?.ariaLabel === "kept"`));
  await send({ do: "perform", title: "goBack" });
  await until("Back goes where the pinned tab came from", async () => (await panes()) === "before,right");
  await send({ do: "perform", title: "goForward" });
  await until("and Forward returns", async () => (await panes()) === "kept,right");

  await ui.eval(`[...document.querySelectorAll("nav .row:not(.split)")].find((e) => e.querySelector(".title")?.textContent === "kept").querySelector(".open").click()`);
  await until("the pinned tab is alone", async () => (await panes()) === "" && (await shown(ui)) === "kept");
  await until("with a page of its own", async () => (await kept.eval(`document.visibilityState`)) === "hidden");
  await quit();
});
