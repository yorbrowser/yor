// Yor Max (shell_test max <log>), against max_server.py, which writes down all it is asked. The pages are as little as what their
// scripts answer. A part of shell_test.cc.

std::string max_log;
std::string Logged() { std::ifstream in(max_log); return {std::istreambuf_iterator<char>(in), {}}; }
size_t Times(const std::string& text, const std::string& of) {
  size_t n = 0;
  for (size_t at = 0; (at = text.find(of, at)) != std::string::npos; at += of.size()) ++n;
  return n;
}
// How many questions reached a model.
size_t Questions() { return Times(Logged(), "\"stream\": true"); }

bool Max(const std::string& title, const std::string& more = "") { return Send("{\"do\":\"max\"" + Quoted("title", title) + more + "}"); }
bool MaxRow(const std::string& row, const std::string& value) { return Send("{\"do\":\"setSetting\"" + Quoted("title", "max." + row) + Quoted("url", value) + "}"); }
bool Runs(const std::string& id) { return Send("{\"do\":\"perform\"" + Quoted("title", id) + "}"); }

std::string Escaped(const std::string& text) {
  std::string out;
  for (char c : text) { if (c == '"' || c == '\\') out += '\\'; out += c; }
  return out;
}
const std::string kettle = "The blue kettle costs 40 euros. It is delivered on Tuesday, and the shop takes it back for thirty days.";
std::string PageSays(const std::string& url, const std::string& text = kettle) {
  return R"({"result":{"value":{"url":")" + url + R"(","title":"Kettles","text":")" + text + R"(","contentType":"text/html","truncated":false}}})";
}
// The engine's answer to the last question to a page that looked for fields first: every reading of a page does.
size_t read_from = 0;
bool PageAnswers(const std::string& said) {
  size_t at = std::string::npos;
  Until([&] { at = orders.find("one-time-code", read_from); return at != std::string::npos; }, "the page is read, after a look for its fields");
  const size_t end = orders.find("{\"run\":", at), title = orders.find("\"title\":\"", at);
  Expect(title != std::string::npos && (end == std::string::npos || title < end), "with a number to answer");
  read_from = at + 1;
  return Send("{\"do\":\"evaluated\",\"title\":\"" + orders.substr(title + 9, orders.find('"', title + 9) - title - 9) + "\",\"text\":\"" + Escaped(said) + "\"}");
}
void Clear() { orders.clear(); read_from = 0; }
// Ctrl+F: the bar opens once the page has said what is selected.
void FindBar(const std::string& page, bool asks) {
  orders.clear();
  Expect(Runs("find") && AnswerTo("evaluate", page, "") && Has("\"find\":{") && Has("\"ask\":true") == asks, asks ? "the find bar has Ask" : "the find bar has no Ask");
  read_from = 0;
}
void Done(const char* what) { Until([] { return Has("\"max\":{") && !Has("\"busy\":true"); }, what); }
std::string MaxPage(const std::string& url, const std::string& title) {
  Expect(Send("{\"do\":\"openTab\"" + Quoted("url", url) + Quoted("title", title) + "}"), "opens a tab");
  const std::string id = IdOf(title);
  Expect(Do("pageCommitted", id, Quoted("url", url)), "its page is there");
  Settle();
  return id;
}
void Connects(const std::string& who, const std::string& more, const char* what) {
  Expect(Max("set connect", Quoted("name", who) + more), what);
  Until([] { return Has("\"notice\":\"Max is on."); }, what);
}
// Nothing of a key anywhere but at the service it is for.
void NoKey(const std::string& key) {
  for (const auto& [id, told] : states) Expect(told.find(key) == std::string::npos, "the key isn't in what the interface is told");
  Expect(orders.find(key) == std::string::npos, "nor the engine");
  for (const auto& each : std::filesystem::recursive_directory_iterator(getenv("CRA_DATA_DIR"))) {
    if (!each.is_regular_file()) continue;
    std::ifstream in(each.path(), std::ios::binary);
    const std::string all{std::istreambuf_iterator<char>(in), {}};
    Expect(all.find(key) == std::string::npos, ("nor in a file: " + each.path().string()).c_str());
  }
}

