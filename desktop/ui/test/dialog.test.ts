// The sheet that asks before tabs move to another profile (ProfileMoveDialog).
import { readFileSync } from "node:fs";
import { expect, it } from "vitest";
import type { DialogState } from "../src/host";
import { theWindow } from "./window";
import { core, css, mac } from "./mac";

const w = theWindow();
it("has the space's name in bold, and keeps from asking again", () => {
  w.retell((s) => ({ ...s, dialog: { title: "Move tab to Work?", message: "Work is using a different Profile.\n\nWork", lines: [], icon: "mark", requiresInput: false, held: false, spacing: [38.5, 16, 18, 38], width: 450, outset: 10.5,
    suppression: "Don’t ask again", strong: "Work", buttons: [{ n: 1, title: "Cancel", key: "ESC", style: "secondary", leading: false }, { n: 0, title: "Move it", key: "↩", style: "accent", leading: false }] } }));
  const card = document.querySelector("[role=alertdialog]")!;
  expect([card.querySelector("h2")!.textContent, card.querySelector("h2 strong")!.textContent, card.querySelectorAll("p strong").length]).toEqual(["Move tab to Work?", "Work", 1]);
  w.fire(card.querySelector("[type=checkbox]")!, "click");
  w.fire(card.querySelector(".accent")!, "click");
  expect(w.last("dialog")).toEqual({ do: "dialog", n: 0, on: true });
});

it("hides what is typed where it is a secret", () => {
  const ask = (secret?: boolean) => w.retell((s) => ({ ...s, dialog: { title: "Kagi Private Session Link", message: "", lines: [], icon: "none", input: "", secret, requiresInput: true, held: false, spacing: [38.5, 16, 18, 30], width: 450, outset: 10.5, buttons: [] } }));
  const field = () => document.querySelector<HTMLInputElement>("[role=alertdialog] input")!;
  ask(true);
  expect(field().type).toBe("password");
  ask();
  expect(field().type).toBe("text");
});

it("Kagi's key is beside the engine, and presses alone", () => {
  w.tell({ do: "openSettings", title: "profiles" });
  w.retell((s) => ({ ...s, settings: { ...s.settings!, sections: [{ rows: [{ id: "searchEngine", title: "Search engine", detail: "", value: "kagi.com", options: [{ value: "kagi.com", title: "Kagi" }], key: { value: "kagiLink", title: "Add a Kagi private session link…", on: false } }] }] } }));
  const key = document.querySelector<HTMLElement>("[data-row=searchEngine] .key")!;
  expect([key.title, key.closest("label")]).toEqual(["Add a Kagi private session link…", null]);
  key.click();
  expect(w.last("setSetting")).toEqual({ do: "setSetting", title: "kagiLink", url: "" });
});

it("greys the red button as the blue one on the dark sheet, and only fades it on the light one", () => {
  const dark = [...mac("Windows/DialogComponents").matchAll(/enabled \? "#3B3C8F" : "(#\w+)"/g)][0]![1]!.toLowerCase();
  expect(css("Dialog.svelte", ".off:is(.accent, .destructive)").replace(/var\(--sheet\w+, (#\w+)\)/g, "$1")).toContain(`background-color: light-dark(#3239fb, ${dark})`);
});

it("a sheet is in the space's colour with \"Dialogs in the space’s color\" [DialogTint], and in Arc's without", () => {
  const dialog = { title: "Quit Yor?", message: "", lines: [], icon: "mark", requiresInput: false, held: false, spacing: [38.5, 16, 18, 38], width: 450, outset: 10.5, buttons: [{ n: 0, title: "Quit", key: "↩", style: "accent", leading: false }] } as unknown as DialogState;
  const tell = w.retell((s) => ({ ...s, dialog, dialogTint: { card: "#0f201f", sheet161c2f: "#0f201f", sheet050627: "#030909" } }));
  const card = () => document.querySelector<HTMLElement>("[role=alertdialog]")!.parentElement!.style;
  expect([card().getPropertyValue("--card"), card().getPropertyValue("--sheet161c2f"), card().getPropertyValue("--destructiveFill")]).toEqual(["#0f201f", "#0f201f", "#f53516"]);
  tell({ ...w.now, dialogTint: undefined });
  expect([card().getPropertyValue("--card"), card().getPropertyValue("--sheet161c2f")]).toEqual(["light-dark(#fafbff, #161c2f)", ""]);
  tell({ ...w.now, dialog: undefined, profileDialog: { change: false, space: "studio", note: ["", "", ""] }, dialogTint: { sheet161c2f: "#0f201f", sheet050627: "#030909" } });
  expect(document.querySelector<HTMLElement>(".card.name")!.style.getPropertyValue("--sheet161c2f")).toBe("#0f201f");
  // Each colour a sheet writes by its hex is one CraCore tells.
  const told = new Set(core("DesktopDialog").match(/static let shaded = \[([^\]]*)\]/)![1]!.match(/[0-9a-f]{6}/g));
  for (const file of ["Dialog", "ProfileDialog", "Permission"]) for (const [, name, own] of readFileSync(`src/${file}.svelte`, "utf8").matchAll(/var\(--sheet(\w+), #(\w+)\)/g)) expect([told.has(name!), own], `${file} ${name}`).toEqual([true, name]);
  for (const hex of told) expect(readFileSync("src/ProfileDialog.svelte", "utf8").replace(/, #\w+\)/g, "")).not.toContain(`#${hex}`);
});
