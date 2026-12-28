// Addresses that only sent the page on, a mail's tracked link or a sign-in's step, aren't offered by Ctrl+T: Chromium keeps each in the
// profile's history, with the title of the page it led to (#2928; history.cc).
import { asked, go, inPlace, page, pages, picture, quit, real, site, start, test, until } from "./browser.mjs";

Object.assign(pages, {
  "/zqserverhop": { to: "/zqserverend" }, "/zqserverend": "<title>zqserver arrived</title><h1>arrived</h1>",
  // Two whose script sends on, as it loads and once it has been a page for a while.
  "/zqscripthop": "<title>zqscripthop</title><script>location.replace('/zqscriptend')</script>", "/zqscriptend": "<title>zqscript arrived</title><h1>arrived</h1>",
  "/zqlatehop": "<title>zqlatehop</title><h1>wait</h1><script>addEventListener('load', () => setTimeout(() => location.replace('/zqlateend'), 700))</script>",
  "/zqlateend": "<title>zqlate arrived</title><h1>arrived</h1>",
  // One that sends on now and then is a page of its own.
  "/zqsometimes": "<title>zqsometimes stays</title><h1>stays</h1>", "/zqother": "<title>Other</title><h1>Other</h1>", "/front": "<title>Front</title><h1>Front</h1>",
});

// promise: #2928
test("redirects_test", async () => {
  const ui = await start();
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const visit = async (path, ends = path) => {
    await real("tap Control_L+t");
    await go(ui, path);
    await inPlace(ui, await page(ends));
  };
  // As a mail's link is: nobody typed it.
  await send({ do: "openTab", url: `${site}/zqserverhop` });
  await inPlace(ui, await page("/zqserverend"));
  for (const hop of ["script", "late"]) {
    await send({ do: "openTab", url: `${site}/zq${hop}hop` });
    await inPlace(ui, await page(`/zq${hop}end`));
  }
  if (!asked.includes("127.0.0.1/zqserverhop")) throw new Error("the first address was never asked for");
  for (const to of [undefined, undefined, "/zqother"]) {
    const was = pages["/zqsometimes"];
    if (to) pages["/zqsometimes"] = { to };
    await visit("/zqsometimes", to);
    pages["/zqsometimes"] = was;
    await send({ do: "closeTab", id: await ui.eval(`document.querySelector("nav [aria-current=page]").closest("[data-row]").dataset.row`) });
  }
  await visit("/front");
  const rows = async (text) => {
    await real("tap Control_L+t");
    await until("the bar opens", () => ui.eval(`!!document.querySelector(".bar input")`));
    await ui.send("Input.insertText", { text });
    const found = await until(`it has rows for ${text}`, async () => {
      // The history answers a moment after the first rows.
      const now = () => ui.eval(`[...document.querySelectorAll(".bar .row")].map((r) => r.textContent.replace(/\\s+/g, " ").trim()).join("\\n")`);
      const one = await now();
      await new Promise((done) => setTimeout(done, 700));
      return one && one === await now() && one;
    });
    console.log(found);
    picture(text);
    await real("tap Escape");
    await until("the bar closes", () => ui.eval(`!document.querySelector(".bar input")`));
    return found;
  };
  for (const hop of ["server", "script", "late"]) {
    const found = await rows(`zq${hop}`);
    if (found.includes(`zq${hop}hop`)) throw new Error(`the address that sent the page on (${hop}) is offered`);
    if (!found.includes(`zq${hop} arrived`)) throw new Error(`the page it led to (${hop}) isn't`);
  }
  if (!(await rows("zqsometimes")).includes("zqsometimes stays")) throw new Error("a page that sent on once is no longer offered");
  await quit();
});
