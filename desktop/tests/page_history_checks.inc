// Each tab's back and forward list, kept in a file of its own (#273, desktop/shell/PageHistories.swift). A part of shell_test.cc.

std::string Listed(const std::string& id, int* place = nullptr) {
  int n = -1;
  const char* list = cra_shell_history(id.c_str(), &n);
  if (place) *place = n;
  return list ? list : "";
}
// As the engine tells it. "c3RhdGU=" is "state".
bool TellsList(const std::string& id, const std::string& url, const std::string& list, int n) {
  return cra_shell_send(nullptr, (R"({"do":"pageState","id":")" + id + R"(","text":")" + list + R"(","n":)" + std::to_string(n) + R"(,"url":")" + url + "\"}").c_str()) == 1;
}
bool Commits(const std::string& id, const std::string& url) {
  return Send(R"({"do":"pageCommitted","id":")" + id + R"(","url":")" + url + "\"}") && Send(R"({"do":"pageChanged","id":")" + id + R"(","url":")" + url + "\"}");
}
bool Goes(const std::string& id) { return Send(R"({"do":"pageGone","id":")" + id + "\"}"); }

// A duplicate has its page from the tab's, which is live (#1893); a tab with none has nothing to give.
void DuplicatesPage() {
  const std::string tab = Tab("Gannet"), url = "https://side.test/Gannet";
  orders.clear();
  Expect(Send(R"({"do":"perform","title":"duplicateTab"})") && Count("\"title\":\"Gannet\"") >= 2 && !Ordered("\"do\":\"duplicatePage\""), "with no page, only its address");
  Expect(Commits(tab, url), "its page is there");
  orders.clear();
  Expect(Send(R"({"do":"perform","title":"duplicateTab"})") && Selected() == tab, "a copy, behind");
  const size_t at = orders.find("\"do\":\"duplicatePage\",\"id\":\"");
  Expect(at != std::string::npos && orders.find("\"text\":\"" + tab + "\"", at) != std::string::npos, "has its page from the tab's");
  const std::string copy = orders.substr(orders.find("\"id\":\"", at) + 6, 36);
  Expect(copy != tab && Has("\"" + copy + "\""), "and is in the state told with it");
}

