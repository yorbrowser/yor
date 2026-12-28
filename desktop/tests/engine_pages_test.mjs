// How the engine draws pages, with the Mac's own patches and the Mac's own pages for them: a fade shows as it starts (#2818), Dark websites
// leaves no page flashing and keeps the look of an app whose mail scrolls (#2326), a Boost colours an emoji too, Chromium's own
// pages have Yor's mark, print preview is as large as its page, and what comes before a page's scripts leaves the network alone. Every part is tried, and those that fail are said at the end; PART=<name> tries one.
import { readFileSync, writeFileSync } from "node:fs";
import { go, out, page, pages, picture, real, settled, site, sleep, start, target, test, until } from "./browser.mjs";

const file = (name) => ({ type: "text/html", body: readFileSync(new URL(`../../Tests/Fixtures/Pages/${name}.html`, import.meta.url), "utf8") });
const serve = (name, query = "") => { pages[`/${name}${query}`] = file(name); return `/${name}${query}`; };
// A font of one colour glyph, U+1F534 as a red square: the test's computer may have no emoji.
const RED = "AAEAAAAMAIAAAwBAQ09MUgADACUAAALcAAAAGENQQUznABoqAAAC9AAAABJPUy8yRN5IrwAAAUgAAABgY21hcAAe6xsAAAGwAAAAUGdseWZGTav1AAACCAAAAE5oZWFkMatkKAAAAMwAAAA2aGhlYQduA4YAAAEEAAAAJGhtdHgD6AAAAAABqAAAAAhsb2NhABoANAAAAgAAAAAIbWF4cAAFAAYAAAEoAAAAIG5hbWXcCyN2AAACWAAAAFRwb3N0B+LU0gAAAqwAAAAwAAEAAAABAAD4PlJHXw889QADA+gAAAAA51YQFAAAAADnVhAUAAD/nAPoA4QAAAADAAIAAAAAAAAAAQAAA4T/nAAAA+gAAAAAA+gAAQAAAAAAAAAAAAAAAAAAAAEAAQAAAAMABAABAAAAAAACAAAAAAAAAAAAAAAAAAAAAAADA+gBkAAFAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACAAAAAAAAAAAAAAA/Pz8/AAD/////A4QAAAAAA4QAZAAAAAAAAAAAAAAAAAAAACAAAAPoAAAAAAAAAAAAAwAAAAMAAAAcAAMAAQAAABwAAwAKAAAANAAEABgAAAACAAIAAAAA//8AAP//AAEAAAAMAAAAAAAcAAAAAAAAAAEAAfU0AAH1NAAAAAEAAAANABoAJwABAAD/nAPoA4QAAwAAFREhEQPoZAPo/BgAAAEAAP+cA+gDhAADAAAVESERA+hkA+j8GAAAAQAA/5wD6AOEAAMAABURIRED6GQD6PwYAAAAAAAABAA2AAEAAAAAAAEAAwAAAAEAAAAAAAIABwADAAMAAQQJAAEABgAKAAMAAQQJAAIADgAQUmVkUmVndWxhcgBSAGUAZABSAGUAZwB1AGwAYQByAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAwAAAQIBAwNyZWQDaW5rAAAAAQAAAA4AAAAUAAEAAQAAAAEAAgAAAAAAAQABAAEAAAAOAAAaGub/AAA=";
writeFileSync(`${out}/data/boosts.json`, JSON.stringify([{ id: "7B1E0D2C-6A43-4F0A-9E3B-60202D000603", host: "localhost", name: "TintEmoji", enabled: true, hue: 0.7, strength: 0.6, invert: false, contrast: 50, brightness: 50, saturation: 50, textScale: 1, textCase: "none", zapped: [], css: "", js: "" }]));

writeFileSync(`${out}/data/settings.json`, JSON.stringify({ ...settled, personalBlockFilters: "127.0.0.1##+js(set-cookie, cra-ds, 1)" }));