void YorMax(const std::string& log) {
  max_log = log;
  const std::string key = "sk-ant-api03-made-up-0123456789-wxyz", wrong = "sk-ant-api03-wrong-0123456789-abcd", shop = "https://kettles.test/blue";
  const std::string tab = MaxPage(shop, "Kettles");

  // Before a key.
  Runs("maxAsk"); Runs("maxResume"); Runs("maxExplain");
  Expect(!Has("\"max\":{") && !Has("\"dialog\":{") && !Has("\"maxOffers\""), "without a key there is no Max");
  FindBar(tab, false);
  Expect(Do("page", "", Quoted("title", "findClose")) && !Has("\"find\":{"), "which closes");
  Expect(Runs("maxSettings") && Has("\"page\":\"max\"") && Has("Nothing is sent before that."), "its settings say so");
  Expect(!MaxRow("ask", "off") && !Max("set on", ",\"on\":true"), "and switch nothing on");
  Settle();
  Expect(Logged().empty(), "nothing was sent to anyone");

  // A key.
  Expect(Max("set connect", Quoted("name", "anthropic") + Quoted("text", "hello")) && Has("like a key"), "what isn't a key is refused here");
  Expect(Max("set connect", Quoted("name", "openai") + Quoted("text", key)) && Has("isn’t from"), "and another service's");
  Expect(Logged().empty(), "without being sent");
  Max("set connect", Quoted("name", "anthropic") + Quoted("text", wrong));
  Until([] { return Has("\"failed\":true") && Has("\"connecting\":false"); }, "one the service refuses");
  Expect(Has("\"connected\":false"), "isn't kept");
  NoKey(wrong);
  Connects("anthropic", Quoted("text", key), "a good one is");
  Expect(Has("\"connected\":true") && Has("…wxyz") && Has("\"id\":\"max.fast\""), "its last letters are shown, and the models there are");
  Expect(Questions() == 0, "a key is tried without a question, which would cost");
  Expect(Logged().find("\"anthropic-version\": \"2026-10-21\"") != std::string::npos && Logged().find("ookie") == std::string::npos, "as the service asks, with no cookie");
  Expect(!MaxRow("limit", "much") && MaxRow("titles", "on") && MaxRow("titles", "off"), "rows take what they can");
  Expect(Send("{\"do\":\"closeSettings\"}"), "closes them");

  // The first question.
  Clear();
  Expect(Runs("maxAsk") && Has("\"title\":\"Ask about the page with Max?\"") && Has("Not on kettles.test"), "the first time it asks, and says what goes where");
  Answer(1);
  Expect(!Has("\"max\":{") && Questions() == 0, "no is no");
  Runs("maxAsk");
  Answer(0);
  Expect(Has("\"max\":{") && Has("Ask about this page"), "yes opens the card");
  Expect(Max("ask", Quoted("text", "How much is the kettle?")) && Has("\"busy\":true"), "asked");
  Expect(!Max("ask", Quoted("text", "Twice")), "one at a time");
  Expect(PageAnswers(PageSays(shop)), "the page says its text");
  Done("the answer comes");
  Expect(Has("It costs 40 euros.") && Has("\"state\":\"verified\",\"text\":\"The blue kettle costs 40 euros.\"") && Has("\"state\":\"missing\""), "with a quote that is there, and one that isn't said to be");
  Expect(Questions() == 1 && Logged().find("The blue kettle costs") != std::string::npos, "sent once");
  Expect(Logged().find(shop) == std::string::npos && Logged().find("\"tools\"") == std::string::npos, "without the page's address, and with no tool a page could have used");
  Expect(orders.find("evil.example") == std::string::npos && Times(state, "evil.example") == 1, "what a model writes is text, and opens nothing");

  // Its quote.
  Clear();
  Expect(Max("quote", ",\"n\":1,\"x\":0") && !Max("quote", ",\"n\":1,\"x\":7"), "Find on Page looks for it in the page");

  // What goes wrong, each in words.
  const auto asks = [&](const std::string& word, const std::string& says, const char* what) {
    Clear();
    Expect(Max("ask", Quoted("text", "zz-" + word + " how much?")) && PageAnswers(PageSays(shop)), what);
    Done(what);
    if (!Has(says)) std::fprintf(stderr, "%s: no \"%s\"\n", word.c_str(), says.c_str());
    Expect(Has(says), what);
  };
  asks("cut", "The answer was cut off.", "a line that went keeps what came");
  asks("refuse", "The model declined to answer.", "a refusal");
  asks("long", "stops here.", "one at its limit");
  asks("broken", "\"problem\":", "an answer that is none");
  asks("limit", "\"problem\":", "too many questions");
  asks("credit", "\"problem\":", "no credit");
  asks("busy ", "\"problem\":", "a service that is full");
  const size_t before = Questions();
  asks("busy-once", "It costs 40 euros.", "one that was, a moment");
  Expect(Questions() == before + 2, "asked twice then, and no more");
  asks("redirect", "\"problem\":", "the key follows no redirection");
  asks("silent", "\"problem\":", "a service that says nothing");
  asks("echo", "\"problem\":", "a service that says the key back");
  NoKey(key);

  // Stopped.
  Clear();
  Expect(Max("ask", Quoted("text", "zz-slow how much?")) && PageAnswers(PageSays(shop)), "a slow one");
  Until([] { const size_t at = state.find("zz-slow"); return at != std::string::npos && state.find("\"text\":\"It", at) != std::string::npos; }, "shows as it is written");
  Expect(Has("\"busy\":true"), "before its end");
  Expect(Max("stop") && !Has("\"busy\":true") && Max("close") && !Has("\"max\":{"), "is stopped");
  Until([] { return Logged().find("\"path\": \"stopped\"") != std::string::npos; }, "and the service is told, by the line going");

  // What is never sent.
  const size_t sent = Questions();
  Clear();
  Expect(Runs("maxAsk") && !Has("\"dialog\":{") && Max("ask", Quoted("text", "What is here?")) && PageAnswers("sensitive"), "a page with a password field");
  Done("is refused");
  Expect(Has("\"problem\":"), "in words");
  Clear();
  Expect(Max("ask", Quoted("text", "And now?")) && PageAnswers(PageSays("https://www.impots.gouv.fr/mine")), "a document that is somewhere else than its tab says");
  Done("is asked about by its own address");
  Expect(Questions() == sent, "nothing of them was sent");
  Expect(Do("pageChanged", tab, Quoted("url", "https://kettles.test/red")), "the tab goes on");
  Expect(!Has("\"max\":{"), "and the card goes with the page it was about");
  Expect(Runs("maxSettings") && Max("set exclude", Quoted("text", "https://kettles.test/x")) && Has("\"kettles.test\"") && Send("{\"do\":\"closeSettings\"}"), "a site taken out");
  Runs("maxAsk");
  Expect(!Has("\"max\":{") && Has("\"toast\":"), "is not asked about");
  FindBar(tab, false);
  Expect(Do("page", "", Quoted("title", "findClose")), "nor offered");
  Expect(Max("set include", Quoted("text", "kettles.test")), "put back");
  const std::string own = window;
  Expect(NewWindow(true), "an incognito window");
  MaxPage("https://private.test/", "Private");
  Runs("maxAsk"); Runs("maxResume");
  Expect(!Has("\"max\":{") && !Has("\"dialog\":{") && !Has("\"maxOffers\""), "has no Max");
  Turn(own);

  // The find bar's Ask.
  Clear();
  FindBar(tab, true);
  Expect(Do("page", "", Quoted("title", "findAsk") + Quoted("text", "How much?")) && Has("\"question\":\"How much?\"") && !Has("\"find\":{"), "its words are the question");
  PageAnswers(PageSays("https://kettles.test/red"));
  Done("and the answer comes");

  // The command bar.
  Runs("newTab");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"what boils water\"}"), "typed in the bar");
  Until([] { return Has("\"Ask Max\""); }, "Ask Max is a row");
  Expect(Send("{\"do\":\"barClose\"}"), "shut");

  // A passage, and its card's other ways.
  Clear();
  Expect(Runs("maxExplain") && Has("\"title\":\"Explain"), "explaining asks the first time too");
  Answer(0);
  Expect(PageAnswers("plainthe blue kettle"), "what is selected");
  Done("is explained");
  Expect(Has("A kettle boils water.") && Has("\"question\":\"the blue kettle\""), "in words");
  Clear();
  Expect(Max("copy", ",\"n\":1") && orders.find("A kettle boils water.") != std::string::npos, "and copied");
  Runs("maxExplain");
  Expect(PageAnswers("sensitive"), "a page with a secret");
  Done("gives no passage");
  Expect(Has("\"problem\":"), "in words");

  Expect(Max("close"), "closed");

  // The words a page's own translation was asked for, told again by the model.
  Clear();
  Expect(Do("translateText", tab, Quoted("text", "Guten Tag") + Quoted("title", "de") + ",\"x\":100,\"y\":50,\"width\":80,\"height\":20,\"screen\":[900,600]"), "a selection is translated here");
  const size_t here = Questions();
  Expect(Do("translate", "", Quoted("title", "selection:askMax")) && Has("\"dialog\":{") && Questions() == here, "Max is asked only then");
  Answer(0);
  Expect(PageAnswers("plainGuten Tag"), "the same words");
  Done("translated");
  Expect(Has("\"title\":\"Translate\"") && Logged().rfind("Guten Tag") != std::string::npos && Max("close"), "in the card");

  // Two pages side by side.
  Do("selectTab", tab);
  Clear();
  Send(R"({"do":"paneArea","x":1010,"y":610})");
  Expect(Runs("addRightSplit") && Send(R"({"do":"barQuery","title":"https://pots.test/two"})") && Send(R"({"do":"barReturn"})"), "a second pane");
  const std::string beside = Selected();
  Expect(Do("pageCommitted", beside, Quoted("url", "https://pots.test/two")), "with its page");
  Runs("maxCompare");
  Expect(Has("\"title\":\"Compare\"") || Has("\"dialog\":{"), "comparing asks the first time");
  Answer(0);
  Expect(Has("What do you want to compare?") && Max("ask", Quoted("text", "Which is cheaper?")), "a question about both");
  Expect(PageAnswers(PageSays(shop)) && PageAnswers(PageSays("https://pots.test/two", "The red pot costs 55 euros and comes on Friday, with a lid that fits well.")), "each is read");
  Done("compared");
  Expect(Has("\"table\":{\"left\":\"kettles.test\",\"right\":\"pots.test\",\"rows\":[[\"Price\",\"40\",\"55\"]]}") && Logged().find("The red pot costs 55 euros") != std::string::npos, "line by line");
  Expect(Max("close"), "closed");

  // The command bar's answer, with sources one can open.
  Runs("newTab");
  Send("{\"do\":\"barQuery\",\"title\":\"what boils water\"}");
  Until([] { return Has("\"Ask Max on the web\""); }, "a model that searches has its row");
  Expect(Send("{\"do\":\"barPick\",\"n\":2}"), "the row is taken");
  Answer(0);
  Done("answered");
  Expect(Has("\"sources\":[{\"site\":\"kettles.example\",\"title\":\"Kettles\"}]"), "with where it read it");
  Expect(Max("source", ",\"n\":1,\"x\":0") && Has("https://kettles.example/a") && !Max("source", ",\"n\":1,\"x\":3"), "which opens, as the service said it");
  Max("close");

  // Where was I? The space has only a split by now: its panes are tabs too.
  Runs("maxResume");
  Answer(0);
  Done("the tabs are told of");
  Expect(Has("\"steps\":[{") && Times(state, "\"why\":\"") == 1, "with one to take up, and no tab there isn't");
  Expect(Max("step", ",\"n\":1,\"x\":0") && Max("close"), "which is gone to");

  // Tidy, by its button: every tab stays.
  for (const char* each : {"Kettle A", "Kettle B", "Train to Lyon", "Train to Nice", "Trains", "More"}) MaxPage("https://tidy.test/" + std::to_string(Times(state, "tidy.test")), each);
  const size_t tabs = Times(state, "https://tidy.test/");
  Expect(Act(Space(), "tidy") && Has("\"dialog\":{"), "tidying with a model asks");
  Answer(0);
  Until([] { return Has("\"Kitchen\"") && !Has("\"tidy\":\"running\""); }, "its groups come");
  Expect(Times(state, "https://tidy.test/") == tabs, "with every tab");

  // By itself, once turned on.
  const size_t quiet = Questions();
  const std::string pinned = MaxPage("https://pin.test/", "A long title about a blue kettle | Shop");
  Expect(Send("{\"do\":\"pinTab\",\"id\":\"" + pinned + "\"}"), "pinned");
  usleep(1300000);
  Settle();
  Expect(Questions() == quiet, "a pin sends nothing while that is off");
  Runs("maxSettings");
  Expect(MaxRow("titles", "on") && MaxRow("downloads", "on") && Send("{\"do\":\"closeSettings\"}"), "turned on");
  const std::string again = MaxPage("https://pin2.test/", "Another long title about a blue kettle | Shop");
  Expect(Send("{\"do\":\"pinTab\",\"id\":\"" + again + "\"}"), "pinned");
  Until([] { return Has("\"Blue Kettle\"") || Has("\"Blue kettle\""); }, "it gets a short name");
  const std::string folder = getenv("CRA_TEST_DOWNLOADS_DIR"), file = folder + "/e-ticket_8839201.pdf";
  std::ofstream(file) << "%PDF-1.4 secret inside";
  const auto download = [&](const std::string& state_, const std::string& from) {
    return Send("{\"do\":\"download\",\"n\":77,\"state\":\"" + state_ + "\",\"title\":\"e-ticket_8839201.pdf\",\"path\":\"" + file + "\",\"url\":\"https://rail.test/x?token=abc\",\"x\":5,\"y\":22,\"id\":\"" + from + "\"}");
  };
  Expect(download("running", again) && download("complete", again), "a file comes");
  Until([&] { return std::filesystem::exists(folder + "/Train ticket.pdf"); }, "and is renamed");
  Expect(!std::filesystem::exists(file) && Has("Train ticket.pdf"), "on the disk and in the list");
  Expect(Logged().find("secret inside") == std::string::npos && Logged().find("token=abc") == std::string::npos, "nothing of what is in it, nor its address, went out");
  const size_t card = state.find("\"renamed\":{\"n\":");
  Expect(card != std::string::npos && Send("{\"do\":\"downloadRenamed\",\"title\":\"undo\",\"n\":" + std::to_string(std::atoi(state.c_str() + card + 15)) + "}") && std::filesystem::exists(file), "which its card takes back");

  // From the download's own menu.
  Expect(Send("{\"do\":\"library\",\"title\":\"show\",\"url\":\"downloads\"}") && Has("\"title\":\"Suggest a Name\"") && Has("\"title\":\"Ask Max\u2026\""), "a file's menu has both");
  const auto entry = [&] { const size_t at = state.rfind("\"id\":\"", state.find("e-ticket_8839201.pdf", state.find("\"library\":{"))); return state.substr(at + 6, 36); };
  Expect(Do("downloadAct", "", Quoted("title", "nameByMax") + Quoted("url", entry())), "a name is asked for");
  Until([&] { return std::filesystem::exists(folder + "/Train ticket.pdf"); }, "and given");
  Expect(Has("Train ticket.pdf") && Send("{\"do\":\"library\",\"title\":\"leave\"}"), "in the list too");

  // The folder links make, named for what is in it.
  Runs("maxSettings");
  Expect(MaxRow("groupNames", "on") && Send("{\"do\":\"openSettings\",\"title\":\"newTabs\"}"), "turned on");
  Send("{\"do\":\"setSetting\",\"title\":\"groupCommandClickedLinks\",\"url\":\"on\"}");
  Expect(Send("{\"do\":\"closeSettings\"}"), "with the links' folders");
  const std::string from = MaxPage("https://group.test/", "Kettles compared");
  char opened_by[37];
  Expect(cra_shell_open(window.c_str(), "https://group.test/second", from.c_str(), 0, opened_by) == 1, "a link opens beside it");
  Settle();
  Expect(Do("pageChanged", opened_by, Quoted("url", "https://group.test/second") + Quoted("title", "Kettles and their prices")), "and says its title");
  Until([] { return Has("\"title\":\"Kitchen\""); }, "their folder has a name");

  // 5-Second Previews: Shift over a link for a second.
  Clear();
  Runs("maxSettings");
  Expect(MaxRow("downloads", "off") && MaxRow("titles", "off") && Send("{\"do\":\"closeSettings\"}"), "only what is asked for");
  const std::string home = MaxPage("https://list.test/", "A list of pots");
  const auto hovers = [&](const std::string& url) { return Do("linkHover", home, Quoted("url", url)); };
  const auto shift = [](bool down) { cra_shell_key(window.c_str(), 0x10, down ? 4 : 0, down ? 0 : 3); Settle(); };
  const auto fetched = [] { return Times(Logged(), "\"/page/"); };
  Expect(hovers("https://hop.example/"), "the pointer is on a link");
  usleep(1300000);
  Settle();
  Expect(fetched() == 0 && !Has("\"preview\":{") && !Has("\"dialog\":{"), "which alone fetches nothing");
  shift(true);
  Until([] { return Has("\"dialog\":{"); }, "with Shift it asks, the first time");
  Expect(fetched() == 0, "before anything is fetched");
  Answer(0);
  shift(false);
  Expect(hovers(""), "off it");
  shift(true);
  Expect(hovers("https://hop.example/"), "and on it again");
  Until([] { return Has("\"preview\":{") && Ordered("querySelectorAll(':hover')"); }, "its card comes");
  AnswerTo("evaluate", home, "0.1 0.2 0.3 0.05");
  Until([] { return Has("\"summary\":\"Forty euros with free delivery\""); }, "with what the page says");
  Expect(Has("\"title\":\"Blue pot\"") && Logged().find("The blue pot costs 12 euros") != std::string::npos && Logged().find("\"cookie\"") == std::string::npos, "fetched without cookies, past a redirection");
  hovers("");
  Until([] { return !Has("\"preview\":{"); }, "gone with the link");
  const size_t pages = fetched();
  for (const char* never : {"http://192.168.1.1/", "http://localhost:3000/", "file:///etc/passwd", "http://printer.local/"}) Expect(hovers(never), "on one of this network");
  usleep(1300000);
  Settle();
  Expect(fetched() == pages && !Has("\"preview\":{"), "which is never fetched");
  const size_t judged = Questions();
  Clear();
  Expect(hovers("https://moved.example/"), "one that leads there");
  Until([] { return Ordered("querySelectorAll(':hover')"); }, "is tried");
  AnswerTo("evaluate", home, "");
  Until([] { return Has("This page can\xe2\x80\x99t be previewed."); }, "and isn't followed");
  Expect(fetched() == pages + 1 && Questions() == judged, "nor told to a model");
  hovers("");
  shift(false);

  // Instant Links: listed, then opened.
  Clear();
  Expect(Send(R"({"do":"hiddenPage","title":"ready"})"), "the engine has hidden pages");
  Runs("newTab");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"top 2 cra browser\",\"on\":true}") && Send("{\"do\":\"barReturn\",\"on\":false,\"title\":\"instant\"}"), "Shift and Return");
  Answer(0);
  Until([] { return Ordered("google.com/search"); }, "Google is read where no one sees it");
  const size_t found_at = orders.rfind("\"id\":\"", orders.find("google.com/search")) + 6;
  const std::string hidden = orders.substr(found_at, 36);
  const auto tells = [&](const char* what, const std::string& text = "") { return Send("{\"do\":\"hiddenPage\",\"id\":\"" + hidden + "\",\"title\":\"" + what + "\"" + Quoted("text", text) + "}"); };
  Expect(tells("committed", "https://www.google.com/") && tells("loaded"), "it is there");
  const size_t opened = Times(state, "one.example");
  tells("said", Escaped(R"({"id":1,"result":{"result":{"type":"string","value":"{\"links\":[\"https://one.example/a\",\"https://two.example/b\"],\"blocked\":false}"}}})"));
  Done("the links are listed");
  Expect(Has("\"opens\":\"") && Has("\"site\":\"two.example\"") && opened == 0 && !Has("\"url\":\"https://one.example/a\""), "and none is open");
  Expect(Max("openAll", ",\"n\":1") && Has("https://one.example/a") && Has("https://two.example/b") && !Has("\"max\":{"), "until the person says so");

  // A sentence in the Library.
  Expect(Send("{\"do\":\"library\",\"title\":\"show\",\"url\":\"archive\"}") && Has("\"ask\":true"), "the Library takes a sentence");
  const auto seek = [](const char* text) { return Send("{\"do\":\"library\",\"title\":\"search\"" + Quoted("url", text) + "}"); };
  Expect(seek("the report about pots") && Send("{\"do\":\"library\",\"title\":\"ask\"}"), "asked");
  Answer(0);
  Until([] { return Has("\"asked\":\"report\""); }, "it is a filter now, in words");
  Expect(Logged().rfind("the report about pots") != std::string::npos && seek("") && !Has("\"asked\":"), "which goes with the search");
  Expect(Send("{\"do\":\"library\",\"title\":\"leave\"}"), "left");

  // An easel from a folder: one page is open, one is asleep.
  Clear();
  const std::string folded = MaxPage("https://fold.test/a", "Folded");
  Expect(Act(folded, "newFolderWith"), "a folder");
  const std::string shelf = IdOf("New Folder");
  Expect(Send(R"({"do":"openTab","url":"https://fold.test/b","title":"Asleep"})") && Do("moveItem", IdOf("Asleep"), Quoted("url", shelf)), "with a tab that has no page");
  Expect(Act(shelf, "maxEasel"), "its menu makes notes of it");
  Answer(0);
  Expect(PageAnswers(PageSays("https://fold.test/a")), "its page is read");
  Until([] { return Ordered("\"do\":\"readPage\""); }, "the other where no one sees it");
  Expect(AnswerTo("readPage", "", Escaped(PageSays("https://fold.test/b", "What only the sleeping page says, in a sentence long enough to be read."))), "once");
  Done("the notes are written");
  Until([] { return Has("\"The easel with these notes\""); }, "on an easel");
  Expect(In("today", "words") && !Has("Some pages couldn") && Logged().find("What only the sleeping page says") != std::string::npos, "of its own, from both");
  Expect(Max("close"), "closed");

  // A Boost from a sentence: what calls an address isn't in it.
  Clear();
  const std::string styled = MaxPage("https://style.test/", "Styled");
  Do("selectTab", styled);
  Expect(Runs("newBoost") && Has("\"asks\":true"), "a Boost can be asked for");
  Expect(Send("{\"do\":\"boost\",\"title\":\"ask\"" + Quoted("url", "bigger text") + "}"), "in words");
  Answer(0);
  Until([] { return Ordered("innerWidth"); }, "the page says its parts");
  Expect(AnswerTo("evaluate", styled, "view 1000x800\\np.x 0,0,100,20"), "without its text");
  Until([] { return Has("\"canUndo\":true"); }, "its rules are in the code");
  Expect(Send("{\"do\":\"boost\",\"title\":\"code\",\"on\":true}") && Has("font-size: 20px !important") && !Has("url(https://evil") && !Ordered("url(https://evil"), "the safe ones");
  Expect(Send("{\"do\":\"boost\",\"title\":\"undo\"}") && !Has("font-size: 20px"), "and Undo takes them back");
  Send("{\"do\":\"boost\",\"title\":\"close\"}");

  // Notify Me: the words judge until Max is told to.
  const std::string shoes = MaxPage("https://shoes.test/", "Shoes");
  Runs("maxSettings");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"notifyMe\",\"url\":\"on\"}"), "Notify Me is on");
  Expect(MaxRow("notify", "on") && Send("{\"do\":\"closeSettings\"}"), "and Max judges");
  Clear();
  const size_t unread = Questions();
  Expect(Act(shoes, "notifyMe") && Send("{\"do\":\"notifyMe\",\"title\":\"confirm\",\"text\":\"when size 42 is back\",\"url\":\"hourly\"}"), "a sentence of one's own");
  Until([] { return Ordered("\"do\":\"readPage\""); }, "the page is read");
  Expect(AnswerTo("readPage", "", "{\\\"url\\\":\\\"https://shoes.test/\\\",\\\"truncated\\\":false,\\\"contentType\\\":\\\"text/html\\\",\\\"title\\\":\\\"Shoes\\\",\\\"text\\\":\\\"Red shoes for running on roads and paths, with laces and a sole that lasts\\\\nSize 41\\\"}"), "once");
  Until([&] { return Questions() > unread; }, "and the sentence goes to the model");

  // A file of the person's.
  orders.clear();

  // Money.
  Runs("maxSettings");
  Expect(Has("This month: less than $0.01 for ") && Has("\"uses\":[{"), "what was used is counted");
  Expect(MaxRow("alert", "0.01") && MaxRow("limit", "0.01") && Send("{\"do\":\"closeSettings\"}"), "a limit, once one is set");
  Clear();
  Expect(Runs("maxAsk") && Max("ask", ",\"on\":true" + Quoted("text", "And with the other model?")) && PageAnswers(PageSays("https://kettles.test/red")), "a dearer question");
  const size_t paid = Questions();
  Done("is stopped by it");
  Expect(Has("\"problem\":") && Has("\"settings\":true") && Questions() == paid, "before it is sent");
  Runs("maxSettings");
  Expect(MaxRow("limit", "") && MaxRow("alert", "") && Send("{\"do\":\"closeSettings\"}"), "and none again");

  // A key that no longer works.
  asks("key", "\"settings\":true", "a key taken back");
  Runs("maxSettings");
  Expect(Has("\"paused\":true") && Has("Max is paused"), "pauses Max");
  const size_t paused = Questions();
  Send("{\"do\":\"closeSettings\"}");
  Runs("maxAsk");
  Settle();
  Expect(Questions() == paused, "which asks nothing more");
  NoKey(key);

  // The other services, each in its own words.
  for (const auto& [who, typed] : std::map<std::string, std::string>{{"openai", "sk-proj-made-up-0123456789-oooo"}, {"mistral", "made-up-mistral-key-0123456789"}, {"openrouter", "sk-or-v1-made-up-0123456789-rrrr"}}) {
    Runs("maxSettings");
    Connects(who, Quoted("text", typed), who.c_str());
    Send("{\"do\":\"closeSettings\"}");
    Clear();
    Runs("maxAsk");
    Expect(Has("\"dialog\":{"), "another service is asked about again");
    Answer(0);
    Expect(Max("ask", Quoted("text", "How much?")) && PageAnswers(PageSays("https://kettles.test/red")), "asked");
    Done("the answer comes");
    Expect(Has("It costs 40 euros."), who.c_str());
    asks("cut", "The answer was cut off.", "cut");
    asks("refuse", "The model declined to answer.", "refused");
    NoKey(typed);
  }
  // A model of this computer's, without a key.
  Runs("maxSettings");
  Expect(Max("set connect", Quoted("name", "local") + Quoted("url", "http://example.com/v1")) && Has("\"failed\":true"), "plain http is for near");
  Connects("local", Quoted("url", "http://127.0.0.1:8098/local/v1"), "a local model");
  Expect(Has("answers on this computer."), "says where it runs");
  Send("{\"do\":\"closeSettings\"}");
  Clear();
  Runs("maxAsk");
  Answer(0);
  Expect(Max("ask", Quoted("text", "How much?")) && PageAnswers(PageSays("https://kettles.test/red")), "asked");
  Done("the answer comes");
  Expect(Has("It costs 40 euros."), "from it");
  const std::string all = Logged();
  Expect(all.rfind("\"path\": \"/local/v1/chat/completions\", \"who\": \"\"") != std::string::npos, "with nobody's key");

  // Off.
  Runs("maxSettings");
  Max("set disconnect");
  Expect(Has("\"dialog\":{"), "asks");
  Answer(0);
  Expect(Has("\"connected\":false") && Send("{\"do\":\"closeSettings\"}") && !Has("\"max\":{"), "and is as before");
  const size_t last = Questions();
  Runs("maxAsk");
  Settle();
  Expect(Questions() == last, "nothing more is sent");
}
