// What came after Cra 1.0.9 (shell_test library): a folder made a space, Alt on a split, new tabs tidied by themselves, Clear
// Downloads, a tab that only downloads, Copied Link, a Peek in the player. A part of shell_test.cc.

// The space shown, asked about when it has tabs.
bool Deletes() { return Perform("deleteSpace") && (!Has("\"dialog\":{") || Send("{\"do\":\"dialog\",\"n\":0}")); }

// FolderIntoSpace (#3239).
void FolderBecomesSpace() {
  const std::string home = Space();
  Expect(Send(R"({"do":"createSpace","title":"Travels","emoji":"🧳"})"), "a space of its own");
  const std::string rome = Tab("Rome");
  Expect(Act(rome, "newFolderWith"), "a folder");
  const std::string trips = state.substr(state.find("\"renaming\":\"") + 12, 36);
  Expect(Do("renameItem", trips, Quoted("title", "Trips")) && Has("\"intoSpace\":\"Trips\""), "its menu can make it a space");
  const std::string travels = Space();
  Expect(Act(trips, "intoSpace") && Space() != travels && In("pinned", "Rome") && !Has("\"intoSpace\":\"Trips\""), "which has its tabs, pinned as they were");
  Expect(!Act(rome, "intoSpace"), "not for a tab");
  Expect(Deletes() && Send("{\"do\":\"focusSpace\",\"id\":\"" + travels + "\"}") && Deletes() && Send("{\"do\":\"focusSpace\",\"id\":\"" + home + "\"}"), "gone again");
}

// Alt on a split puts the open tab at its left (#3255).
void JoinsSplit() {
  const std::string left = Tab("Lark"), right = Tab("Rook");
  Expect(Do("combine", right, Quoted("url", left) + ",\"on\":false") && Has("\"split\":{") && !Act(left, "joinSplit"), "the open split can't join itself");
  const std::string open = Tab("Wren");
  Expect(Has("\"joins\":true") && !Act(open, "joinSplit"), "another can be joined");
  Expect(Act(right, "joinSplit") && Selected() == right && !Act(right, "joinSplit"), "and is, once");
  const size_t split = state.find("\"children\":[", state.find("\"today\":["));
  const auto at = [&](const std::string& id) { return state.find("\"id\":\"" + id + "\"", split); };
  Expect(at(open) < at(left) && at(left) < at(right) && at(right) != std::string::npos, "at its left");
  for (const auto& tab : {left, right, open}) Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}"), "closed");
}

// Settings ▸ Tidy new tabs automatically (#3250): the tabs there were stay, new ones get a header once they have settled and
// nobody is in the list.
void TidiesByItself() {
  const std::string home = Space();
  const auto set = [](const char* row, const char* to) { return Send(std::string("{\"do\":\"setSetting\",\"title\":\"") + row + "\",\"url\":\"" + to + "\"}"); };
  Expect(Send(R"({"do":"createSpace","title":"Broom","emoji":"🧹"})"), "a space of its own");
  const std::string old = Tab("Old");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"behavior\"}") && Has("\"autoTidyTabs\"") && set("autoTidyTabs", "on") && Send("{\"do\":\"closeSettings\"}"), "switched on");
  Expect(Send("{\"do\":\"listInUse\",\"on\":true}"), "the pointer goes over the list");
  for (const std::string n : {"1", "2", "3", "4"}) {
    const std::string url = "\"url\":\"https://github.com/a/b/pull/" + n + "\"";
    Expect(Send("{\"do\":\"openTab\"," + url + ",\"title\":\"Pull " + n + "\"}") && Send("{\"do\":\"pageCommitted\",\"id\":\"" + IdOf("Pull " + n) + "\"," + url + "}"), "new tabs, six in all");
  }
  const std::string last = Tab("Shown");
  std::this_thread::sleep_for(std::chrono::milliseconds(7000));
  Settle();
  const auto grouped = [&] { const size_t at = state.find("\"kind\":\"tabs\""); return at != std::string::npos; };
  Expect(!grouped(), "nothing moves under it");
  Expect(Send("{\"do\":\"listInUse\",\"on\":false}"), "it rests");
  Until(grouped, "and they are grouped");
  Expect(Selected() == last && Has("\"Old\"") && Has("\"Shown\""), "what was there and what is open stay");
  Expect(set("autoTidyTabs", "off") && Deletes() && Send("{\"do\":\"focusSpace\",\"id\":\"" + home + "\"}"), "switched off");
  (void)old;
}

// Clear Downloads (#652), after DownloadedPictures' rows.
void ClearsDownloads() {
  const std::string folder = getenv("CRA_TEST_DOWNLOADS_DIR");
  Expect(Send("{\"do\":\"download\",\"n\":74,\"title\":\"big.iso\",\"url\":\"https://a.example/big.iso\",\"path\":\"" + folder + "/big.iso\",\"state\":\"running\",\"x\":1,\"y\":9}"), "one on its way");
  Expect(InLibrary("show", ",\"url\":\"downloads\"") && Has("Dog.jpg") && Has("big.iso") && Has("\"canClearDownloads\":true"), "the downloads");
  Expect(InLibrary("clearDownloads") && Has("Clear Downloads?") && Has("Your files stay on your computer.") && Has("Dog.jpg"), "it asks first");
  Expect(Send("{\"do\":\"dialog\",\"n\":0}") && Has("big.iso") && !Has("Dog.jpg") && !Has("Notes.txt") && !Has("other.txt"), "what ended goes, what is on its way stays");
  Expect(std::filesystem::exists(folder + "/Dog.jpg") && std::filesystem::exists(folder + "/Notes.txt") && !InLibrary("clearDownloads"), "the files too, and there is nothing more to clear");
  Expect(Send("{\"do\":\"download\",\"n\":74,\"title\":\"big.iso\",\"url\":\"https://a.example/big.iso\",\"path\":\"" + folder + "/big.iso\",\"state\":\"cancelled\",\"x\":1,\"y\":9}") && InLibrary("leave"), "done");
}

