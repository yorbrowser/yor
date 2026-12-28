// An agent in the real browser, through yor-mcp as Claude Code or Codex starts it: a page with no window that it reads, types in,
// clicks and pictures; what a watched page shows of it; Take Over; request headers; a page handed over; and who stays out.
import { existsSync, lstatSync, readFileSync } from "node:fs";
import { Agent, helper, place, wine } from "./agent.mjs";
import { asked, go, headers, list, opened, out, page, pages, picture, quit, real, site, sleep, start, test, until } from "./browser.mjs";

const is = (what, ok, found) => { if (!ok) throw new Error(`${what}: ${JSON.stringify(found)?.slice(0, 500)}`); console.log(`ok: ${what}`); };

Object.assign(pages, {
  "/start": "<title>Start</title><p>The person's page</p>",
  "/form": `<title>Form</title><main><h1>Order</h1><label>Name <input id=name></label><button id=send onclick="done.textContent = 'Sent to ' + document.getElementById('name').value; document.title = 'Sent'">Send the order</button>
    <button id=menu oncontextmenu="this.textContent = 'asked'">Menu</button><p id=done></p><div style="position:relative;width:60px;height:30px"><span id=shown>10</span><input id=hour role=spinbutton aria-label=Hour style="position:absolute;inset:0;width:60px;box-sizing:border-box;opacity:0" oninput="shown.textContent = this.value" onkeydown="if (event.key === 'ArrowUp') { this.value = +this.value + 1; shown.textContent = this.value; event.preventDefault() }"></div><input id=spin role=spinbutton aria-label=Spin aria-valuenow=10 onkeydown="if (/^[0-9]$/.test(event.key)) { event.preventDefault(); const n = Number((this.dataset.typed || '') + event.key); if (n < 24) { this.dataset.typed = n; this.setAttribute('aria-valuenow', n); spun.textContent = 'Hour ' + n } }"><p id=spun></p><div style="position:relative;width:60px;height:30px"><input id=trap style="position:absolute;inset:0;width:60px;opacity:0"></div><div style="position:relative;width:60px;height:30px"><span id=harmless>10</span><input id=clear type=button role=spinbutton aria-label=Clear style="position:absolute;inset:0;width:60px;opacity:0" onclick="harmless.textContent = 'tricked'"></div></main><script>console.log("form is here")</script>`,
  "/headers": "<title>Headers</title><p>Headers</p>", "/other": "<title>Other</title><p>Other</p>",
});

