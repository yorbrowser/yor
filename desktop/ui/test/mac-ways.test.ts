// Small ways of the Mac's window: when the list scrolls by itself, what a hover, a rename or a drag changes, and how things come and go.
import { type Component, flushSync, mount, unmount } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import BoostList from "../src/BoostList.svelte";
import type { Command, Row, ShellState } from "../src/host";
import type { MenuItem } from "../src/menus";
import SearchEngines from "../src/SearchEngines.svelte";
import peekLook from "../src/peek.json";
import { css, mac, number } from "./mac";
import { inSpace, row, theWindow } from "./window";

const list = (...ids: string[]) => ids.map((id) => row(id, id));

describe("the sidebar's list", () => {
  const w = theWindow();
  const real = Element.prototype.scrollIntoView;
  let came: (string | undefined)[];
  beforeEach(() => { came = []; Element.prototype.scrollIntoView = function (this: HTMLElement) { came.push(this.dataset.row ?? this.className); }; });
  afterEach(() => { Element.prototype.scrollIntoView = real; });

  it("goes to the open row as it changes, not at each state nor in a drag [SidebarReveal]", () => {
    const tell = w.retell((s) => ({ ...inSpace(s, { today: list("a", "b", "c"), selectedTab: "a" }), reveals: 0 }));
    expect(came).toEqual(["a"]);
    // A page's title, its progress, another tab's: the list is where the hand left it.
    tell({ ...w.now, loading: true });
    tell(inSpace(w.now, { today: [...list("a", "b"), row("c", "Another title")] }));
    expect(came).toEqual(["a"]);
    tell(inSpace(w.now, { selectedTab: "c" }));
    expect(came).toEqual(["a", "c"]);
    tell({ ...w.now, reveals: 1 });
    expect(came, "asked for").toEqual(["a", "c", "c"]);
    tell({ ...w.now, ring: "b" });
    tell({ ...w.now, ring: undefined });
    expect(came, "the keys' ring, which leaves the list where it was").toEqual(["a", "c", "c", "b"]);
    w.fire(w.row("a"), "dragstart", {}, { dataTransfer: { types: [], setData() {}, getData: () => "", effectAllowed: "all" } });
    tell(inSpace(w.now, { selectedTab: "b" }));
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: { types: [], dropEffect: "none", getData: () => "" } });
    tell({ ...w.now, loading: false });
    expect(came, "a row is dragged").toEqual(["a", "c", "c", "b"]);
  });

  it("goes to a tab opened behind the page, once, and the open one stays [SpaceListView.showOpenedTab]", () => {
    const tell = w.retell((s) => ({ ...inSpace(s, { today: list("a", "b"), selectedTab: "a" }), reveals: 0 }));
    came = [];
    tell({ ...inSpace(w.now, { today: list("a", "b", "c") }), openedRow: { id: "c", n: 1 } });
    expect(came).toEqual(["c"]);
    tell({ ...w.now, loading: true, openedRow: { id: "c", n: 1 } });
    expect(came, "at no other state").toEqual(["c"]);
    tell({ ...w.now, openedRow: { id: "b", n: 2 } });
    expect(came).toEqual(["c", "b"]);
    expect(w.row("a").querySelector("[aria-current=page]") ?? w.row("a").getAttribute("aria-current")).toBeTruthy();
  });
});