// A tab that never showed a page, only its download, goes as the download starts (#3135).
void TabOnlyDownloads() {
  const std::string from = Tab("Shop");
  Expect(Send("{\"do\":\"pageCommitted\",\"id\":\"" + from + "\",\"url\":\"https://side.test/Shop\"}"), "a page");
  const std::string made = Tab("Invoice");
  const auto report = [](const std::string& tab, int n, const char* more) {
    return Send("{\"do\":\"download\",\"id\":\"" + tab + "\",\"n\":" + std::to_string(n) + ",\"state\":\"running\",\"title\":\"i.pdf\",\"path\":\"/nowhere/i.pdf\",\"url\":\"https://a.example/i.pdf\",\"x\":1,\"y\":9" + more + "}");
  };
  Expect(report(from, 75, "") && Has(from), "a page's download leaves its tab");
  Expect(report(made, 76, ",\"on\":true") && !Has("\"id\":\"" + made + "\"") && Selected() == from, "a tab that is only that goes, back to the one it came from");
  for (const char* n : {"75", "76"}) Expect(Send(std::string("{\"do\":\"download\",\"n\":") + n + ",\"state\":\"cancelled\",\"title\":\"i.pdf\",\"path\":\"/nowhere/i.pdf\",\"url\":\"https://a.example/i.pdf\",\"x\":1,\"y\":9}"), "ended");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + from + "\"}"), "closed");
}

// Alt and Ctrl over the tab list, whoever has the keys.
void HeldOverList() {
  Key(0x12, 2, 0);
  Expect(!Has("\"held\":2"), "elsewhere a key held says nothing");
  Key(0x12, 0, 3);
  Expect(Send("{\"do\":\"listInUse\",\"on\":true}") && Send("{\"do\":\"listInUse\",\"on\":false,\"n\":1}"), "the pointer rests on the list");
  Key(0x12, 2, 0);
  Expect(Has("\"held\":2"), "Alt is told, from a page too");
  Key(0x12, 0, 3);
  Expect(!Has("\"held\":2"), "until it is let go");
  Key(0x11, 0, 0);
  Expect(Has("\"held\":1") && Send("{\"do\":\"listInUse\",\"on\":false}") && !Has("\"held\":1"), "Ctrl too, until the pointer leaves");
  Key(0x11, 0, 3);
}

// Copy Link in a page's menu says so (#3156).
void CopiesLink() {
  const std::string tab = Tab("Linked");
  Expect(Send("{\"do\":\"copiedLink\",\"id\":\"" + tab + "\",\"url\":\"https://a.example/\"}") && Has("\"toast\":{") && Has("Copied Link"), "a toast");
  Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}"), "closed");
}

// What plays in a Peek left behind has its card (#3323).
void PeekPlays() {
  const std::string source = Tab("Forum");
  Expect(Send(R"({"do":"linkOpens","id":")" + source + R"(","url":"https://film.test/","title":"window"})") && !PeekId().empty(), "a Peek");
  const std::string film = PeekId();
  const auto page = [&](const std::string& verb, const std::string& more) { return Send("{\"do\":\"" + verb + "\",\"id\":\"" + film + "\"" + more + "}"); };
  Expect(Send(R"({"do":"peek","id":")" + film + R"(","title":"landed"})") && page("pageChanged", R"(,"url":"https://film.test/","title":"Film")"), "its page");
  Expect(page("pageAudible", ",\"on\":true") && page("pageMedia", ",\"state\":\"active\",\"on\":true") && !Has("\"player\":{"), "plays, on screen");
  const std::string other = Tab("Elsewhere");
  Until([] { return Has("\"player\":{\"cards\":["); }, "and behind another tab it has a card");
  Expect(Has("\"title\":\"Film\"") && Has("\"video\":false"), "its page's");
  orders.clear();
  Expect(Send("{\"do\":\"player\",\"id\":\"" + film + "\",\"title\":\"dismiss\"}") && !Has("\"player\":{"), "which goes");
  Expect(page("pageMedia", ",\"state\":\"suspended\",\"on\":true") && page("pageMedia", ",\"state\":\"active\",\"on\":true"), "it plays again");
  Until([] { return Has("\"player\":{\"cards\":["); }, "with its card");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + film + "\"}") && Selected() == source && PeekId() == film && !Has("\"player\":{"), "a click on it comes back to the Peek");
  Expect(Send(R"({"do":"peek","id":")" + film + R"(","title":"expand"})") && PeekId().empty() && Has("\"title\":\"Film\""), "made a tab");
  Expect(Send("{\"do\":\"selectTab\",\"id\":\"" + other + "\"}"), "left");
  Until([] { return Has("\"player\":{\"cards\":["); }, "it still plays, as that tab");
  Expect(!Has(film), "nothing is left of the Peek");
  for (const auto& tab : {IdOf("Film"), other, source}) Expect(Send("{\"do\":\"closeTab\",\"id\":\"" + tab + "\"}"), "closed");
  Expect(!Has("\"player\":{"), "and the card with it");
}
