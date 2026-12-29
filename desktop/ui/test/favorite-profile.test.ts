import { describe, expect, it } from "vitest";
import type { Row, ShellState, Space } from "../src/host";
import { splitMenu, tabMenu, type MenuItem } from "../src/menus";
import { theWindow } from "./window";

describe("A shared favorite", () => {
  const w = theWindow();
  const find = (items: MenuItem[] | undefined, title: string) => items?.find((i) => i !== "line" && i.title === title) as Exclude<MenuItem, "line"> | undefined;
  const profiles = [{ name: "Default" }, { id: "p1", name: "Work" }];
  const told = (change: (space: Space, row: Row) => void): { s: ShellState; space: Space; row: Row } => {
    w.retell((s) => { const space = s.spaces.find((x) => x.id === s.focusedSpace)!, row = space.today[0]!; space.favorites = [row]; change(space, row); return { ...s, profiles }; });
    const s = w.now, space = s.spaces.find((x) => x.id === s.focusedSpace)!;
    return { s, space, row: space.favorites[0]! };
  };

  it("moves to another profile's, its own ticked", () => {
    const { s, space, row } = told((space) => { space.sharedFavorites = true; space.profile = "p1"; });
    const under = find(find(tabMenu(row, false, space, s), "Move to")?.under, "Profile")!.under as Exclude<MenuItem, "line">[];
    expect(under.map((i) => [i.title, !!i.on, i.run])).toEqual([["Default", false, { do: "act", id: row.id, title: "moveToProfile" }], ["Work", true, { do: "act", id: row.id, title: "moveToProfile", url: "p1" }]]);
  });
  it("does as a Split View too", () => {
    const { s, space, row } = told((space, row) => { space.sharedFavorites = true; space.profile = undefined; row.split = {} as Row["split"]; });
    expect(find(find(splitMenu(row, false, space, s), "Move to")?.under, "Profile")!.under!.map((i) => i !== "line" && !!i.on)).toEqual([true, false]);
  });
  it("only when shared", () => {
    const { s, space, row } = told((space, row) => { space.sharedFavorites = undefined; row.split = undefined; });
    expect(find(tabMenu(row, false, space, s), "Move to")).toBeUndefined();
  });
});