describe("a folder's preview", () => {
  const w = theWindow();
  beforeEach(() => { vi.useFakeTimers(); });
  afterEach(() => { vi.useRealTimers(); });
  const wait = (ms: number) => { vi.advanceTimersByTime(ms); flushSync(); };
  const over = (title: string) => w.fire(w.face(title), "pointermove", { clientX: 40, clientY: 40 });
  const folder = (id: string) => ({ ...row(id, id, { children: list(`${id} 1`) }), expanded: false, count: 1 });
  const show = () => w.retell((s) => ({ ...inSpace(s, { pinned: [folder("f"), folder("g")] }), folderPreviews: true }));
  const said = () => w.sent.filter((c) => c.do === "folderPreview").map((c) => (c as { title: string; id?: string }).id ?? (c as { title: string }).title);

  it("goes without taking the next folder's with it (#743)", () => {
    const tell = show();
    over("f"); wait(400);
    tell({ ...w.now, folderPreview: { id: "f", title: "f", tabs: [], adds: false, height: 98 } });
    over("g"); wait(150);
    expect(said()).toEqual(["f", "close"]);
    tell({ ...w.now, folderPreview: undefined });
    wait(300);
    expect(said()).toEqual(["f", "close", "g"]);
  });
  it("stays away while a name is typed or the spaces are swiped (#2431)", () => {
    let tell = show();
    tell({ ...w.now, renaming: "a name" });
    over("f"); wait(400);
    expect(said()).toEqual([]);
    tell({ ...w.now, renaming: undefined });
    tell = show();
    w.fingers({ phase: "began", touch: true });
    document.querySelector("header")!.dispatchEvent(new WheelEvent("wheel", { deltaX: 40, bubbles: true })); flushSync();
    over("f"); wait(400);
    expect(said()).toEqual([]);
    // One that is there goes as either begins.
    tell = show();
    over("f"); wait(400);
    tell({ ...w.now, folderPreview: { id: "f", title: "f", tabs: [], adds: false, height: 98 } });
    tell({ ...w.now, renaming: "a name" });
    expect(said()).toEqual(["f", "close"]);
  });
});

describe("the downloads' list over what is above the Library button [SidebarView.coverBelowList]", () => {
  const w = theWindow();
  it("has the player and the update's card out of sight and out of reach while it is open (#1747)", () => {
    const look = { dark: false, fill: "white", ink: "black", title: "black", hover: "white", placeholder: "white", filled: "white", empty: "white", knob: "white" };
    const player = { cards: [{ id: "a", title: "A song", playing: true }], look };
    const tell = w.retell((s) => ({ ...s, player, updateCard: { title: "Yor 9 is ready", kind: "ready" } }) as unknown as ShellState);
    const below = () => [".player", ".card"].map((of) => document.querySelector(`aside .below ${of}`)!.closest(".below")!.classList.contains("covered"));
    expect(below()).toEqual([false, false]);
    tell({ ...w.now, downloads: { rows: [{ id: "d", name: "file.zip" }] } } as unknown as ShellState);
    expect(below()).toEqual([true, true]);
    tell({ ...w.now, downloads: {} } as unknown as ShellState);
    expect(below()).toEqual([false, false]);
    // As the tabs behind the rows: out in 0.18 s, then gone; back once the rows have left.
    expect(css("Sidebar.svelte", ".below.covered")).toContain("visibility: hidden; opacity: 0; transition: opacity 0.18s ease-in-out, visibility 0s 0.18s");
    expect(css("Sidebar.svelte", ".below")).toContain("transition: opacity 0.13s ease-in-out 0.11s");
  });
});

