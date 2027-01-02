// A space's own picture tints itself [SpaceIconTint]: of one colour it is in the theme's ink, of several it has its colours while its
// space is open and two shades of the ink while it isn't.
import { flushSync, mount, unmount } from "svelte";
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import IconPicker from "../src/IconPicker.svelte";
import SpaceIcon from "../src/SpaceIcon.svelte";
import { evened, evenDock, evenEmoji, evenHeader, inkOf, inks, optical, strengths, tints } from "../src/picture";
import { core, css, number } from "./mac";
import { theWindow } from "./window";

/** What a canvas gives for a red and white flag with a clear corner. */
const flag = [216, 0, 39, 255, 255, 255, 255, 255, 0, 0, 0, 0];

describe("two shades of the ink", () => {
  it("are as strong as CraCore's: what stands out most from the theme has it whole", () => {
    expect([core("SpaceIconTint").includes("faintest = 0.34"), core("SpaceIconTint").includes("minimumAlpha: UInt8 = 26")]).toEqual([true, true]);
    // SpaceIconTintTests.twoShadesKeepAFlagsBandsApart and the ones after it.
    expect([...strengths(flag, false)]).toEqual([255, 87, 0]);
    expect([...strengths(flag, true)]).toEqual([87, 255, 0]);
    const blues = [...strengths([40, 60, 200, 255, 60, 80, 220, 255, 60, 80, 220, 128], true)];
    expect(blues.slice(0, 2)).toEqual([87, 255]);
    expect(blues[2]).toBeGreaterThanOrEqual(120);
    expect(blues[2]).toBeLessThanOrEqual(128);
    expect([...strengths([0, 0, 0, 0], true)]).toEqual([0]);
  });
});

describe("a space's picture", () => {
  const w = theWindow();
  beforeEach(() => { tints.set("ONE", { one: true, light: "", dark: "" }); tints.set("FLAG", { one: false, light: "url(light)", dark: "url(dark)" }); });
  let shown: Record<string, unknown> | undefined;
  afterEach(() => { if (shown) unmount(shown); shown = undefined; tints.clear(); });
  const icon = (image: string, tinted?: boolean) => {
    if (shown) unmount(shown);
    shown = mount(SpaceIcon, { target: document.body, props: { icon: { emoji: "", image, tinted }, size: 13 } });
    flushSync();
    return document.body.lastElementChild!.className;
  };
  it("says itself whether it takes the ink, whatever was switched on it before", () => {
    expect([icon("ONE"), icon("ONE", true)].map((c) => c.includes("tinted"))).toEqual([true, true]);
    expect([icon("FLAG"), icon("FLAG", true)].map((c) => c.includes("tinted"))).toEqual([false, false]);
    expect([icon("UNREAD"), icon("UNREAD", true)].map((c) => c.includes("tinted")), "until it is read").toEqual([false, true]);
  });
  it("of several colours is in two shades at the sidebar's foot while its space is closed, and fades", () => {
    const foot = () => [...document.querySelectorAll("footer .space i")].map((e) => [e.classList.contains("shut"), (e as HTMLElement).style.getPropertyValue("--shades")]);
    const dark = w.now.spaces[0]!.palette.dark ? "url(dark)" : "url(light)";
    const tell = w.retell((s) => ({ ...s, spaces: s.spaces.map((x, i) => (i < 2 ? { ...x, emoji: "", symbol: undefined, image: "FLAG" } : x)) }));
    expect(foot()).toEqual([[false, dark], [true, dark]]);
    tell({ ...w.now, spaces: w.now.spaces.map((x, i) => (i ? x : { ...x, image: "ONE" })) });
    expect(foot().map(([shut]) => shut)).toEqual([false, true]);
    expect(css("SpaceIcon.svelte", "i.two::before, i.two::after")).toContain(`transition: opacity ${number(core("SidebarHoverTiming"), "spaceDock")}s cubic-bezier(0.25, 0.1, 0.25, 1)`);
  });
  it("has no switch in the picker, which shows a space's Closed and Open, and a tab's once", () => {
    const picker = (image: string, kind: "space" | "tab") => {
      const app = mount(IconPicker, { target: document.body, props: { id: "s", icon: { emoji: "", image }, kind, x: 200, y: 200, up: false, palette: w.now.spaces[0]!.palette, send() {}, close() {} } });
      flushSync();
      const drop = document.querySelector(".popover .drop")!;
      const said = [document.querySelectorAll(".popover input[type=checkbox]").length, [...drop.querySelectorAll(".side")].map((e) => e.textContent!.trim()), [...drop.querySelectorAll("i:not(.ground)")].map((e) => e.classList.contains("shut"))];
      unmount(app);
      return said;
    };
    expect(picker("ONE", "space")).toEqual([0, ["Closed", "Open"], [false, false]]);
    expect(picker("FLAG", "space")).toEqual([0, ["Closed", "Open"], [true, false]]);
    expect(picker("FLAG", "tab")).toEqual([0, [], [false]]);
  });
  it("and every other icon fills its box as evenly with Normalize space icon sizes [SpaceIconSize]", () => {
    const square = (side: number, from: number, to: number, across = to) => { const c = new Uint8ClampedArray(side * side * 4); for (let y = from; y < to; y++) for (let x = from; x < across; x++) c[(y * side + x) * 4 + 3] = 255; return c; };
    const solid = inkOf(square(10, 3, 7), 10)!, thin = inkOf(square(10, 1, 9, 2), 10)!;
    expect(solid).toEqual({ x: 0.3, y: 0.3, w: 0.4, h: 0.4, full: 1 });
    expect([inkOf(new Uint8ClampedArray(64), 4), optical(thin.full), optical(solid.full)]).toEqual([undefined, 1, 0.76]);
    // The square's ink, 0.4 of its box, ends at 0.76 of it, the line's at all of it; both in the middle.
    expect([evened(solid).scale * 0.4, evened(thin).scale * 0.8].map((v) => Number(v.toFixed(3)))).toEqual([0.76, 1]);
    expect([evened(solid).x, evened(thin).x].map((v) => Number(v.toFixed(3)))).toEqual([0, 0.35]);
    expect(evenEmoji(14, { ...solid, w: 0.8, h: 0.8, full: 0.95 })).toBeLessThan(evenEmoji(14, { ...solid, w: 0.8, h: 0.8, full: 0.25 }));
    expect([evenHeader, evenDock(13), number(core("SpaceIconSize"), "headerTarget")]).toEqual([15, 14, 15]);
    inks.set("🟦", solid);
    w.retell((s) => ({ ...s, evenIcons: true, spaces: s.spaces.map((x, i) => (i ? x : { ...x, emoji: "🟦", symbol: undefined, image: undefined })) }));
    const sizes = () => ["h1 .emoji span", "footer .space span"].map((at) => (document.querySelector(at) as HTMLElement | null)?.style.fontSize);
    expect(sizes()).toEqual([`${evenEmoji(15, solid).toFixed(1)}px`, `${evenEmoji(14, solid).toFixed(1)}px`]);
    w.retell((s) => ({ ...s, evenIcons: undefined }));
    expect(sizes()).toEqual([undefined, undefined]);
    inks.clear();
  });
});
