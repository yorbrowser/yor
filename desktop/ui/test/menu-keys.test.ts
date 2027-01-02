import { describe, expect, it } from "vitest";
import type { MenuItem } from "../src/menus";
import { addressMenu, folderMenu, spaceMenu, splitMenu, tabMenu } from "../src/menus";
import type { Row } from "../src/host";
import { theWindow } from "./window";

/** The shortcut of each row that has one, by its title. */
const keysOf = (items: MenuItem[]) => Object.fromEntries(items.flatMap((i) => (i !== "line" && i.keys ? [[i.title, i.keys]] : [])));

describe("a menu's rows have their commands' shortcuts at the right [MenuItems.add(_:action:)]", () => {
  const w = theWindow();
  const keys = Object.fromEntries(["copyURL", "renameTab", "cast", "addSplitView", "duplicateTab", "unloadTab", "muteTab", "closeTab", "flipSplitOrientation", "newFolder", "manageSpaces", "capturePage", "captureFullPage", "toggleToolbar"].map((id) => [id, `<${id}>`]));
  const shell = () => ({ ...w.now, tipKeys: keys }), space = () => w.now.spaces[0]!;
  const row = (): Row => ({ ...space().today[0]!, id: "x", url: "https://x.test/", children: [] });
  it("a tab's", () => {
    expect(keysOf(tabMenu(row(), false, space(), shell()))).toMatchObject({ "Copy Link": "<copyURL>", "Rename…": "<renameTab>", Duplicate: "<duplicateTab>", "Archive Tab": "<closeTab>", Mute: "<muteTab>", "Unload Tab": "<unloadTab>", "Cast…": "<cast>" });
    expect(keysOf(tabMenu(row(), true, space(), shell()))["Remove Pin"]).toBeUndefined();
  });
  it("a split's, whose rows aren't the open tab's", () => {
    const split = { ...row(), split: { vertical: true, full: false, named: false } } as unknown as Row;
    expect(keysOf(splitMenu(split, false, space(), shell()))).toEqual({ "Add Tab…": "<addSplitView>", "Convert to Horizontal Split View": "<flipSplitOrientation>" });
  });
  it("a space's and a folder's", () => {
    expect(keysOf(spaceMenu(space(), shell(), "list"))).toEqual({ "New Folder": "<newFolder>", "Manage Spaces…": "<manageSpaces>" });
    expect(keysOf(folderMenu({ ...row(), folder: true } as Row, true, space(), shell()))).toEqual({});
  });
  it("a folder that can be a space says so, named as it is (#3239)", () => {
    const at = (more: Partial<Row>) => folderMenu({ ...row(), folder: true, ...more } as Row, true, space(), shell()).flatMap((i) => (i !== "line" && "run" in i && i.run ? [[i.title, i.run]] : []));
    expect(at({ intoSpace: "Trips" })).toContainEqual(["Turn “Trips” into Space", { do: "act", id: "x", title: "intoSpace" }]);
    expect(JSON.stringify(at({}))).not.toContain("intoSpace");
  });
  it("a folder makes an easel with Max, where there is one", () => {
    const titles = (maxOffers?: string[]) => folderMenu({ ...row(), folder: true, children: [row()] } as Row, true, space(), { ...shell(), maxOffers }).map((i) => (i === "line" ? "" : i.title));
    expect(titles(["easel"])).toContain("Make an Easel with Max…");
    expect(titles()).not.toContain("Make an Easel with Max…");
  });
  it("the sidebar's address'", () => {
    expect(keysOf(addressMenu(row(), keys))).toEqual({ "Copy URL": "<copyURL>", "Capture…": "<capturePage>", "Capture Full Page": "<captureFullPage>", "Show as Toolbar": "<toggleToolbar>" });
  });
});