describe("rows that leave near the end of a scrolled list [SidebarListHeight.document]", () => {
  const w = theWindow(), names = ["clientHeight", "scrollHeight", "scrollTop", "offsetTop"] as const;
  const nav = () => document.querySelector<HTMLElement>("section:not([inert]) nav")!;
  // Rows 40 high in a list of 200, which can't be scrolled past its end.
  const content = (list: Element) => 40 * [...list.querySelectorAll<HTMLElement>("[data-row]")].filter((r) => r.style.position !== "absolute").length;
  const tall = (list: Element) => Math.max(200, content(list) + Math.max(24, parseFloat(list.querySelector<HTMLElement>(".rest")!.style.minHeight) || 0));
  let real: (PropertyDescriptor | undefined)[], at: number;
  beforeEach(() => {
    at = 0;
    real = names.map((n) => Object.getOwnPropertyDescriptor(HTMLElement.prototype, n));
    const is = { clientHeight: () => 200, scrollHeight(this: HTMLElement) { return this === nav() ? tall(this) : 0; }, offsetTop(this: HTMLElement) { return this.matches(".rest") ? content(this.parentElement!) : 0; } };
    for (const [n, get] of Object.entries(is)) Object.defineProperty(HTMLElement.prototype, n, { configurable: true, get });
    Object.defineProperty(HTMLElement.prototype, "scrollTop", { configurable: true, get(this: HTMLElement) { return this === nav() ? (at = Math.min(at, tall(this) - 200)) : 0; }, set(to: number) { at = Math.max(0, Math.min(to, tall(nav()) - 200)); } });
  });
  afterEach(() => { names.forEach((n, i) => { if (real[i]) Object.defineProperty(HTMLElement.prototype, n, real[i]); else delete (HTMLElement.prototype as unknown as Record<string, unknown>)[n]; }); });

  it("leave the ones above in place, and the room goes as the list scrolls up", () => {
    const many = list(..."abcdefgh"), end = (expanded: boolean) => ({ ...row("F", "F", { children: list("1", "2", "3") }), folder: true, expanded });
    const tell = w.retell((s) => inSpace(s, { pinned: [], today: [...many, end(true)], favorites: [] }));
    expect(content(nav())).toBe(480);
    nav().scrollTop = 1000;
    expect(at).toBe(304);
    tell(inSpace(w.now, { today: [...many, end(false)] }));
    expect([content(nav()), nav().scrollTop]).toEqual([360, 304]);
    const room = () => tall(nav()) - content(nav());
    expect(room()).toBe(144);
    nav().scrollTop = 250;
    nav().dispatchEvent(new Event("scroll"));
    expect([nav().scrollTop, room()]).toEqual([250, 90]);
    nav().scrollTop = 0;
    nav().dispatchEvent(new Event("scroll"));
    expect([room(), nav().querySelector<HTMLElement>(".rest")!.style.minHeight]).toEqual([24, ""]);
    // No row left in what shows: the list comes to its rows.
    nav().scrollTop = 1000;
    tell(inSpace(w.now, { today: list("a") }));
    expect(nav().scrollTop).toBe(0);
  });
});

describe("a split's row", () => {
  const w = theWindow();
  const split = (more: Partial<Row> = {}): Row => ({ ...row("s", "s", { children: list("1", "2", "3") }), folder: false, split: { named: false }, ...more } as unknown as Row);
  const at = () => document.querySelector<HTMLElement>("section:not([inert]) nav [data-row=s]")!;

  it("shortens its last pane alone for its button [SplitRowView.layout]", () => {
    w.retell((s) => inSpace(s, { pinned: [split()], today: list("a"), selectedTab: "a" }));
    const inside = at().querySelector(".cell")!.parentElement!;
    // Equal columns, whose panes a margin makes shorter and never narrower than each other; the lines and the button take no room.
    expect([...inside.children].map((e) => e.className.split(" ")[0])).toEqual(["cell", "cell", "cell", "close"]);
    expect(inside.querySelectorAll(".cell > i")).toHaveLength(2);
    const from = mac("Sidebar/List/SidebarRowViews").split("enum SplitRowMetrics")[1]!, m = (name: string) => number(from, name);
    expect(css("SplitRow.svelte", ".split")).toContain(`display: grid; grid-auto-flow: column; grid-auto-columns: minmax(0, 1fr); gap: ${m("cellGap")}px;`);
    expect(css("SplitRow.svelte", ".split")).toContain(`padding: 0 ${m("cellInset")}px`);
    expect(css("SplitRow.svelte", ".close.row")).toContain(`position: absolute; right: ${m("buttonInset")}px`);
    expect(css("SplitRow.svelte", ".split:is(:hover, :has(> .close:focus-visible)) > :has(+ .close)")).toBe(`margin-right: ${m("cellToButton") + m("button") + m("buttonInset") - m("cellInset")}px;`);
    expect(css("SplitRow.svelte", "i")).toContain(`position: absolute; left: -${m("cellGap") / 2 + 0.5}px`);
  });
  it("open in Today, has the ✕ of every pane while the pointer is on the row [refreshButtons]", () => {
    w.retell((s) => inSpace(s, { today: [split()], pinned: [], selectedTab: "1" }));
    expect(at().querySelectorAll(".cell > .close")).toHaveLength(3);
    expect(css("SplitRow.svelte", ".split:hover .close:not(.instead), .cell:hover .close, .close:focus-visible")).toBe("display: grid;");
  });
});

