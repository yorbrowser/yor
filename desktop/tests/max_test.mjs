// Yor Max in the real browser, with a model made up here (max_server.py): a page's own text and selection, its words found again, a link's
// preview under it, two panes, a folder with a page asleep, a Boost from a sentence, and a page with a password that is never sent.
import { spawn } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { go, list, out, pages, picture, quit, real, site, sleep, start, target, test, until } from "./browser.mjs";

const port = new URL(site).port, at = (name, path) => `http://${name}.example:${port}${path}`, log = `${out}/asked.txt`, secret = "sk-ant-api03-made-up-0123456789-wxyz";
const kettle = "The blue kettle costs 40 euros. It is delivered on Tuesday, and the shop takes it back for thirty days.";
Object.assign(pages, {
  "/kettle": `<title>Kettles</title><main><h1>Kettles</h1><p id=price style="font-size:15px">${kettle}</p><p><a id=link href="https://pots.example/blue">The blue pot</a></p></main>`,
  "/pot": "<title>Pots</title><main><h1>Pots</h1><p>The red pot costs 55 euros and comes on Friday, with a lid that fits it well.</p></main>",
  "/asleep": "<title>Asleep</title><main><h1>Lids</h1><p>Only the sleeping page says that lids cost nine euros, all through the winter.</p></main>",
  "/login": "<title>Login</title><main><p>A diary only its owner should read, which is long enough to be sent.</p><input type=password></main>",
});
writeFileSync(log, "");
const service = spawn("python3", [new URL("max_server.py", import.meta.url).pathname, log, "8098", new URL("../../Packages/CraCore/Sources/CraCore/DesktopMaxProviders.swift", import.meta.url).pathname], { stdio: "inherit" });
process.once("exit", () => service.kill());
Object.assign(process.env, { CRA_TEST_NO_KEYRING: "1", CRA_TEST_MAX_BASE: "http://127.0.0.1:8098" });
const sent = () => readFileSync(log, "utf8"), questions = () => sent().split('"stream": true').length - 1;
const hold = (what, ok) => { if (!ok) throw new Error(what); console.log(`ok: ${what}`); };

