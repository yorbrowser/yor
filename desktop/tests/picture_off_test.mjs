// Picture in Picture turned off for a site from its player (#3043), in the real browser: the "⋯" beside Minimize, its two choices,
// and the videos of that site, which stay in their tabs from then on. Another site's still goes out.
import { readFileSync } from "node:fs";
import { go, out, page, pages, picture, quit, real, shown, site, sleep, start, target, test, until } from "./browser.mjs";

const player = `<video src=/clip.mp4 loop autoplay style="position:absolute;left:40px;top:120px;width:480px;height:270px"></video>`;
Object.assign(pages, { "/clip.mp4": readFileSync(new URL("tone.mp4", import.meta.url)), "/today": `<title>Today</title>${player}`, "/always": `<title>Always</title>${player}`, "/notes": "<title>Notes</title><h1>Notes</h1>" });
// The same server by its other name is another site.
const other = `http://localhost:${new URL(site).port}/always`;

test("picture_off_test", async () => {
  const ui = await start("--window-size=1000,700", "--autoplay-policy=no-user-gesture-required", "--disable-audio-output");
  const row = async (title) => { await ui.eval(`[...document.querySelectorAll("nav .row")].find((e) => e.querySelector(".title")?.textContent === ${JSON.stringify(title)}).querySelector(".open").click()`); await until(`${title} is shown`, async () => (await shown(ui)) === title); };
  const isOut = (p) => p.eval("!!document.pictureInPictureElement");
  const plays = (p) => until("the video plays aloud", () => p.eval(`(() => { const v = document.querySelector("video"); return !v.paused && v.currentTime > 0.3 && !v.muted; })()`));
  const [sx, sy, sw, sh] = await ui.eval("[screen.availLeft, screen.availTop, screen.availWidth, screen.availHeight]");
  const w = Math.round(sh * (440 / 1084) * (16 / 9)), x = sx + sw - 10 - w, y = sy + 10;

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/notes");
  await page("/notes");
  /** The video goes out, and the `downs`-th choice of its options is taken. */
  const off = async (p, title, downs) => {
    await plays(p);
    await row("Notes");
    await until("its video goes out", () => isOut(p));
    await sleep(700);
    await real(`move ${x + Math.round(w / 2)} ${y + 50}`);
    await real(`move ${x + w - 97} ${y + 32}`);
    await sleep(400);
    picture(`${title}-player`);
    await real(`click ${x + w - 96} ${y + 32}`);
    await sleep(700);
    picture(`${title}-options`);
    for (let i = 0; i < downs; i++) await real("tap Down");
    await real("tap Return");
    await until("it goes back into its tab", async () => !(await isOut(p)));
    await until("and plays on there, the other tab still shown", async () => (await shown(ui)) === "Notes" && !(await p.eval(`document.querySelector("video").paused`)));
    await row(title);
    await plays(p);
    await row("Notes");
    await sleep(1500);
    if (await isOut(p)) throw new Error(`the video of ${title} went out again`);
    console.log("ok: left again, it stays in its tab");
    await p.eval(`document.querySelector("video").pause()`);
  };
  const kept = () => JSON.parse(readFileSync(`${out}/data/settings.json`, "utf8"));

  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/today");
  const today = await page("/today");
  await off(today, "Today", 1);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, other);
  const always = await until("the other site's film", () => target((url) => url === other));
  await until("is loaded", () => always.eval("document.readyState === 'complete'"));
  await off(always, "Always", 2);

  await row("Always");
  await ui.eval(`document.querySelector("[aria-label='Site Control Center']").click()`);
  const flip = `document.querySelector("[role=switch][aria-label^='Automatic Picture-In-Picture']")`;
  await until("the site's own switch says so", () => ui.eval(`${flip}?.getAttribute("aria-label").endsWith("Blocked")`));
  picture("switch");
  await ui.eval(`${flip}.click()`);
  await real("tap Escape");
  await ui.eval(`document.querySelector(".veil")?.click()`);
  await always.eval(`document.querySelector("video").play()`);
  await plays(always);
  await row("Notes");
  await until("turned on again there, it goes out", () => isOut(always));
  await quit();
  console.log("settings:", JSON.stringify(Object.fromEntries(Object.entries(kept()).filter(([name]) => /picture/i.test(name)))));
});
