// Small ways of the Mac's window: when the list scrolls by itself, what a hover, a rename or a drag changes, and how things come and go.
import { flushSync } from "svelte";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import type { Row, ShellState } from "../src/host";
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
