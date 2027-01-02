import { describe, expect, it } from "vitest";
import type { MaxCard, MaxSettings, MaxTurn, SettingsState, ShellState } from "../src/host";
import { theWindow } from "./window";

const turn: MaxTurn = { n: 1, question: "How much is it?", text: "It is 40 euros.", bold: [6, 8], quotes: [], sources: [], steps: [], busy: false };
const open = (s: ShellState) => s.spaces.find((x) => x.id === s.focusedSpace)!;

describe("Yor Max", () => {
  const w = theWindow();
  const one = <T extends HTMLElement>(selector: string) => document.querySelector<T>(selector)!;
  const press = (selector: string) => { w.fire(one(selector), "click"); return w.last("max"); };
  const type = (selector: string, text: string) => { const field = one<HTMLInputElement>(selector); field.value = text; field.dispatchEvent(new Event("input", { bubbles: true })); };
  const shown = (more: Partial<MaxCard>) => w.retell((s) => ({ ...s, max: { n: 1, page: open(s).selectedTab!, title: "Ask on Page", turns: [turn], placeholder: "Ask about this page…", busy: false, by: "Claude", tone: ["rgb(10 20 30)", "rgb(200 210 220)"], ...more } }));

  it("answers over its page, with its key words in bold, and goes on", () => {
    shown({ strong: false });
    expect(one(".card h2").textContent).toBe(turn.question);
    expect(one(".card .text").textContent).toBe(turn.text);
    expect(one(".card .text b").textContent).toBe("40 euros");
    type(".card form input", "And shipping?");
    w.fire(one(".card label input"), "click");
    w.fire(one(".card form"), "submit");
    expect(w.last("max")).toEqual({ do: "max", title: "ask", text: "And shipping?", on: true });
    expect(one<HTMLInputElement>(".card form input").value).toBe("");
    expect(press(".card .close")).toEqual({ do: "max", title: "close" });
    // The engine is told what of the page it covers.
    expect(w.last("notice")).toBeDefined();
  });

  it("draws what a model wrote as text, never as markup or a link", () => {
    const bad = `<img src=x onerror="alert(1)"><a href="https://evil.example">here</a> [x](https://evil.example)`;
    shown({ turns: [{ ...turn, question: bad, text: bad, bold: undefined, quotes: [{ text: bad, state: "verified", site: bad }], table: { left: bad, right: bad, rows: [[bad, bad, bad]] }, steps: [{ title: bad, why: bad }], sources: [{ title: bad, site: bad }], problem: bad }] });
    expect(document.querySelectorAll(".card img, .card a")).toHaveLength(0);
    expect(one(".card .text").textContent).toBe(bad);
  });

  it("finds a quote on the page, and says when it isn't there", () => {
    shown({ turns: [{ ...turn, quotes: [{ text: "40 €", state: "verified" }, { text: "50 €", state: "missing" }] }] });
    const quotes = document.querySelectorAll(".card blockquote");
    expect(quotes[1]!.textContent).toContain("Quote not found");
    expect(quotes[1]!.querySelector("button")).toBeNull();
    expect(press(".card blockquote button")).toEqual({ do: "max", title: "quote", n: 1, x: 0 });
  });

  it("opens the source pressed by its place, and a tab to take up", () => {
    shown({ page: undefined, placeholder: undefined, turns: [{ ...turn, sources: [{ title: "A", site: "a.example" }, { title: "B", site: "b.example" }], steps: [{ title: "Trains", why: "Unpaid" }] }] });
    w.fire(document.querySelectorAll(".card .sources button")[1]!, "click");
    expect(w.last("max")).toEqual({ do: "max", title: "source", n: 1, x: 1 });
    expect(press(".card .steps button")).toEqual({ do: "max", title: "step", n: 1, x: 0 });
  });

  it("offers a summary before the first question, and opens the links it lists together", () => {
    shown({ turns: [], suggestion: "Summarize this page" });
    expect(press(".card .suggestion")).toEqual({ do: "max", title: "ask", text: "Summarize this page", on: false });
    shown({ n: 2, page: undefined, placeholder: undefined, turns: [{ ...turn, sources: [{ title: "A", site: "a.example" }], opens: "Open all" }] });
    expect(press(".card .opens")).toEqual({ do: "max", title: "openAll", n: 1 });
  });

  it("previews a link under it, and takes no click from the page", () => {
    const bad = "<img src=x>";
    w.retell((s) => ({ ...s, page: { preview: { page: open(s).selectedTab!, address: "https://a.example/", at: [0.1, 0.1, 0.2, 0.02], title: bad, host: "a.example", summary: bad, details: [{ icon: "🫖", label: "Price", info: bad }], busy: false } } }));
    expect(one(".preview").textContent).toContain(bad);
    expect(document.querySelectorAll(".preview img")).toHaveLength(0);
    expect(one(".preview u")).toBeNull();
  });

  it("reads a sentence in the Library, and says what it looks for", () => {
    const library = { page: "archive", pages: [], fromHidden: false, prompt: "Search", query: "the report of march", hasFilter: true, filterActive: false, days: [], more: false, canClear: false, ask: true } as unknown as ShellState["library"];
    const tell = w.retell((s) => ({ ...s, library }));
    w.fire(one(".asked button"), "click");
    expect(w.last("library")).toEqual({ do: "library", title: "ask" });
    tell({ ...w.now, library: { ...library!, asked: "report · 2027-03-01" } });
    expect(one(".asked").textContent).toContain("report · 2027-03-01");
    w.fire(one(".asked button"), "click");
    expect(w.last("library")).toEqual({ do: "library", title: "search", url: "" });
  });

  it("waits, stops, and says what is wrong and where to put it right", () => {
    const tell = shown({ busy: true, turns: [{ ...turn, text: "", busy: true }] });
    expect(one(".card .waits")).not.toBeNull();
    expect(press(".card form .ask")).toEqual({ do: "max", title: "stop" });
    tell({ ...w.now, max: { ...w.now.max!, busy: false, turns: [{ ...turn, text: "", problem: "Refused", settings: true }] } });
    expect(one(".card .problem").textContent).toBe("Refused");
    expect(press(".card footer button")).toEqual({ do: "max", title: "settings" });
  });

  it("is asked from the find bar, only where it can be", () => {
    const find = (ask: boolean) => (s: ShellState) => ({ ...s, page: { ...s.page, find: { page: open(s).selectedTab!, query: "price", none: true, focus: 1, ...(ask ? { ask } : {}) } } });
    w.retell(find(false));
    expect(one(".find .ask")).toBeNull();
    w.retell(find(true));
    expect(one<HTMLInputElement>(".find input").placeholder).toBe("Find or ask…");
    w.fire(one(".find .ask"), "click");
    expect(w.last("page")).toEqual({ do: "page", title: "findAsk", text: "price" });
  });

  const settings: MaxSettings = {
    title: "Max is off", line: "Add a key", on: false, connected: false, paused: false, name: "", connecting: false, failed: false, spent: "Nothing asked this month.", uses: [], excluded: ["bank.example"],
    providers: [{ id: "anthropic", name: "Claude", note: "Kept 30 days.", key: true, page: true }, { id: "local", name: "Local model", note: "Stays here.", key: false, page: false }], local: [{ value: "http://localhost:11434/v1", title: "Ollama" }],
  };
  const inSettings = (more: Partial<MaxSettings>) => w.retell((s) => ({ ...s, settings: { page: "max", tab: "ai", tabs: [{ id: "ai", title: "AI", first: "max", pages: [{ id: "max", title: "Max" }] }], sections: [], max: { ...settings, ...more } } as SettingsState }));

  it("takes a key, which then stays nowhere in the interface", () => {
    const tell = inSettings({});
    expect(one("[role=switch][aria-label='Use Max']")).toBeNull();
    const field = one<HTMLInputElement>("form input[type=password]");
    type("form input[type=password]", "sk-ant-secret");
    w.fire(one("form"), "submit");
    expect(w.last("max")).toEqual({ do: "max", title: "set connect", name: "anthropic", text: "sk-ant-secret" });
    expect(field.value).toBe("");
    tell({ ...w.now });
    expect(document.body.innerHTML).not.toContain("sk-ant-secret");
    expect(press(".about .link")).toEqual({ do: "max", title: "set keyPage", name: "anthropic" });
  });

  it("takes a local model by its address, without a key", () => {
    inSettings({});
    w.fire(document.querySelectorAll(".tiles button")[1]!, "click");
    w.fire(one("form"), "submit");
    expect(w.last("max")).toEqual({ do: "max", title: "set connect", name: "local", text: "", url: "http://localhost:11434/v1" });
  });

  it("is turned off, forgets its key, and a site is taken back", () => {
    inSettings({ on: true, connected: true, provider: "anthropic", name: "Claude", key: "…wxyz", uses: [{ title: "Ask on Page", model: "m", detail: "1 request" }] });
    expect(one(".status .key").textContent).toContain("…wxyz");
    w.fire(one("[role=switch][aria-label='Use Max']"), "click");
    expect(w.last("max")).toEqual({ do: "max", title: "set on", on: false });
    expect(press(".status .plain")).toEqual({ do: "max", title: "set disconnect" });
    w.fire([...document.querySelectorAll("button")].find((b) => b.ariaLabel === "Remove bank.example")!, "click");
    expect(w.last("max")).toEqual({ do: "max", title: "set include", text: "bank.example" });
  });

  it("says once what the service keeps, and both while another is being picked", () => {
    inSettings({ on: true, connected: true, provider: "anthropic", name: "Claude", note: "Kept 30 days." });
    const said = () => document.body.textContent!.split("Kept 30 days.").length - 1;
    expect(said()).toBe(1);
    w.fire(document.querySelectorAll(".tiles button")[1]!, "click");
    expect(said()).toBe(1);
    expect(document.body.textContent).toContain("Stays here.");
  });
});