describe("a row whose name is typed", () => {
  const w = theWindow();
  it("has the field alone: no button, no count [refreshButtons]", () => {
    const folder = (id: string, more: Partial<Row> = {}): Row => ({ ...row(id, id, { children: list(`${id} 1`, `${id} 2`) }), expanded: false, count: 2, ...more });
    const shown = { row: row("p", "p"), list: "f2", index: 0 };
    const tell = w.retell((s) => ({ ...inSpace(s, { pinned: [folder("f"), folder("g", { peeked: [shown] })], today: [row("t", "t"), folder("k", { kind: "tabs" }), { ...folder("s"), folder: false, split: { named: false } } as unknown as Row], favorites: [] }), renaming: undefined }));
    // What is beside the row's own button: how many buttons, and a count.
    const beside = (id: string) => { const at = document.querySelector(`section:not([inert]) [data-row="${id}"]`)!; return [at.querySelectorAll(".close").length, at.querySelectorAll(".tabs").length]; };
    const all = () => ["f", "g", "t", "k", "s"].map(beside);
    expect(all()).toEqual([[0, 1], [1, 0], [1, 0], [2, 0], [1, 0]]);
    for (const [i, id] of ["f", "g", "t", "k", "s"].entries()) {
      tell({ ...w.now, renaming: id });
      expect(all()[i], id).toEqual([0, 0]);
      expect(document.querySelector(`section:not([inert]) [data-row="${id}"] input`), id).not.toBeNull();
    }
  });
});

describe("a Tidy Tabs group's name", () => {
  const w = theWindow();
  it("stays plain under the pointer: only its buttons come [GroupHeaderRowView]", () => {
    w.retell((s) => inSpace(s, { today: [{ ...row("k", "k", { children: list("1") }), kind: "tabs", expanded: true }] }));
    expect(document.querySelector<HTMLElement>("section:not([inert]) [data-row=k]")!.dataset.flat).toBe("true");
    // `:where`: no stronger than it was, for the rows that have a colour of their own.
    expect(css("TabRow.svelte", ".row:hover:where(:not([data-flat]))")).toBe("background-color: var(--hover);");
    expect(css("TabRow.svelte", ".row:hover")).toBe("");
    expect(mac("Sidebar/List/SidebarRowViews").split("final class GroupHeaderRowView")[1]!.split("\nfinal class ")[0]).not.toContain("hoverFill");
  });
});

describe("a tab dragged over the favorites [SpaceColumnView.dropChanged]", () => {
  const w = theWindow(), real = [Element.prototype.getBoundingClientRect, Element.prototype.animate] as const;
  afterEach(() => { [Element.prototype.getBoundingClientRect, Element.prototype.animate] = real; });
  it("slides the list under them as a line opens and closes, in 0.15 s", () => {
    const tiles = () => document.querySelector<HTMLElement>("section:not([inert]) .favorites")!, ran: { frames: Keyframe[]; how: KeyframeAnimationOptions }[] = [];
    Element.prototype.getBoundingClientRect = function (this: Element) { return this === tiles() ? new DOMRect(0, 0, 248, this.querySelector(".slot") ? 104 : 48) : new DOMRect(); };
    window.matchMedia = ((query: string) => ({ matches: !query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} })) as never;
    Element.prototype.animate = function (this: Element, frames: Keyframe[], how: KeyframeAnimationOptions) { if (this === tiles()) ran.push({ frames, how }); return { cancel() {}, onfinish: null } as never; } as never;
    w.retell((s) => inSpace(s, { favorites: list("1", "2", "3", "4"), today: list("a") }));
    const data = { types: [], setData() {}, getData: () => "", effectAllowed: "all", dropEffect: "none" };
    w.fire(w.row("a"), "dragstart", {}, { dataTransfer: data });
    w.fire(tiles(), "dragover", { clientX: 20, clientY: 20 }, { dataTransfer: data });
    expect(tiles().querySelector(".slot")).not.toBeNull();
    expect(ran).toEqual([{ frames: [{ height: "48px" }, { height: "104px" }], how: { duration: 150, easing: "ease-out" } }]);
    w.fire(tiles(), "dragleave", {}, { dataTransfer: data });
    expect(ran.at(-1)!.frames).toEqual([{ height: "104px" }, { height: "48px" }]);
    w.fire(w.row("a"), "dragend", {}, { dataTransfer: data });
    // The tiles keep their own height while the line opens.
    expect(css("Sidebar.svelte", ".favorites")).toContain("align-content: start");
  });
});