// A split made of a pinned tab goes on with its live page, which is its copy's from then on (#1113).
void SplitTakesPage() {
  const auto renamed = [](const std::string& tab) {
    const size_t at = orders.find("\"do\":\"rename\",\"id\":\"" + tab + "\",\"text\":\"");
    return at == std::string::npos ? "" : orders.substr(orders.find("\"text\":\"", at) + 8, 36);
  };
  const auto pin = [](const std::string& title) {
    const std::string tab = Tab(title);
    Expect(Send(R"({"do":"pinTab","id":")" + tab + "\"}") && Send(R"({"do":"selectTab","id":")" + tab + "\"}") && Commits(tab, "https://side.test/" + title), "a pinned tab with its page");
    Expect(Send(R"({"do":"pageNav","id":")" + tab + R"(","back":true,"forward":false,"on":false})"), "which has been elsewhere");
    orders.clear();
    return tab;
  };
  const std::string heron = pin("Hoopoe");
  Expect(Send(R"({"do":"perform","title":"addSplitView"})"), "Add Split View");
  const std::string copy = renamed(heron);
  Expect(!copy.empty() && copy != heron && In("today", "2 Tabs") && In("pinned", "Hoopoe"), "its copy has its page");
  Expect(Send(R"({"do":"barEscape"})") && Selected() == copy && Has("\"back\":true"), "and what was known of it");
  Expect(Goes(heron) && Commits(copy, "https://side.test/Hoopoe"), "as the engine then says");
  orders.clear();
  Expect(Send(R"({"do":"selectTab","id":")" + heron + "\"}") && Commits(heron, "https://side.test/Hoopoe") && !Ordered("\"do\":\"rename\""), "shown again, the pinned tab has its own");

  // The one its page asks "Leave site?" for keeps it.
  const std::string ibis = pin("Ibis");
  Expect(Send(R"({"do":"closeTab","id":")" + ibis + "\"}") && Ordered("\"do\":\"leavePage\""), "asked");
  Expect(Send(R"({"do":"perform","title":"addSplitView"})") && renamed(ibis).empty(), "a page that is asked stays");
  Expect(Send(R"({"do":"pageAnswered","id":")" + ibis + R"(","on":false})") && Send(R"({"do":"barEscape"})"), "and its tab too");

  // Peek's Add To Split.
  const std::string jay = pin("Jacana");
  Expect(Send(R"({"do":"linkOpens","id":")" + jay + R"(","url":"https://peek.test/","title":"newTab","n":0,"y":0.1})") && !PeekId().empty(), "a Peek over a pinned tab");
  const std::string peek = PeekId();
  Expect(Send(R"({"do":"pageCommitted","id":")" + peek + R"(","url":"https://peek.test/"})") && Send(R"({"do":"peekFrom","id":")" + peek + R"(","x":0,"y":0,"width":100,"height":100,"screen":[1,1,9]})"), "with its page");
  orders.clear();
  Expect(Send(R"({"do":"peek","id":")" + peek + R"(","title":"split"})") && !renamed(peek).empty(), "beside the tab");
  Expect(!renamed(jay).empty() && renamed(jay) != renamed(peek) && Has("\"" + renamed(jay) + "\""), "whose page goes on too");
}

void PageHistories() {
  DuplicatesPage();
  SplitTakesPage();
  const std::string one = "https://side.test/Crane", two = one + "/two", three = one + "/three";
  const std::string tab = Tab("Crane");
  Expect(Listed(tab).empty(), "a new tab has no list");
  Expect(Commits(tab, one) && Commits(tab, two) && TellsList(tab, two, "c3RhdGU=", 1), "its page tells its own");
  int n = 0;
  const int before = calls;
  Expect(Listed(tab, &n) == "c3RhdGU=" && n == 1 && calls == before, "which its next page opens with, at its place");
  Expect(Goes(tab) && Listed(tab) == "c3RhdGU=", "so does one it opens after Unload Tab");
  Expect(Commits(tab, three) && Listed(tab).empty(), "not when the tab went elsewhere since");
  Expect(TellsList(tab, three, "dGhyZWU=", 2) && Listed(tab) == "dGhyZWU=", "until its page says so");
  Expect(!TellsList(tab, three, "", 0) && Listed(tab) == "dGhyZWU=", "a page with nothing in it leaves the last one");
  Expect(!TellsList("00000000-0000-0000-0000-000000000000", one, "c3RhdGU=", 0) && Listed("00000000-0000-0000-0000-000000000000").empty() && Listed("nothing").empty(), "no tab, no list");

  // The page of a closed tab goes after its row.
  const std::string closed = Tab("Dove");
  Expect(Commits(closed, "https://side.test/Dove") && Send(R"({"do":"closeTab","id":")" + closed + "\"}") && Send(R"({"do":"pageAnswered","id":")" + closed + R"(","on":true})") && !In("today", "Dove"), "closed");
  Expect(TellsList(closed, "https://side.test/Dove", "ZG92ZQ==", 0) && Goes(closed), "its page says where it was as it goes");
  Expect(Send(R"({"do":"reopenTab"})") && Listed(closed) == "ZG92ZQ==", "and it opens again with it");

  // A pinned tab's page, closed on its home, loads anew (#1476); one that had gone on keeps its list for Ctrl+Shift+T (#566).
  const std::string home = "https://side.test/Egret", pinned = Tab("Egret");
  const auto close = [&] { return Send(R"({"do":"closeTab","id":")" + pinned + "\"}") && Send(R"({"do":"pageAnswered","id":")" + pinned + R"(","on":true})"); };
  Expect(Send(R"({"do":"pinTab","id":")" + pinned + "\"}") && Commits(pinned, home) && TellsList(pinned, home, "aG9tZQ==", 1), "pinned");
  Expect(Goes(pinned) && Listed(pinned) == "aG9tZQ==", "unloaded, it keeps it");
  Expect(Commits(pinned, home) && Send(R"({"do":"selectTab","id":")" + pinned + "\"}") && close() && TellsList(pinned, home, "aG9tZQ==", 1) && Goes(pinned) && Listed(pinned).empty(), "closed on its home, not");
  Expect(Send(R"({"do":"selectTab","id":")" + pinned + "\"}") && Commits(pinned, home + "/on") && close() && TellsList(pinned, home + "/on", "b24=", 1) && Goes(pinned) && Listed(pinned).empty(), "closed elsewhere, it is on its home again");
  Expect(Send(R"({"do":"reopenTab"})") && Listed(pinned) == "b24=", "and Ctrl+Shift+T has the list back");

  // Never one of an incognito page.
  const std::string first = window;
  Expect(Perform("newIncognitoWindow") && NewWindow(true) == 1, "incognito");
  const std::string hidden = Tab("Finch");
  Expect(Commits(hidden, "https://side.test/Finch") && !TellsList(hidden, "https://side.test/Finch", "c2VjcmV0", 0) && Listed(hidden).empty(), "keeps none");
  Expect(!std::filesystem::exists(std::string(getenv("CRA_DATA_DIR")) + "/PageHistory/" + hidden + ".json"), "nor a file");
  cra_shell_window_closed(window.c_str());
  Turn(first);

  // One nobody has any more goes at the next start; and what was told last is written as Yor ends.
  std::ofstream(std::string(getenv("CRA_DATA_DIR")) + "/PageHistory/00000000-0000-0000-0000-000000000000.json") << "{}";
  Expect(TellsList(tab, three, "bGFzdA==", 2), "the last word");
}

void PageHistoriesAgain() {
  const std::string tab = IdOf("Crane");
  int n = 0;
  Expect(Listed(tab, &n) == "bGFzdA==" && n == 2, "the next run has the tab's list");
  Expect(Listed(IdOf("Dove")) == "ZG92ZQ==", "and the others'");
  const std::string left = std::string(getenv("CRA_DATA_DIR")) + "/PageHistory/00000000-0000-0000-0000-000000000000.json";
  Until([&] { return !std::filesystem::exists(left); }, "one of no tab is gone");
}
