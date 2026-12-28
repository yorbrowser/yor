// An agent as Claude Code or Codex starts one: yor-mcp beside the browser under test, spoken to in MCP.
import { spawn } from "node:child_process";
import { existsSync, readdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { createInterface } from "node:readline";
import { out } from "./browser.mjs";

const folder = dirname(process.argv[2]);
// In Wine, the program for Windows, which finds Yor by a named pipe. Yor asks whose it is: what started it, which Wine has only of its own.
export const wine = process.argv[2].endsWith("yor-in-wine");
const inWindows = (path) => (wine ? `Z:${path.replaceAll("/", "\\")}` : path);
export const helper = wine ? "/tmp/Yor/yor/yor-mcp.exe" : readdirSync(folder, { withFileTypes: true }).filter((d) => d.isDirectory()).map((d) => join(folder, d.name, "yor-mcp")).find((f) => existsSync(f));
export const place = `${out}/data/mcp.sock`;

export class Agent {
  constructor(name = "Claude Code") {
    this.name = name;
    this.n = 0;
    this.waiting = new Map();
    this.process = spawn(wine ? "wine" : helper, [...(wine ? ["cmd.exe", "/c", helper.replaceAll("/", "\\")] : []), "--mcp", inWindows(place)], { stdio: ["pipe", "pipe", "inherit"], env: { ...process.env, CRA_DATA_DIR: inWindows(`${out}/data`) } });
    createInterface({ input: this.process.stdout }).on("line", (line) => { const m = JSON.parse(line); this.waiting.get(m.id)?.(m); this.waiting.delete(m.id); });
    this.gone = new Promise((done) => this.process.once("exit", done));
  }
  ask(method, params = {}) {
    const id = ++this.n;
    this.process.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", id, method, params })}\n`);
    return new Promise((done, fail) => { this.waiting.set(id, done); setTimeout(() => fail(new Error(`${method} ${params.name ?? ""}: no answer`)), 45000).unref(); });
  }
  async begin() {
    const { result } = await this.ask("initialize", { protocolVersion: "2025-06-18", capabilities: {}, clientInfo: { name: this.name, version: "1" } });
    this.process.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" })}\n`);
    return result;
  }
  /** The tool's text; with `fails`, of its refusal. */
  async call(name, args = {}, fails = false) {
    const { result, error } = await this.ask("tools/call", { name, arguments: args });
    const text = error?.message ?? result.content.map((c) => c.text ?? `[${c.mimeType}]`).join("\n");
    if (!!(error || result.isError) !== fails) throw new Error(`${name} ${JSON.stringify(args)}: ${text.slice(0, 400)}`);
    this.last = result;
    return text;
  }
}