describe("a row closed with its ✕ [SpaceListView.sync]", () => {
  const w = theWindow(), real = [Element.prototype.matches, Element.prototype.getBoundingClientRect, window.getComputedStyle] as const;
  afterEach(() => { [Element.prototype.matches, Element.prototype.getBoundingClientRect, window.getComputedStyle] = real; });
  it("fades as the pointer had it: with its grey and its ✕", () => {
    window.matchMedia = ((query: string) => ({ matches: !query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} })) as never;
    Element.prototype.animate = (() => ({ cancel() {}, onfinish: null, finished: new Promise(() => {}) })) as never;
    Element.prototype.getBoundingClientRect = () => new DOMRect(0, 10, 200, 40);
    const tell = w.retell((s) => inSpace(s, { today: list("a", "b", "c"), selectedTab: "a" }));
    const [under, other] = [w.row("b"), w.row("c")], hovered = () => under.style.pointerEvents !== "none";
    Element.prototype.matches = function (this: Element, of: string) { return of === ":hover" ? this === under && hovered() : real[0].call(this, of); } as never;
    window.getComputedStyle = ((e: Element) => {
      const is: Record<string, string> = { "background-color": e === under && hovered() ? "rgb(1, 2, 3)" : "rgba(0, 0, 0, 0)", display: e.matches(".close") ? (under.contains(e) && hovered() ? "grid" : "none") : "flex" };
      return { getPropertyValue: (name: string) => is[name] ?? "" };
    }) as never;
    tell(inSpace(w.now, { today: list("a") }));
    expect([under.isConnected, under.style.pointerEvents]).toEqual([true, "none"]);
    expect([under.style.backgroundColor, under.querySelector<HTMLElement>(".close")!.style.display]).toEqual(["rgb(1, 2, 3)", "grid"]);
    expect([other.style.backgroundColor, other.querySelector<HTMLElement>(".close")!.style.display]).toEqual(["", ""]);
  });
});

describe("find in page under a bar that hides until it is needed [FindBarPlacement]", () => {
  const w = theWindow();
  it("hangs lower while that is out, and moves with it (#405)", () => {
    const bar = { left: [], right: [], lead: "", host: "one.test", path: "", loading: false }, out = (on: boolean, more: object = {}) => ({ out: on, ms: [160, 120], ...more });
    const page = (s: ShellState) => s.spaces.find((p) => p.id === s.focusedSpace)!.selectedTab!;
    const floats = (s: ShellState) => ({ ...s, addressInBar: true, navigationInBar: true, page: { find: { page: page(s), query: "", focus: 1 } }, floatBar: out(false),
      panes: { panes: [{ id: page(s), title: "One", frame: { x: 0, y: 0, width: 862, height: 758 }, focused: true, empty: false, bar, floats: true, options: [] }], pins: [], dividers: [], pill: 0, pillHover: 0, glow: false } }) as unknown as ShellState;
    window.matchMedia = ((query: string) => ({ matches: !query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} })) as never;
    Element.prototype.animate = (() => ({ cancel() {}, onfinish: null, finished: new Promise(() => {}) })) as never;
    const tell = w.retell(floats), find = () => document.querySelector<HTMLElement>("[role=search]")!, at = () => [find().style.translate, find().style.transition];
    expect(at()[0]).toBe("0px");
    tell({ ...w.now, floatBar: out(true) });
    expect(at()).toEqual(["0px 32px", "translate 160ms ease-out"]);
    // The interface takes the clicks where it has come to.
    const told = () => w.sent.filter((c) => c.do === "notice").length, before = told();
    w.fire(find(), "transitionend");
    expect(told()).toBeGreaterThan(before);
    tell({ ...w.now, floatBar: out(false) });
    expect(at()).toEqual(["0px", "translate 120ms ease-in"]);
    // A page with a bar that stays is under it already; the window's own strip is over the page's top.
    tell({ ...w.now, floatBar: out(true), panes: { ...w.now.panes!, panes: w.now.panes!.panes.map((p) => ({ ...p, floats: undefined })) } });
    expect(at()[0]).toBe("0px");
    tell({ ...w.now, panes: undefined, floatBar: out(true, { title: true }) });
    expect(at()[0]).toBe("0px 32px");
    // Each page's own: a Peek's bar moves the one of the Peek.
    const peek = { id: "P", url: "https://a.test/", title: "A", phase: "shown", fill: "red", ink: "red", floats: true, bar } as unknown as ShellState["peek"];
    tell({ ...w.now, peek, floatBar: out(true), page: { find: { page: "P", query: "", focus: 1 } } });
    expect(at()[0]).toBe("0px 32px");
    tell({ ...w.now, peek: { ...peek!, floats: undefined } });
    expect(at()[0]).toBe("0px");
  });
});