await test("max_test", async () => {
  const ui = await start("--host-resolver-rules=MAP *.example 127.0.0.1");
  const send = (command) => ui.eval(`craEngine.send(${JSON.stringify(JSON.stringify(command))})`);
  const press = (name) => until(`“${name}” is pressed`, () => ui.eval(`(() => { const b = [...document.querySelectorAll("button")].find((b) => b.textContent.trim() === ${JSON.stringify(name)} && !b.disabled); b?.click(); return !!b; })()`));
  const card = () => ui.eval(`document.querySelector(".card[role=dialog]")?.textContent ?? ""`);
  const open = async (address, title) => {
    await ui.key("t", 84, { ctrl: true });
    await go(ui, address);
    await until(`${title} is open`, async () => (await list()).some((t) => t.url === address && t.title === title));
    return target((url) => url === address);
  };

  let page = await open(at("kettles", "/kettle"), "Kettles");
  await send({ do: "perform", title: "maxAsk" });
  await sleep(300);
  hold("without a key there is no Max, and nobody was asked", !(await card()) && !sent());

  await send({ do: "openSettings", title: "max" });
  await until("its settings are there", () => ui.eval(`!!document.querySelector("input[type=password]")`));
  picture("settings");
  await ui.eval(`document.querySelector("input[type=password]").focus()`);
  await ui.send("Input.insertText", { text: secret });
  await press("Connect");
  await until("a key turns it on", () => ui.eval(`document.body.textContent.includes("Max is on.")`));
  hold("and isn't on the screen", !(await ui.eval(`document.documentElement.outerHTML.includes(${JSON.stringify(secret)})`)));
  picture("connected");
  await send({ do: "closeSettings" });

  // A page's own text, by the find bar.
  await send({ do: "perform", title: "find" });
  await until("the find bar asks too", () => ui.eval(`!!document.querySelector(".find .ask")`));
  await ui.eval(`document.querySelector(".find input").focus()`);
  await ui.send("Input.insertText", { text: "How much is the kettle?" });
  await press("Ask");
  await press("Continue");
  await until("the answer comes", async () => (await card()).includes("It costs 40 euros."));
  hold("the page's text went out, and its address didn't", sent().includes("delivered on Tuesday") && !sent().includes("/kettle"));
  hold("what the model writes is only text", (await card()).includes("<script>") && !(await ui.eval(`!!document.querySelector(".card script, .card a")`)));
  await until("a quote is known to be the page's", () => ui.eval(`[...document.querySelectorAll(".card blockquote button")].some((b) => b.textContent.includes("Find on"))`));
  picture("answer");
  await ui.eval(`document.querySelector(".card blockquote button").click()`);
  await sleep(700);
  picture("found");
  await send({ do: "max", title: "close" });

  // What is selected.
  await page.eval(`getSelection().selectAllChildren(document.getElementById("price"))`);
  await send({ do: "perform", title: "maxExplain" });
  await press("Continue");
  await until("a selection is explained", async () => (await card()).includes("A kettle boils water."));
  hold("it alone went out", sent().trim().split("\n").at(-1).includes("takes it back for thirty days") && !sent().trim().split("\n").at(-1).includes("The blue pot"));
  await send({ do: "max", title: "close" });

  // Shift over a link.
  const over = async () => {
    const inside = await page.eval(`(() => { const r = document.getElementById("link").getBoundingClientRect(); return [r.x + r.width / 2, r.y + r.height / 2, r.bottom]; })()`);
    const main = await ui.eval(`(() => { const r = document.querySelector("main").getBoundingClientRect(); return [screenX, screenY, r.x, r.y]; })()`);
    return { x: main[0] + main[2] + inside[0], y: main[1] + main[3] + inside[1], under: main[3] + inside[2] };
  };
  const link = await over();
  await real(`move ${Math.round(link.x)} ${Math.round(link.y + 120)}`);
  await real(`move ${Math.round(link.x)} ${Math.round(link.y)}`);
  await sleep(1500);
  hold("the pointer alone fetches nothing", !sent().includes('"/page/'));
  await real("down Shift_L");
  await press("Continue");
  await real("up Shift_L");
  await real(`move ${Math.round(link.x)} ${Math.round(link.y + 120)}`);
  await sleep(300);
  await real("down Shift_L");
  await real(`move ${Math.round(link.x)} ${Math.round(link.y)}`);
  await until("the link's page is told of", () => ui.eval(`document.querySelector(".preview")?.textContent.includes("Forty euros with free delivery")`));
  const top = await ui.eval(`document.querySelector(".preview").getBoundingClientRect().y`);
  hold(`right under the link (${Math.round(top - link.under)} px)`, top >= link.under - 1 && top < link.under + 30);
  picture("preview");
  await real(`move ${Math.round(link.x)} ${Math.round(link.y + 120)}`);
  await until("and goes with it", () => ui.eval(`!document.querySelector(".preview")`));
  await real("up Shift_L");

  // A Boost from a sentence.
  await send({ do: "perform", title: "newBoost" });
  await until("the Boost's editor has a field for it", () => ui.eval(`!!document.querySelector("input[placeholder^='Ask Max']")`));
  hold("its text is small", await page.eval(`getComputedStyle(document.getElementById("price")).fontSize === "15px"`));
  await send({ do: "boost", title: "ask", url: "bigger text" });
  await press("Continue");
  await until("the page has its rule", () => page.eval(`getComputedStyle(document.getElementById("price")).fontSize === "20px" && getComputedStyle(document.getElementById("price")).backgroundImage === "none"`));
  picture("boost");
  await send({ do: "boost", title: "close" });

  // Two panes.
  await send({ do: "perform", title: "addRightSplit" });
  await go(ui, at("pots", "/pot"));
  await until("a second pane", async () => (await list()).some((t) => t.url === at("pots", "/pot") && t.title === "Pots"));
  await sleep(500);
  await send({ do: "perform", title: "maxCompare" });
  await press("Continue");
  await until("a question about both", () => ui.eval(`!!document.querySelector(".card[role=dialog] form input")`));
  await send({ do: "max", title: "ask", text: "Which is cheaper?" });
  await until("they are compared", () => ui.eval(`document.querySelector(".card table")?.textContent.includes("Price")`));
  hold("by what each says", sent().includes("The red pot costs 55 euros"));
  picture("compared");
  await send({ do: "max", title: "close" });

  // A folder, one of its pages asleep: read where no one sees it, and made into an easel.
  const id = (title) => until(`${title} has its row`, () => ui.eval(`[...document.querySelectorAll("section:not([inert]) [data-row]")].find((r) => r.textContent.trim() === ${JSON.stringify(title)})?.dataset.row`));
  await open(at("lids", "/asleep"), "Asleep");
  const tab = await id("Asleep");
  await send({ do: "act", id: tab, title: "newFolderWith" });
  await until("a folder that asks for its name", () => ui.eval(`document.activeElement.matches("[data-row] input")`));
  await ui.key("Enter", 13);
  const folder = await id("New Folder");
  await open(at("pots", "/pot"), "Pots");
  await send({ do: "act", id: tab, title: "unload" });
  await until("its page is gone", async () => !(await list()).some((t) => t.url === at("lids", "/asleep")));
  await send({ do: "act", id: folder, title: "maxEasel" });
  await press("Continue");
  await until("the notes are an easel", async () => (await card()).includes("The easel with these notes"), 30000);
  hold("from the page that slept", sent().includes("Only the sleeping page says"));
  await sleep(1000);
  picture("easel");
  await send({ do: "max", title: "close" });

  // A page with a password.
  const before = questions();
  await open(at("diary", "/login"), "Login");
  await send({ do: "perform", title: "maxAsk" });
  await until("its card is there", () => ui.eval(`!!document.querySelector(".card[role=dialog] form input")`));
  await send({ do: "max", title: "ask", text: "What is this?" });
  await until("is refused in words", () => ui.eval(`!!document.querySelector(".card .problem")`));
  hold("and nothing of it left", questions() === before && !sent().includes("diary"));
  picture("refused");
  await send({ do: "max", title: "close" });

  await quit();
  const kept = readFileSync(`${out}/data/max.json`, "utf8");
  hold("the key is in no file of Yor's", !kept.includes(secret));
});
