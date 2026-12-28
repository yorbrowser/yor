// Picture in Picture as a stream changes size: the window keeps its width in the video's shape, small (#534) or tucked away past the screen's
// edge, where its strip stays and the way back is as wide. And it is there at once, without Chrome's fade (#2889).
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { go, out, page, pages, picture, quit, real, settled, sleep, start, test, until } from "./browser.mjs";

writeFileSync(`${out}/data/settings.json`, JSON.stringify({ ...settled, pictureInPictureTucksAway: true, autoPictureInPicture: false }));
// The stream draws as large as its canvas is; its colour doesn't matter here.
pages["/stream"] = { type: "text/html", body: readFileSync(new URL("../../Tests/Fixtures/Pages/video.html", import.meta.url), "utf8") };

// promise: #534
// promise: #2889
test("picture_size_test", async () => {
  const ui = await start("--window-size=800,600", "--autoplay-policy=no-user-gesture-required", "--disable-audio-output");
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/stream");
  const film = await page("/stream");
  await until("the stream plays", () => film.eval("v.videoWidth === 640 && !v.paused"));
  const [sx, sy, sw, sh] = await ui.eval("[screen.availLeft, screen.availTop, screen.availWidth, screen.availHeight]");
  const right = sx + sw;
  const run = (program, ...args) => execFileSync(program, args, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
  // [id, x, y, width, height] of its window.
  const seen = () => {
    const line = run("xwininfo", "-root", "-tree").match(/^\s*(0x\w+) "Picture in picture".*?(\d+)x(\d+)\+-?\d+\+-?\d+\s+\+(-?\d+)\+(-?\d+)\s*$/m);
    if (!line) throw new Error("it has no window");
    return [line[1], ...[4, 5, 2, 3].map((n) => Number(line[n]))];
  };
  const at = (what, is) => until(what, () => { const [, ...now] = seen(); if (!is(...now)) throw new Error(`it is at ${now}`); return now; }, 6000);
  const near = (a, b) => Math.abs(a - b) <= 2;

  // How see-through its window is said to be from its first moment on, 1 when nothing is said.
  const shows = film.eval(`v.requestPictureInPicture().then((w) => { window.pip = w; return 1; })`);
  const said = [];
  for (const end = Date.now() + 5000; Date.now() < end && said.length < 25;) {
    try {
      const [id] = seen(), told = run("xprop", "-id", id, "_NET_WM_WINDOW_OPACITY").match(/= (\d+)/), mapped = run("xwininfo", "-id", id).includes("IsViewable");
      if (mapped) said.push(told ? Number(told[1]) / 0xffffffff : 1);
    } catch { /* not there yet */ }
    await sleep(5);
  }
  await shows;
  console.log(`its opacity as it comes: ${said.slice(0, 12).map((n) => n.toFixed(2)).join(" ")}`);
  // PART=size: the sizes alone.
  if (process.env.PART !== "size") {
    if (!said.length || Math.min(...said) < 0.99) throw new Error("it fades in");
    console.log("ok: it is there at once");
  }
  picture("open");

  const turns = async (width, height) => {
    await film.eval(`c.width = ${width}; c.height = ${height}; 1`);
    await until(`the stream is ${width} by ${height}`, () => film.eval(`v.videoWidth === ${width} && v.videoHeight === ${height}`));
    // Chromium sizes its window for it a moment later.
    await sleep(900);
  };
  const w = Math.round(sh * (440 / 1084) * (16 / 9)), y = sy + 10;
  const drag = async (from, to) => { await real(`drag ${from.map(Math.round).join(" ")} ${to.map(Math.round).join(" ")}`); await sleep(300); await real(`release ${to.map(Math.round).join(" ")}`); };
  // Openbox keeps a tenth of a window on the screen: the strip is as wide.
  const strip = (width) => Math.max(24, Math.floor(width / 10));
  /** Tucked away at both edges, whatever the stream does, and back as wide. */
  const tucks = async (name, width) => {
    const [x] = await at(`${name}: in its corner`, (x, top, wide) => near(wide, width));
    const [, top, , tall] = seen().slice(1);
    for (const [side, to, away] of [["right", right - 1, right - strip(width)], ["left", sx, sx + strip(width) - width]]) {
      await drag([x + width / 2, top + tall / 4], [to, top + tall / 4 + 60]);
      await at(`${name}: tucked away at the ${side}`, (x) => near(x, away));
      for (const [vw, vh] of [[1280, 720], [720, 720], [640, 360]]) {
        await turns(vw, vh);
        await at(`${name}, ${side}: still, as wide, in the shape of ${vw} by ${vh}`, (x, y, wide, tall) => near(x, away) && near(wide, width) && near(tall, width * vh / vw));
      }
      picture(`${name}-${side}`);
      const [, y, , h] = seen().slice(1);
      await real(`click ${side === "right" ? right - 12 : sx + 12} ${Math.round(y + h / 2)}`);
      await at(`${name}: back from the ${side}, as wide`, (now, up, wide) => near(now, x) && near(wide, width));
      await sleep(700);
    }
  };
  await tucks("large", w);

  // As small as Arc's goes, less than Chromium's own smallest.
  await real(`move ${Math.round(right - 10 - w / 2)} ${y + 60}`);
  await real("down Control_L");
  for (let n = 0; n < 5; n++) await real(`scroll ${Math.round(right - 10 - w / 2)} ${y + 60} 5`);
  await real("up Control_L");
  const [, , small] = await at("made small", (x, y, wide) => wide < 284);
  await sleep(700);
  for (const [vw, vh] of [[1280, 720], [640, 360]]) {
    await turns(vw, vh);
    await at(`small, it doesn't grow at ${vw} by ${vh}`, (x, y, wide) => near(wide, small));
  }
  picture("small");
  await tucks("small", small);
  await quit();
});