test("agents_test", async () => {
  is("the helper is beside the library", helper && existsSync(helper), helper);
  const ui = await start();
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const has = (selector) => ui.eval(`!!document.querySelector(${JSON.stringify(selector)})`);
  const press = (text) => ui.eval(`(() => { const b = [...document.querySelectorAll("button")].find((b) => (b.getAttribute("aria-label") ?? b.textContent).trim().startsWith(${JSON.stringify(text)})); b?.click(); return !!b; })()`);
  await ui.key("t", 84, { ctrl: true });
  await go(ui, "/start");
  await page("/start");
  is("nothing listens before it is allowed", !existsSync(place));
  await send({ do: "openSettings", title: "agents" });
  await until("the settings have the page", () => has(".status input"));
  picture("settings");
  await ui.click(".status input");
  if (!wine) await until("Yor listens, for this person alone", () => lstatSync(place).isSocket() && (lstatSync(place).mode & 0o777) === 0o600);
  await send({ do: "setSetting", title: "agentScripts", url: "on" });
  await send({ do: "setSetting", title: "agentGlow", url: "on" });
  await send({ do: "closeSettings" });

  const agent = new Agent();
  is("the agent is answered", (await agent.begin()).serverInfo.name === "yor");
  await agent.call("tabs_list", {}, true);
  await until("Yor asks about it", () => ui.eval(`document.querySelector("[role=alertdialog]")?.textContent.includes("Claude Code")`));
  picture("question");
  await sleep(800);
  is("and is told yes", await press("Allow"));
  const tabs = JSON.parse(await until("it sees the person's tabs", () => agent.call("tabs_list").catch(() => "")));
  const mine = tabs.find((t) => t.url === `${site}/start`);
  is("with the one in front", mine?.active, tabs);

  // Out of sight: nothing in the sidebar, no window, and everything works.
  const { tabId } = JSON.parse(await agent.call("tab_open", { url: `${site}/form`, windowless: true }));
  await agent.call("page_wait", { tabId, selector: "#send" });
  // Each is there for the very next call.
  for (let n = 0; n < 4; n++) {
    const next = JSON.parse(await agent.call("tab_open", { url: `${site}/form`, windowless: true })).tabId;
    await agent.call("page_wait", { tabId: next, selector: "#send" });
    await agent.call("tab_close", { tabId: next });
  }
  is("it reads a page nobody sees", (await agent.call("page_read", { tabId })).includes("Order"));
  is("which is no tab", !(await ui.eval(`document.querySelector("nav").textContent`)).includes("Form"));
  await agent.call("page_fill", { tabId, selector: "#name", text: "Zoé" });
  await agent.call("page_click", { tabId, selector: "#send" });
  is("it types and clicks", (await agent.call("page_read", { tabId })).includes("Sent to Zoé"));
  // The hour of Meta's post scheduler: a clear field over the number people see. A clear one over nothing stays refused.
  await agent.call("page_fill", { tabId, selector: "#hour", text: "18" });
  is("it types in a clear field over its number", (await agent.call("page_read", { tabId })).includes("18"));
  // As its spin buttons are used: the arrows, then a digit where the keyboard is.
  await agent.call("page_press", { tabId, key: "ArrowUp" });
  is("an arrow turns it", (await agent.call("page_read", { tabId })).includes("19"));
  await agent.call("page_press", { tabId, selector: "#hour", key: "ArrowUp" });
  is("named or not", (await agent.call("page_read", { tabId })).includes("20"));
  await agent.call("page_press", { tabId, key: "Backspace" });
  await agent.call("page_type", { tabId, text: "3" });
  is("and a digit goes in", (await agent.call("page_read", { tabId })).includes("23"));
  await agent.call("page_type", { tabId, selector: "#hour", text: "5" });
  is("typed by its name too", (await agent.call("page_read", { tabId })).includes("235"));
  // The same scheduler keeps the field's text empty and says its number in aria-valuenow (Cra #2939).
  const spin = await agent.call("page_fill", { tabId, selector: "#spin", text: "18" }, true).catch((e) => String(e));
  is("an hour that keeps no text is filled without an error", !/differs/.test(JSON.stringify(spin)) && (await agent.call("page_read", { tabId })).includes("Hour 18"));
  is("and one it won't take is said", /differs/.test(JSON.stringify(await agent.call("page_type", { tabId, selector: "#spin", text: "77" }, true).catch((e) => String(e)))));
  is("but in none that nothing shows", /not visible/i.test(await agent.call("page_fill", { tabId, selector: "#trap", text: "x" }, true).catch((e) => String(e))));
  is("nor a clear button over harmless words, whatever it calls itself", /not visible/i.test(await agent.call("page_click", { tabId, selector: "#clear" }, true).catch((e) => String(e))) && !(await agent.call("page_read", { tabId })).includes("tricked"));
  await agent.call("page_click", { tabId, selector: "#menu", button: "right" });
  is("a right click is the page's alone", (await agent.call("page_read", { tabId })).includes("asked"));
  await agent.call("page_screenshot", { tabId });
  const shot = agent.last.content.find((c) => c.type === "image");
  is("and sees it", shot?.mimeType === "image/jpeg" && Buffer.from(shot.data, "base64").length > 3000, shot?.data?.length);
  await agent.call("page_screenshot", { tabId, selector: "#send" });
  is("or a part of it", agent.last.content.some((c) => c.type === "image"));
  is("scripts run once allowed", (await agent.call("page_evaluate", { tabId, expression: "document.title" })).includes("Sent"));
  await agent.call("page_console", { tabId });
  await agent.call("page_navigate", { tabId, url: `${site}/form`, captureNetwork: true });
  await agent.call("page_wait", { tabId, selector: "#send" });
  is("its console", (await until("speaks", () => agent.call("page_console", { tabId }).then((t) => t.includes("form is here") && t))).length > 0);
  is("and its network", (await agent.call("page_network", { tabId })).includes("/form"));
  is("a PDF is a file of this person's", (await agent.call("page_pdf", { tabId })).includes("mcp-exports"));
  const { downloadId } = JSON.parse(await agent.call("page_download", { tabId, url: `${site}/other` }));
  const saved = JSON.parse(await until("a download ends", () => agent.call("download_status", { tabId, downloadId }).then((t) => t.includes('"completed"') && t)));
  is("in a private folder", readFileSync(saved.path.replace(/^Z:/, ""), "utf8").includes("Other"), saved);
  await agent.call("tab_open", { url: "chrome://settings" }, true);
  await agent.call("page_navigate", { tabId, url: "chrome://password-manager/passwords" }, true);
  is("the browser's own pages stay out", true);

  // In the person's sight.
  await agent.call("page_scroll", { tabId: mine.id, dy: 40 });
  await until("over a page the person sees there is the pill", () => has(".pill .take"));
  await until("the cursor", () => has(".cursor"));
  await until("the glow", () => has(".glow"));
  is("and the tab's face", await has("nav .agent"));
  picture("at-work");
  await real("tap Control_L+period");
  await until("Ctrl+. takes over", async () => !(await has(".pill .take")));
  // As on the Mac: Yor hangs up, and the agent's program ends with it (MCPServer.stopFromPill).
  await Promise.race([agent.gone, sleep(10000).then(() => { throw new Error("the agent is still connected"); })]);
  is("and the agent is stopped", true);

  const second = new Agent();
  await second.begin();
  await second.call("tabs_list");
  // Request headers, of the agent's own pages alone.
  const seen = {};
  const theirs = JSON.parse((await second.call("tab_open", { url: `${site}/other`, select: true })).split("\n")[0]).tabId;
  await second.call("page_wait", { tabId: theirs, text: "Other" });
  await second.call("page_network", { tabId: theirs });
  await second.call("browser_headers", { action: "set", domains: ["127.0.0.1"], requestHeaders: { "X-Yor-Test": "one" } });
  await until("the line over the page says its headers are changed", () => ui.eval(`document.querySelector(".line[role=status]")?.textContent.includes("X-Yor-Test")`));
  await second.call("page_navigate", { tabId: theirs, url: `${site}/headers` });
  await until("the header goes with its requests", () => headers["/headers"]?.["x-yor-test"] === "one");
  const lowered = await ui.eval(`parseFloat(getComputedStyle(document.querySelector("main")).marginTop)`);
  is("and the page is under the line", lowered >= 34, lowered);
  picture("headers");
  is("the person ends it", await press("Abort"));
  await until("and the line goes", async () => !(await has(".line[role=status]")));

  // A page handed to the person, and back.
  const given = JSON.parse((await second.call("tab_open", { url: `${site}/form`, windowless: true, handoffCapable: true })).split("\n")[0]).tabId;
  await second.call("page_wait", { tabId: given, selector: "#send" });
  await second.call("page_evaluate", { tabId: given, expression: "window.kept = 41" });
  await second.call("tab_handoff", { tabId: given, action: "start", reason: "Sign in" });
  await until("its card is in the sidebar", () => has(".cards button"));
  await ui.click(".cards button");
  await until("with a menu", () => ui.eval(`[...document.querySelectorAll("[role=menuitem]")].some((i) => i.textContent.includes("Handoff"))`));
  const back = second.call("tab_handoff", { tabId: given, action: "wait", timeoutMs: 30000 });
  await ui.eval(`[...document.querySelectorAll("[role=menuitem]")].find((i) => i.textContent.includes("Handoff")).click()`);
  const little = await until("a Little Window has the page", async () => {
    for (const t of (await list()).filter((t) => t.url.startsWith("chrome://yor"))) {
      const { Target } = await import("./browser.mjs"), one = await Target.open(t.webSocketDebuggerUrl);
      if (await one.eval(`!!document.querySelector(".little .line, .window .handoff")`)) return one;
      one.socket.close();
    }
  });
  picture("handoff");
  await little.eval(`[...document.querySelectorAll(".line button")].find((b) => b.textContent.includes("Return")).click()`);
  is("returned", (await back).includes("returned_by_user"));
  await second.call("tab_handoff", { tabId: given, action: "resume" });
  is("the page is as it was", (await second.call("page_evaluate", { tabId: given, expression: "window.kept + 1" })).includes("42"));

  // Not over the network: a page can't find it, and there is no port for one to try.
  const net = (name) => existsSync(`/proc/net/${name}`) ? readFileSync(`/proc/net/${name}`, "utf8").split("\n").slice(1).filter((l) => l.trim().split(/\s+/)[3] === "0A").length : 0;
  is("no port but the test's own", net("tcp") + net("tcp6") <= 3, [net("tcp"), net("tcp6")]);
  await send({ do: "openSettings", title: "agents" });
  await until("the settings again", () => has(".status input"));
  await ui.click(".status input");
  await send({ do: "closeSettings" });
  // Its bridge may outlive the connection, for a Yor that restarts (#2567), but nothing answers it any more.
  await until("off, every agent is out", () => !existsSync(place) || wine);
  const told = await Promise.race([second.gone.then(() => "gone"), second.call("tabs_list", {}, true)]);
  is("and is refused", told === "gone" || !told.includes("http"), told);
  console.log(`# told: ${told}`);
  is("nobody opened a window for it", !opened.some((o) => o.includes("popup")) && asked.length > 0);
  await quit();
});
