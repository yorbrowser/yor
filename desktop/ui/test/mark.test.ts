import { expect, test } from "vitest";
import icon from "../../brand/icon.svg?raw";
import mark from "../../brand/yor-mark.svg?raw";
import home from "../src/Home.svelte?raw";
import { edge, outline, pieces } from "../src/mark";

test("the mark's white outline is the brand's, and the new tab page draws it under the three shapes", () => {
  for (const d of [outline, ...pieces]) expect(mark).toContain(`d="${d}"`);
  expect(home.indexOf("d={outline}")).toBeGreaterThan(0);
  expect(home.indexOf("d={outline}")).toBeLessThan(home.indexOf("d={pieces[i]}"));
});

test("the app's icon has the white outline, and the violet line that shows it on white", () => {
  const at = (fill: string) => icon.indexOf(`<path d="${outline}" fill="${fill}"`);
  expect(at(edge.toUpperCase())).toBeGreaterThan(0);
  expect(at("#fff")).toBeGreaterThan(at(edge.toUpperCase()));
  expect(icon).not.toContain("<rect");
});
