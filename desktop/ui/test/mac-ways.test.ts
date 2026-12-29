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