test("engine_pages_test", async () => {
  const ui = await start();
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const open = async (path) => { await real("tap Control_L+t"); await go(ui, path); return page(path); };
  /** The colour drawn at `x`, `y` of the page. */
  const drawn = async (tab, x, y) => {
    const { data } = await tab.send("Page.captureScreenshot", { format: "png" });
    return ui.eval(`(async () => { const i = new Image(); i.src = "data:image/png;base64,${data}"; await i.decode(); const c = document.createElement("canvas"); c.width = i.width; c.height = i.height;
      const g = c.getContext("2d"); g.drawImage(i, 0, 0); return [...g.getImageData(${x}, ${y}, 1, 1).data].slice(0, 3); })()`);
  };
  const dark = (colour) => colour.every((c) => c < 100);
  const need = (yes, what) => { if (!yes) throw new Error(what); console.log(`ok: ${what}`); };

  const parts = {
    // promise: #2818
    async fades() {
      for (const query of ["?on=body&how=transition", "?on=wrap&how=animation", "?on=body&how=script"]) {
        const tab = await open(serve("fade-in-from-clear", query));
        const faded = await until(`${query}: its fade ends`, async () => { const ms = await tab.eval("faded"); return ms >= 0 && [ms]; });
        need(faded[0] < 1500, `${query}: it showed as it started (${faded} ms)`);
      }
    },
    async lightDark() {
      await send({ do: "perform", title: "appearanceDark" });
      await send({ do: "setSetting", title: "darkenWebsites", url: "on" });
      for (const [query, what] of [["", "light-dark()"], ["?body=Canvas", "Canvas"], ["?panel=1&body=rgb(15,15,15)", "a panel"]]) {
        const tab = await open(serve("dark-websites-light-dark", query));
        await sleep(2500);
        await tab.eval("window.flips = 0");
        await sleep(2500);
        const flips = await tab.eval("window.flips");
        need(flips === 0, `${what}: the page's colour stays (${flips} changes)`);
        if (!query.includes("panel")) need(dark(await drawn(tab, 20, 20)), `${what}: and it is dark`);
      }
    },
    // promise: #2326
    async mail() {
      const tab = await open(serve("dark-websites-mail-scroll"));
      for (const top of [0, 1700, 3200]) {
        await tab.eval(`document.getElementById("scroller").scrollTop = ${top}; document.body.style.width = "${100 - top / 1000}%"`);
        await sleep(1800);
        need(dark(await drawn(tab, 20, 20)), `the app is dark with its mail at ${top}`);
      }
    },
    async lateApp() {
      const tab = await open(serve("dark-websites-delayed-light-app"));
      await until("the light app comes", () => tab.eval(`!!document.getElementById("app")`));
      await until("and is drawn dark", async () => dark(await drawn(tab, 300, 300)), 6000);
      await send({ do: "setSetting", title: "darkenWebsites", url: "off" });
      await send({ do: "perform", title: "appearanceAutomatic" });
    },
    async emoji() {
      const own = file("boost-tint-emoji").body.replace('"Apple Color Emoji"', "RedTest").replace("<style>", `<style>@font-face { font-family: RedTest; src: url(data:font/ttf;base64,${RED}); }`);
      pages["/boost-tint-emoji"] = { type: "text/html", body: own };
      const address = site.replace("127.0.0.1", "localhost") + "/boost-tint-emoji";
      await send({ do: "openTab", url: address });
      const tab = await until("the boosted page is loaded", () => target((url) => url === address));
      await until("a shape is purple", async () => { const [r, g, b] = await drawn(tab, 380, 100); return r > 140 && r < 155 && g < 50 && b > 220; });
      const red = await drawn(tab, 160, 160);
      picture("emoji");
      // The same page with no boost: Wine may draw no colours in a font at all, and then there are none to change.
      await send({ do: "openTab", url: site + "/boost-tint-emoji" });
      const plain = await until("the page without the boost is loaded", () => target((url) => url === site + "/boost-tint-emoji"));
      await until("and drawn", async () => (await drawn(plain, 160, 160))[1] < 60);
      const own_red = await drawn(plain, 160, 160);
      console.log(`without a boost the emoji is ${own_red}`);
      if (own_red[0] < 200 && process.argv[2].endsWith("yor-in-wine")) return console.log("not tried: the emoji's colours, which Wine doesn't draw");
      need(own_red[0] > 200 && own_red[2] < 60, `the emoji is red by itself (${own_red})`);
      need(red[0] < 190 && red[2] > 170, `and so is the red emoji (${red})`);
    },
    // promise: #2865
    async mark() {
      const mark = readFileSync(new URL("../brand/yor-mark-mono.svg", import.meta.url), "utf8").match(/ d="([^"]+)"/)[1];
      for (const [where, look, name, colour] of [["settings", "appearanceDark", "chrome_logo_dark.svg", "#fff"], ["history", "appearanceLight", "cra_logo_light.svg", "#000"]]) {
        await send({ do: "perform", title: look });
        await send({ do: "openTab", url: `chrome://${where}/` });
        const tab = await until(`${where} opens`, () => target((url) => url.startsWith(`chrome://${where}`)));
        const logo = await until("its header has a mark", () => tab.eval(`(() => { const find = (x) => x.nodeName === "CR-TOOLBAR" ? x : [...(x.shadowRoot?.children ?? []), ...x.children].reduce((a, c) => a || find(c), null);
          return find(document.documentElement)?.shadowRoot.getElementById("product-logo")?.currentSrc; })()`));
        need(logo.endsWith(name), `${where}: ${logo}`);
        await send({ do: "openTab", url: logo });
        const drawing = await (await until("the mark opens", () => target((url) => url === logo))).eval("document.documentElement.outerHTML");
        need(drawing.includes(mark) && drawing.includes(`"${colour}"`), `${where}: Yor's own, in ${colour}`);
        await sleep(300);
        picture(where);
      }
    },
    // A script of ours before the page's own may write a cookie, in its frames too: Chromium's network process goes on. And ours that no page sees
    // run in a frame whose own scripts are off.
    // promise: #2995
    async documentStart() {
      for (const name of ["cookie", "subframe", "noscript"]) pages[`/document-start-${name}.html`] = file(`document-start-${name}`);
      pages["/start.html"] = file("document-start-cookie");
      const tab = await open("/start.html"), worlds = [];
      await until("the page and its frames ran", async () => { const said = await tab.eval("__summary()"); if (said.includes("pending")) throw new Error(said); return true; });
      const cookies = await tab.eval("__summary()");
      console.log(cookies);
      need(/main=page:cookie sub=page:cookie/.test(cookies), "the filter's cookie is there before the scripts of the page and of its frame");
      need(await tab.eval("__noscript()") === "page:off isolated:off", "a frame runs no scripts of its own");
      tab.socket.addEventListener("message", ({ data }) => { const { method, params } = JSON.parse(data); if (method === "Runtime.executionContextCreated") worlds.push(params.context.auxData); });
      const { frameTree } = await tab.send("Page.getFrameTree");
      const quiet = frameTree.childFrames.find(({ frame }) => frame.url.includes("noscript")).frame.id;
      await tab.send("Runtime.enable");
      await until("but has ours", () => worlds.some((world) => world.frameId === quiet && world.type === "isolated"));
    },
    // The button for a side panel of Chrome's that the page's window hasn't.
    // promise: crash-new-tab-page-customize
    async customize() {
      await send({ do: "openTab", url: "chrome://new-tab-page/" });
      const tab = await until("Chrome's New Tab page opens", () => target((url) => url.startsWith("chrome://new-tab-page")));
      const press = `(() => { const b = document.querySelector("ntp-app")?.shadowRoot.querySelector("ntp-customize-buttons")?.shadowRoot.querySelector("cr-button"); b?.click(); return b?.id; })()`;
      need(await until("it has its button", () => tab.eval(press)) === "customizeButton", "its Customize button is pressed");
      await sleep(1500);
      need(await ui.eval("1 + 1") === 2, "and Yor goes on");
      // In a container, whose hidden window also has a page that loaded nothing.
      await send({ do: "act", id: await ui.eval(`document.querySelector("nav [aria-current=page]").closest("[data-row]").dataset.row`), title: "moveToContainer", url: "C0A7A1E5-0000-4000-8000-000000000002" });
      await until("it loads again in a container", () => ui.eval(`!!document.querySelector("nav .row > .container")`));
      await sleep(2500);
      const boxed = await until("and opens there", () => target((url) => url.startsWith("chrome://new-tab-page")));
      need(await until("it has its button there", () => boxed.eval(press)) === "customizeButton", "its button is pressed there");
      await sleep(1500);
      need(await ui.eval("1 + 1") === 2, "and Yor goes on there too");
      picture("customize");
    },
    // Print preview is as high as the page has room for.
    // promise: #3008
    async print() {
      pages["/sheet"] = "<title>Sheet</title><h1>Sheet</h1><p>To print</p>";
      const preview = async (tab, what, closes = true) => {
        const [wide, tall] = await tab.eval("[innerWidth, innerHeight]");
        await tab.eval("setTimeout(() => print(), 0); 1");
        const shown = await until(`${what}: the preview opens`, () => target((url) => url.startsWith("chrome://print")));
        await sleep(1500);
        const [w, h] = await shown.eval("[innerWidth, innerHeight]");
        picture(`print-${what.replaceAll(" ", "-")}`);
        console.log(`${what}: the page is ${wide} by ${tall}, its preview ${w} by ${h}`);
        if (closes) await real("tap Escape");
        if (closes) await until("Escape closes it", async () => !(await target((url) => url.startsWith("chrome://print"))));
        // Chrome's 25 on each side, and as high as there is room for.
        need(w <= wide - 50 && h > 480 && h <= tall, `${what}: its preview is as large as the page lets it be`);
      };
      await preview(await open("/sheet"), "a page");
      pages["/sheet-boxed"] = pages["/sheet"];
      await open("/sheet-boxed");
      await send({ do: "act", id: await ui.eval(`document.querySelector("nav [aria-current=page]").closest("[data-row]").dataset.row`), title: "moveToContainer", url: "C0A7A1E5-0000-4000-8000-000000000002" });
      await sleep(2500);
      await preview(await page("/sheet-boxed"), "another profile's page", false);
    },
  };
  const failed = [];
  for (const [name, steps] of Object.entries(parts)) {
    if (process.env.PART && process.env.PART !== name) continue;
    try { await steps(); } catch (error) { console.log(`FAILED in ${name}: ${error.message}`); failed.push(name); }
  }
  if (failed.length) throw new Error(`these fail: ${failed.join(", ")}`);
});
