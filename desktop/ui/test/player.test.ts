// "Artwork gradient" (nowPlayingArtworkGradient): an open player takes its cover's colours [NowPlayingFillView.updateArtworkGradient].
import { readFileSync } from "node:fs";
import { flushSync } from "svelte";
import { beforeEach, describe, expect, it } from "vitest";
import type { PlayerCard, PlayerState } from "../src/host";
import { palettes } from "../src/picture";
import { bezier, cardEase, cardMs, rides } from "../src/motion";
import { drawer } from "../src/player";
import { core, css, mac, number } from "./mac";
import { theWindow } from "./window";

const w = theWindow();
const look = { dark: true, fill: "#111", ink: "#fff", title: "#fff", hover: "#222", placeholder: "#333", filled: "#fff", empty: "#444", knob: "#fff" };
const card = (id: string, more: Partial<PlayerCard> = {}): PlayerCard => ({ id, title: id, playing: true, previous: false, next: false, video: false, volume: 1, ...more });
const show = (player: Partial<PlayerState>) => w.retell((s) => ({ ...s, player: { cards: [card("a"), card("b")], look, ...player } }));
const point = (on: boolean) => { document.querySelector(".player")!.dispatchEvent(new PointerEvent(on ? "pointerenter" : "pointerleave")); flushSync(); };
const covers = () => w.sent.filter((c) => c.do === "player" && c.title === "covers").map((c) => (c as { ids: string[] }).ids);
const washes = () => [...document.querySelectorAll<HTMLElement>(".player article > i")];
const side = { action: "skipBack", symbol: "gobackward.15" };

describe("the open player's colours", () => {
  beforeEach(() => { w.sent = []; palettes.set("data:cover", "data:mixed"); });
  it("Arc's cards ask for their covers while they are open, once, and a call has none", () => {
    const cards = [card("a"), card("b"), card("c", { call: [] })], tell = show({ gradient: true, cards });
    expect(covers()).toEqual([]);
    point(true);
    expect(covers()).toEqual([["a", "b"]]);
    tell({ ...w.now });
    expect(covers(), "whatever the shell says next").toHaveLength(1);
    point(false);
    expect(covers()).toEqual([["a", "b"], []]);
  });
  it("and nothing when it is off", () => {
    show({});
    point(true); point(false);
    expect(covers()).toEqual([]);
  });
  it("are behind the card while it is open, as strong as on the Mac", () => {
    show({ gradient: true, cards: [card("a", { cover: "data:cover" })] });
    expect(washes()).toEqual([]);
    point(true);
    const [wash] = washes(), from = mac("Sidebar/NowPlayingFill");
    expect([washes().length, wash!.style.opacity, wash!.style.backgroundImage]).toEqual([1, "0.28", expect.stringContaining("data:mixed")]);
    expect(from).toContain("colors.isDark ? 0.28 : 0.34");
    const at = (name: string) => new RegExp(`fade\\.${name} = CGPoint\\(x: ([\\d.]+), y: ([\\d.]+)\\)`).exec(from)!.slice(1).map(Number), [x, y] = at("startPoint"), [ex, ey] = at("endPoint");
    const pc = (n: number) => `${Math.round(n * 100)}%`;
    // The Mac's y goes up.
    expect(css("Wash.svelte", "i")).toContain(`radial-gradient(${pc(ex! - x!)} ${pc(ey! - y!)} at ${pc(x!)} ${pc(1 - y!)}, #000, rgb(0 0 0 / 0.85), rgb(0 0 0 / 0.24))`);
    expect(from).toContain("[1.0, 0.85, 0.24]");
  });
  it("the player with artwork has them from the cover it shows, in its lighter strength on a light space", () => {
    const island = { name: "Aria", artwork: "data:cover", leading: side, trailing: side };
    show({ island: true, gradient: true, look: { ...look, dark: false }, cards: [card("a", { island })] });
    point(true);
    expect([washes().map((e) => e.style.opacity), covers()]).toEqual([["0.34"], []]);
    show({ island: true, cards: [card("a", { island })] });
    point(true);
    expect(washes()).toEqual([]);
  });
});

describe("the player with artwork opens and folds as the plain one, and the volume drawer moves with the card (#2878)", () => {
  const from = core("PlayerCardMotion"), island = (selector: string) => css("Island.svelte", selector);
  const numbers = (text: string) => text.match(/\d*\.\d+|\d+/g)!.map(Number);
  const [duration, ...curve] = [number(from, "duration"), ...numbers(/let curve:[^=]*= \(([^)]*)\)/.exec(from)![1]!)];
  const fade = (name: string) => { const [s, ...c] = numbers(new RegExp(`let ${name}:[^=]*\\n?\\s*= \\((.*)\\)`).exec(from)![1]!); return `${s}s cubic-bezier(${c.join(", ")})`; };
  it("on one curve, its contents on the card's top edge", () => {
    for (const file of ["Island.svelte", "Player.svelte"]) expect(css(file, "article"), file).toContain(`--ride: ${duration}s cubic-bezier(${curve.join(", ")});`);
    expect(island(".rest, .full")).toContain(`--in: opacity ${fade("titleFadeIn")}; --away: opacity ${fade("titleFadeOut")};`);
    for (const [selector, how] of [[".rest", "--in"], [".open .rest", "--away"], [".full", "--away"], [".open .full", "--in"]] as const) expect(island(selector), selector).toContain(`transition: var(${how})`);
    expect([island(".full"), island(".open .full")]).toEqual([expect.stringContaining("translate: 0 var(--drop); opacity: 0;"), expect.stringContaining("translate: 0 0; opacity: 1;")]);
    show({ island: true, cards: [card("a", { island: { name: "Aria", leading: side, trailing: side } })] });
    const full = document.querySelector<HTMLElement>(".full")!;
    expect(parseFloat(full.style.getPropertyValue("--drop"))).toBe(parseFloat(full.style.height) - 30);
  });
  it("its slider from under the card's edge", () => {
    expect([cardMs / 1000, cardEase(0.3)]).toEqual([duration, bezier(...(curve as [number, number, number, number]))(0.3)]);
    const node = document.createElement("div"), way = (out: boolean, x: number) => { const r = rides(node, { by: drawer, out }), t = r.easing!(x); return parseFloat(r.css!(t, 1 - t).split(" ")[2]!); };
    expect([way(false, 0), way(false, 1), way(true, 1), way(true, 0)]).toEqual([33, 0, 0, 33]);
    // Both ways it is on the card's own curve: a fifth of the way in time, as far along coming as going.
    expect(33 - way(false, 0.2)).toBeCloseTo(way(true, 0.8));
    for (const file of ["Island", "Player"]) expect(readFileSync(`src/${file}.svelte`, "utf8")).toContain("in:rides={{ by: drawer }} out:rides={{ by: drawer, out: true }}");
  });
});