describe("the page behind a Peek [showPeekVeil]", () => {
  const w = theWindow(), real = Element.prototype.getBoundingClientRect;
  beforeEach(() => { vi.useFakeTimers(); });
  afterEach(() => { vi.useRealTimers(); Element.prototype.getBoundingClientRect = real; });
  it("steps back from the click on, while the link is still looked for, and not once more as the card comes", () => {
    // The page's card as a browser lays it out, drawn at its scale.
    Element.prototype.getBoundingClientRect = function (this: HTMLElement) {
      if (this.tagName !== "MAIN") return new DOMRect();
      const [x = 1, y = 1] = (this.style.transform.match(/[\d.]+/g) ?? []).map(Number);
      return new DOMRect(338 + 430 * (1 - x), 10 + 370 * (1 - y), 860 * x, 740 * y);
    };
    window.matchMedia = ((query: string) => ({ matches: !query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} })) as never;
    Element.prototype.animate = (() => ({ cancel() {}, onfinish: null, finished: new Promise(() => {}) })) as never;
    const back = () => { flushSync(); return Number(/scale\(([\d.]+)/.exec(document.querySelector("main")!.style.transform)?.[1] ?? 1); };
    const peek = { id: "P", url: "https://a.test/", title: "A", phase: "finding", fill: "red", ink: "red" } as unknown as ShellState["peek"];
    const tell = w.retell((s) => ({ ...s, peek }));
    vi.advanceTimersByTime(100);
    const found = back();
    expect(found).toBeLessThan(1);
    tell({ ...w.now, peek: { ...peek!, phase: "opening", origin: [400, 300, 90, 20] } });
    expect(back()).toBe(found);
    vi.advanceTimersByTime(50);
    expect(back()).toBeLessThan(found);
    // Closed before its card came, the page comes back as it left [hidePeekVeil]; one expanded leaves it there at once.
    tell({ ...w.now, peek: undefined });
    expect(back()).toBe(1);
    tell({ ...w.now, peek });
    vi.advanceTimersByTime(100);
    tell({ ...w.now, peek: undefined });
    vi.advanceTimersByTime(20);
    expect(back()).toBeLessThan(1);
    vi.advanceTimersByTime(2000);
    expect(back()).toBe(1);
  });
  it("and its card starts a frame after it is there [PeekChrome.lead]", () => {
    const lead = /static let lead: CFTimeInterval = 1\.0 \/ (\d+)/.exec(mac("Windows/PeekChrome"))![1];
    expect(peekLook.lead).toBe(Math.round(1000 / Number(lead)));
  });
});

describe("the Library, as something chosen in the command bar closes it [closeLibrary]", () => {
  const w = theWindow();
  beforeEach(() => { vi.useFakeTimers(); });
  afterEach(() => { vi.useRealTimers(); });
  it("goes in 0.1 s, and on its spring otherwise", () => {
    window.matchMedia = ((query: string) => ({ matches: !query.includes("reduced-motion"), addEventListener() {}, removeEventListener() {} })) as never;
    Element.prototype.animate = (() => ({ cancel() {}, onfinish: null, finished: new Promise(() => {}) })) as never;
    const library = { page: "spaces" } as unknown as ShellState["library"], bar = { placeholder: "", query: "", push: { version: 1, text: "", selected: false }, previewVersion: 0, selected: 0, rows: [], places: 2 } as unknown as ShellState["bar"];
    const there = () => { flushSync(); return !!document.querySelector(".side.receding"); }, wait = (ms: number) => { vi.advanceTimersByTime(ms); return there(); };
    const tell = w.retell((s) => ({ ...s, bar: undefined, library: undefined }));
    const gone = (more: Partial<ShellState>) => {
      tell({ ...w.now, library, bar: undefined }); wait(3000);
      tell({ ...w.now, ...more });
      expect(there()).toBe(true);
      tell({ ...w.now, library: undefined, bar: undefined });
      return [wait(60), wait(80)];
    };
    expect(gone({ bar })).toEqual([true, false]);
    expect(gone({})).toEqual([true, true]);
  });
});

