// Double-click in an address field: AddressWordTests and the Mac's address-double-click scenario.
import { afterEach, describe, expect, it, vi } from "vitest";
import { addressWords, partOf, pressedAddress, wordAt } from "../src/addressWord";

const url = "https://beta.apple.com/beta.apple.com";
const field = (value = url) => {
  const input = document.body.appendChild(document.createElement("input"));
  input.value = value;
  input.focus();
  input.select();
  return input;
};
const chosen = (input: HTMLInputElement) => input.value.slice(input.selectionStart!, input.selectionEnd!);
const mouse = (on: Element, type: string, detail: number, more: MouseEventInit = {}) => on.dispatchEvent(new MouseEvent(type, { bubbles: true, detail, ...more }));
afterEach(() => { document.body.replaceChildren(); vi.restoreAllMocks(); });

describe("a part of a dotted word", () => {
  it.each([[9, [8, 12]], [15, [13, 18]], [22, [19, 22]]] as const)("of the host, at %i", (at, part) => { expect(partOf(url, [8, 22], at)).toEqual(part); });
  it("counts as the field does, in UTF-16", () => { expect(partOf("🔗 пример.рф", [3, 12], 10)).toEqual([10, 12]); });
  it("leaves any other word", () => {
    const text = "find beta.apple.com";
    expect(partOf(text, [0, 4], 2)).toEqual([0, 4]);
    expect(partOf(text, [9, 10], 9)).toEqual([9, 10]);
    expect(partOf(text, [5, 19], 1)).toEqual([5, 19]);
  });
  it("a dotted host is one word", () => { expect(wordAt(url, 9)).toEqual([8, 22]); });
});

describe("the field", () => {
  /** Chromium puts the caret at the press, then takes the word; `end`: to where. */
  function twice(input: HTMLInputElement, at: number, [start, end]: [number, number], more: MouseEventInit = {}) {
    input.setSelectionRange(at, at);
    mouse(input, "click", 1);
    input.setSelectionRange(start, end);
    mouse(input, "click", 2, more);
    mouse(input, "dblclick", 2, more);
  }
  it("takes the part under the pointer", () => {
    const input = field();
    addressWords(input);
    twice(input, 15, [8, 22]);
    expect(chosen(input)).toBe("apple");
    twice(input, 10, [8, 22]);
    expect(chosen(input)).toBe("beta");
  });
  it("with the space Windows adds, and not what a drag or Shift took", () => {
    const input = field("beta.apple.com now");
    addressWords(input);
    twice(input, 6, [0, 15]);
    expect(chosen(input)).toBe("apple");
    twice(input, 6, [0, 18]);
    expect(chosen(input)).toBe("beta.apple.com now");
    twice(input, 6, [0, 14], { shiftKey: true });
    expect(chosen(input)).toBe("beta.apple.com");
    twice(input, 16, [15, 18]);
    expect(chosen(input)).toBe("now");
  });
});

describe("the address shown", () => {
  /** Ten points a character, from 100. */
  function label(...texts: string[]) {
    const node = document.body.appendChild(document.createElement("button"));
    texts.forEach((text) => node.appendChild(document.createElement("b")).append(text));
    vi.spyOn(Range.prototype, "getBoundingClientRect").mockImplementation(function (this: Range) {
      let before = 0;
      for (const each of node.children) { if (each.contains(this.startContainer)) break; before += each.textContent!.length; }
      return new DOMRect(100 + 10 * (before + this.startOffset), 0, 10, 10);
    });
    return node;
  }
  it("gives the word pressed to the field that opens over it", () => {
    pressedAddress(label("beta.", "apple.com"), new MouseEvent("click", { detail: 1, clientX: 164 }));
    const input = field();
    mouse(input, "mousedown", 2);
    mouse(input, "dblclick", 2);
    expect(chosen(input)).toBe("apple");
    expect(input.selectionStart).toBe(13);
  });
  it("also when the second press is beside the field, which keeps the keys", () => {
    pressedAddress(label("beta.apple.com"), new MouseEvent("click", { detail: 1, clientX: 104 }));
    const input = field(), edge = document.body.appendChild(document.createElement("div"));
    expect(mouse(edge, "mousedown", 2, { cancelable: true })).toBe(false);
    mouse(edge, "dblclick", 2);
    expect(chosen(input)).toBe("beta");
    expect(mouse(edge, "mousedown", 2, { cancelable: true })).toBe(true);
  });
  it("once, and not beside its text, after another press, or in a field of something else", () => {
    const node = label("beta.apple.com"), press = (clientX: number) => pressedAddress(node, new MouseEvent("click", { detail: 1, clientX }));
    const input = field();
    press(400);
    mouse(input, "dblclick", 2);
    expect(chosen(input)).toBe(url);
    press(104);
    mouse(input, "mousedown", 1);
    mouse(input, "dblclick", 2);
    expect(chosen(input)).toBe(url);
    press(104);
    const other = field("reef.test");
    mouse(other, "dblclick", 2);
    expect(chosen(other)).toBe("reef.test");
    input.focus();
    mouse(input, "dblclick", 2);
    expect(chosen(input)).toBe(url);
  });
});
