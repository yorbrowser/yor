// Double-click in an address: the part of the host under the pointer, not the whole of it (AddressWord, AddressInputField.swift).

type Range2 = [start: number, end: number];

/** [AddressWord.range] `word` narrowed to what is between its dots around `at`. */
export function partOf(text: string, [start, end]: Range2, at: number): Range2 {
  if (end - start <= 1 || start < 0 || end > text.length || at < start || at > end) return [start, end];
  // A press on the right half of the last letter gives the place after it.
  const i = Math.min(at, end - 1), left = text.slice(start, i).lastIndexOf("."), right = text.slice(i, end).indexOf(".");
  const part: Range2 = [left < 0 ? start : start + left + 1, right < 0 ? end : i + right];
  return part[0] < part[1] ? part : [start, end];
}

const words = new Intl.Segmenter("en", { granularity: "word" });
/** The word around `at`: a dotted host is one, as AppKit has it. */
export function wordAt(text: string, at: number): Range2 {
  const s = words.segment(text).containing(Math.min(at, text.length - 1));
  return s ? [s.index, s.index + s.segment.length] : [at, at];
}

/** An address field: a double click takes one part of a dotted word. Chromium does so with a name, and takes 192.168.1.20 whole. */
export function addressWords(input: HTMLInputElement) {
  let at = 0;
  const pressed = (e: MouseEvent) => { if (e.detail === 1) at = input.selectionStart ?? 0; };
  const twice = (e: MouseEvent) => {
    if (e.shiftKey) return;
    const text = input.value, start = input.selectionStart ?? 0;
    // Windows takes the space after the word too.
    const end = start + text.slice(start, input.selectionEnd ?? 0).trimEnd().length, word = wordAt(text, start);
    // Dragged on, it holds several words.
    if (end - start <= 1 || word[0] !== start || word[1] !== end) return;
    const part = partOf(text, word, at);
    if (part[0] !== start || part[1] !== end) input.setSelectionRange(...part);
  };
  input.addEventListener("click", pressed);
  input.addEventListener("dblclick", twice);
  return () => { input.removeEventListener("click", pressed); input.removeEventListener("dblclick", twice); };
}

/** The character of `label` under `x`: none beside its text. */
function under(label: HTMLElement, x: number): number | undefined {
  const texts = document.createTreeWalker(label, NodeFilter.SHOW_TEXT), range = document.createRange();
  for (let before = 0, node = texts.nextNode() as Text | null; node; before += node.length, node = texts.nextNode() as Text | null) {
    for (let i = 0; i < node.length; i++) {
      range.setStart(node, i);
      range.setEnd(node, i + 1);
      const r = range.getBoundingClientRect();
      if (x >= r.left && x < r.right) return before + i;
    }
  }
}

/** [NSTextView.selectAddressWord] The address shown was pressed, which opens a field over it, with the whole address and its text
    elsewhere: a second press takes the word that was under the first. */
export function pressedAddress(label: HTMLElement | undefined, event: MouseEvent) {
  const shown = label?.textContent ?? "", i = label && event.detail === 1 ? under(label, event.clientX) : undefined;
  if (i === undefined) return;
  const twice = (e: MouseEvent) => {
    over();
    const input = document.activeElement;
    if (e.shiftKey || !(input instanceof HTMLInputElement)) return;
    const from = input.value.indexOf(shown);
    if (from >= 0) input.setSelectionRange(...partOf(input.value, wordAt(input.value, from + i), from + i));
  };
  // Another press, or none in time, is no double click's. The second one may be beside the field's text, and would take the keys from it.
  const next = (e: MouseEvent) => { if (e.detail !== 2) over(); else if (!e.shiftKey && document.activeElement instanceof HTMLInputElement) e.preventDefault(); };
  const over = () => { removeEventListener("dblclick", twice, true); removeEventListener("mousedown", next, true); };
  addEventListener("dblclick", twice, true);
  addEventListener("mousedown", next, true);
}