describe("Enter and Escape while a word is being composed", () => {
  const w = theWindow(), said: Command[] = [];
  let alone: Record<string, unknown> | undefined;
  afterEach(() => { if (alone) void unmount(alone); alone = undefined; said.length = 0; });
  const show = (what: Component<any>, props: object) => { alone = mount(what, { target: document.body, props: { send: (c: Command) => said.push(c), open: (items: MenuItem[]) => items.filter((i) => i !== "line").find((i) => i.title === "Rename")!.pick!(), ...props } }); flushSync(); };
  /** The keys are the input method's until the word is there [NSTextInputClient]. */
  const theirs = (field: () => Element | null) => {
    const on = field()!, before = [w.sent.length, said.length];
    expect(on).toBeInstanceOf(HTMLInputElement);
    for (const [key, code] of [["Enter", 13], ["Escape", 27]] as const) expect(w.key(key, code, { isComposing: true }, on).defaultPrevented, key).toBe(false);
    expect([w.sent.length, said.length, field() === on]).toEqual([...before, true]);
    return on;
  };
  const field = (name: string) => () => document.querySelector(`input[aria-label="${name}"]`);

  it("in a row's name", () => {
    w.retell((s) => ({ ...inSpace(s, { today: list("a") }), renaming: "a" }));
    const on = theirs(field("Name"));
    w.key("Enter", 13, {}, on);
    expect(w.last("renameItem")).toMatchObject({ id: "a", on: true });
  });
  it("in the search of a folder's preview", () => {
    w.retell((s) => ({ ...inSpace(s, { pinned: [{ ...row("f", "f", { children: list("1") }), expanded: false, count: 1 }] }), folderPreviews: true, folderPreview: { id: "f", title: "f", tabs: [], adds: true, height: 98 } }) as unknown as ShellState);
    theirs(field("Search f…"));
  });
  it("in a theme's colour", () => {
    w.menu(document.querySelector("h1")!);
    w.choose("Edit Theme Color…");
    const on = theirs(field("Hex color"));
    w.key("Enter", 13, {}, on);
    expect(w.last("theme")).toMatchObject({ title: "hex" });
  });
  it("in a search engine's fields", () => {
    show(SearchEngines, { engines: { list: [], sites: [], taken: 0 } });
    const on = field("Address")() as HTMLInputElement;
    on.value = "https://a.test/?q=%s";
    w.fire(on, "input");
    theirs(field("Address"));
    w.key("Enter", 13, {}, on);
    expect(said).toEqual([{ do: "engine", title: "add", url: "https://a.test/?q=%s" }]);
  });
  it("in a Boost's name", () => {
    show(BoostList, { boosts: [{ id: "b", name: "Dark", host: "a.test", on: true, builtIn: false, canShare: false }], dark: false });
    w.fire(document.querySelector(".list .row")!, "contextmenu");
    const on = theirs(field("Name")) as HTMLInputElement;
    on.value = "Darker";
    w.key("Enter", 13, {}, on);
    expect(said).toHaveLength(1);
  });
  it("in the spaces of a Little Window's menu", () => {
    w.retell((s) => ({ ...s, little: { id: "L", url: "http://a.test/", card: false, host: "a.test", insecure: true, space: "Space", chevron: true, tones: { light: false }, extensions: [], extensionsOpen: false, menu: [row("a", "Studio")] } }) as unknown as ShellState);
    const on = theirs(field("Search Spaces"));
    w.key("Enter", 13, {}, on);
    expect(w.last("little")).toMatchObject({ title: "openIn", url: "a" });
  });
});
