// Where the pages that pages and extensions open go, and what closes, clears and moves with its question asked (shell_test opening). A part
// of shell_test.cc. Each check has a space of its own.

// The Today list of the space the tab, or the space, `id` is in.
std::string TodayOf(const std::string& id) {
  const size_t at = state.find("\"id\":\"" + id + "\"", state.find("\"spaces\":["));
  return at == std::string::npos ? "" : state.substr(state.find("\"todayList\":\"", at) + 13, 36);
}
std::string NewSpace(const std::string& title) {
  const std::string before = Space();
  Expect(Send(R"({"do":"createSpace","title":")" + title + R"(","emoji":""})") && Space() != before, "a space of its own");
  return Space();
}
// Of another profile, whose Chromium folder is `folder`.
std::string ProfileSpace(const std::string& title, std::string& folder) {
  const std::string made = NewSpace(title);
  Expect(Send(R"({"do":"newProfile","title":")" + title + R"(","ids":[")" + made + "\"]}"), "with a profile of its own");
  const std::string probe = Tab("Probe " + title), row = state.substr(0, state.find("\"title\":\"Probe " + title));
  const size_t at = row.rfind("\"profile\":\"Profile ");
  Expect(at != std::string::npos, "whose folder its tabs load in");
  folder = row.substr(at + 11, row.find('"', at + 11) - at - 11);
  Expect(Act(probe, "archive"), "put away");
  return made;
}
std::string Opened(const std::string& url, const std::string& opener, bool select) {
  char id[37] = "";
  Expect(Open(url.c_str(), opener.empty() ? nullptr : opener.c_str(), select, id) == 1, "a page's new tab");
  return id;
}
bool Told(const std::string& verb, const std::string& id) { return Ordered("\"do\":\"" + verb + "\",\"id\":\"" + id + "\""); }
bool PageAnswers(const std::string& id, bool leaves) { return Do("pageAnswered", id, leaves ? ",\"on\":true" : ",\"on\":false"); }

// Clear on the last Today tab, the open one, asks its page first (#1612, #944); on several it never does.
void ClearsLast() {
  const std::string space = NewSpace("Clears");
  Loaded("Shrimp", "https://clear.test/shrimp");
  const std::string last = Loaded("Prawn", "https://clear.test/prawn");
  orders.clear();
  Expect(Perform("clearToday") && !In("today", "Shrimp") && In("today", "Prawn") && !Ordered("leavePage"), "those behind go unasked");
  Expect(Perform("clearToday") && Told("leavePage", last) && In("today", "Prawn"), "the last one's page is asked");
  Expect(PageAnswers(last, false) && In("today", "Prawn"), "and may stay");
  orders.clear();
  Expect(Act(space, "clearToday") && Told("leavePage", last) && In("today", "Prawn"), "so is it from the sidebar's Clear");
  const std::string newer = Tab("Krill");
  Expect(Do("selectTab", last) && PageAnswers(last, true) && In("today", "Prawn") && In("today", "Krill"), "with another tab there meanwhile, nothing goes");
  Expect(Act(newer, "archive") && Perform("clearToday") && PageAnswers(last, true) && !In("today", "Prawn"), "else it goes once it is let go");
}

// Air Traffic Control for the tabs a page opens (#868).
void RoutesLinks() {
  std::string folder;
  const std::string there = NewSpace("Pier"), far = ProfileSpace("Fjord", folder), home = NewSpace("Dock"), page = Loaded("Links", "https://links.test/");
  Route("routed.test", there);
  Route("fjord.test", far);
  orders.clear();
  const std::string behind = Opened("https://routed.test/a", page, false);
  Expect(TodayOf(behind) == TodayOf(there) && Space() == home && Selected() == page && !Told("unload", behind), "a Ctrl-click's page goes to the space its route names, behind");
  const std::string other = Opened("https://fjord.test/a", page, false);
  Expect(TodayOf(other) == TodayOf(far) && Told("unload", other) && orders.find("\"do\":\"unload\",\"id\":\"" + other) < orders.find("\"do\":\"load\",\"id\":\"" + other), "on another profile it is loaded anew there, and the page made here goes");
  orders.clear();
  const std::string front = Opened("https://routed.test/b", page, true);
  Expect(Space() == there && Selected() == front && !Told("unload", front) && Do("focusSpace", home), "one in front takes the window along");
  const std::string across = Opened("https://fjord.test/b", page, true);
  Expect(Space() == far && Selected() == across && Told("unload", across) && !Told("load", across) && Do("focusSpace", home), "and loads anew on another profile");
  const std::string plain = Opened("https://plain.test/", page, false);
  Expect(TodayOf(plain) == TodayOf(home) && !Told("unload", plain), "one with no route stays with its page");

  // Pop-ups Chromium held back.
  Expect(Do("selectTab", page) && Send(R"({"do":"pagePopups","id":")" + page + R"(","text":"{\"ids\":[1,2],\"urls\":[\"https://fjord.test/pop\",\"https://plain.test/pop\"]}"})") && Send(R"({"do":"page","title":"popup"})"), "two pop-ups");
  const auto listed = [](const std::string& url, const std::string& space) {
    const size_t at = state.find("\"url\":\"" + url + "\""), list = state.rfind("\"id\":\"" + space + "\"", at), next = state.find("\"todayList\":\"", list);
    return at != std::string::npos && list != std::string::npos && state.find("\"todayList\":\"", at) == next;
  };
  Expect(listed("https://fjord.test/pop", far) && listed("https://plain.test/pop", home), "follow their routes too");
}

// A page's new tab is in the page's own space, whichever is shown; with "Reuse existing tabs", one with its address already is shown.
void OpensBesideItsPage() {
  const std::string there = NewSpace("Shoal"), page = Loaded("Slow", "https://slow.test/"), here = NewSpace("Reefs"), open = Tab("Coral");
  const std::string made = Opened("https://slow.test/late", page, false);
  Expect(TodayOf(made) == TodayOf(there) && Space() == here && Selected() == open, "a tab from a page in another space is in that one");
  const std::string sudden = Opened("https://slow.test/sudden", page, true);
  Expect(TodayOf(sudden) == TodayOf(there) && Space() == there && Selected() == sudden, "and one in front takes the window along, as on the Mac");
  Expect(Do("selectTab", page) && Setting("behavior", "reuseExistingTabs", "on"), "Reuse existing tabs");
  orders.clear();
  const std::string again = Opened("https://slow.test/late", page, true);
  Expect(Selected() == made && Count("\"url\":\"https://slow.test/late\"") == 1 && !Has(again) && Told("unload", again), "an address that is open shows its tab, and the page made for it goes");
  Expect(Setting("behavior", "reuseExistingTabs", "off"), "off again");
}

// A page an extension of another profile opens by itself (chrome.tabs.create) waits in a space on that profile (#1792, #107).
void ExtensionsPage() {
  std::string folder;
  const std::string far = ProfileSpace("Lagune", folder), home = NewSpace("Wharf"), page = Loaded("Work", "https://work.test/");
  const auto made = [](const std::string& in) { return Send(R"({"do":"pageMadeIn","profile":")" + in + "\"}"); };
  orders.clear();
  Expect(made(folder), "the engine says which profile made the next page");
  const std::string sale = Opened("https://sale.test/", page, true);
  Expect(TodayOf(sale) == TodayOf(far) && Space() == home && Selected() == page && !Told("unload", sale) && !Told("load", sale), "it is in the profile's space, behind, with the page it has");
  Expect(made(folder), "with no page to come from");
  Expect(TodayOf(Opened("https://sale.test/two", "", true)) == TodayOf(far) && Space() == home && Selected() == page, "the same");
  Expect(made(folder) && TodayOf(Opened("https://sale.test/three", sale, true)) == TodayOf(far) && Space() == home && Selected() == page, "or from that profile's last page, out of sight");
  Expect(made("Default"), "one of the space's own profile");
  const std::string welcome = Opened("https://welcome.test/", "", true);
  Expect(TodayOf(welcome) == TodayOf(home) && Selected() == welcome, "comes forward");
  Expect(Do("selectTab", page), "back");
  const std::string link = Opened("https://work.test/link", page, true);
  Expect(TodayOf(link) == TodayOf(home) && Selected() == link, "and it was said of one page only");
}

// A permission a Peek's or a Little Window's page asks for goes with the page into its tab.
void PermissionMoves() {
  NewSpace("Asks");
  const std::string source = Loaded("Mail", "https://mail.test/");
  const auto asks = [](const std::string& id, int n) { return Do("permissionAsked", id, ",\"n\":" + std::to_string(n) + ",\"x\":4,\"url\":\"https://call.test/\""); };
  const auto peeks = [&] {
    Expect(Do("linkOpens", source, R"(,"url":"https://call.test/","title":"window","n":4,"y":0.1)") && !PeekId().empty(), "a Peek");
    Expect(Send(R"({"do":"peekFrom","id":")" + PeekId() + R"(","x":0,"y":0,"width":100,"height":200,"screen":[50,50,0]})") && Do("peekFound", PeekId()) && Do("peek", PeekId(), Quoted("title", "landed")), "stands");
    return PeekId();
  };
  Expect(asks(peeks(), 21) && Has("\"permission\":{") && Do("peek", PeekId(), Quoted("title", "expand")) && PeekId().empty() && Has("\"permission\":{"), "expanded, its tab asks");
  orders.clear();
  Expect(Send(R"({"do":"permission","n":21,"on":true})") && Ordered("allowPermission") && !Has("\"permission\":{"), "and the answer is the page's");
  Expect(Do("selectTab", source) && asks(peeks(), 22) && Do("peek", PeekId(), Quoted("title", "split")) && Has("\"split\":{") && Has("\"permission\":{") && Send(R"({"do":"permission","n":22,"on":false})"), "so does a pane");

  const std::string first = window;
  Expect(Send(R"({"do":"openLinkInLittle","url":"https://call.test/little"})") && NewWindow(false) == 1 && Has("\"little\":{"), "a Little Window");
  const std::string little = window;
  const size_t at = state.find("\"url\":\"https://call.test/little\""), id = state.rfind("\"id\":\"", at);
  Expect(asks(state.substr(id + 6, 36), 23) && Has("\"permission\":{") && Send(R"({"do":"little","title":"open"})"), "asks, and becomes a tab");
  cra_shell_window_closed(little.c_str());
  Turn(first);
  Expect(Has("\"permission\":{") && Send(R"({"do":"permission","n":23,"on":true})"), "which asks");
}

// Separate From Pinned Tab keeps the page in its container (#1535).
void SeparatesInContainer() {
  NewSpace("Jars");
  const std::string pin = Loaded("Jar", "https://jar.test/");
  Expect(Do("pinTab", pin) && Act(pin, "moveToContainer", Quoted("url", kWork)) && Do("pageChanged", pin, Quoted("url", "https://jar.test/away")), "a pinned tab in a container, away from its page");
  Expect(Act(pin, "separatePinned") && In("today", "https://jar.test/away"), "separated");
  const std::string row = state.substr(0, state.find("\"url\":\"https://jar.test/away\""));
  Expect(row.substr(row.rfind("\"children\":")).find("\"container\":{") != std::string::npos, "its page's tab is in the container too");
}

// Next Space on the last goes to the first, and Previous Space on the first to the last (#1408).
void SpacesWrap() {
  const std::string last = NewSpace("Last");
  Expect(Perform("nextSpace") && Space() != last, "Next Space wraps");
  const std::string first = Space();
  Expect(Perform("previousSpace") && Space() == last && Perform("nextSpace") && Space() == first, "and Previous Space");
  Expect(Archive() && Has("\"library\":{") && Perform("previousSpace") && Has("\"library\":{") && Perform("nextSpace") && !Has("\"library\":{"), "from the Library, Next Space leaves it, and nothing is before it");
}

// Ctrl+W on a favorite that is a Split View is about all its panes (#784, #803, #804).
void ClosesFavoriteSplit() {
  NewSpace("Pairs");
  const std::string rest = Loaded("Rest", "https://pair.test/rest"), left = Loaded("Left", "https://pair.test/left"), right = Loaded("Right", "https://pair.test/right");
  Expect(Pick("Left") && Picks("openInSplitView", "Right") && Do("favoriteTab", right) && Has("\"split\":{"), "a split of two, a favorite");
  const auto shown = [&] { return Do("selectTab", rest) && Do("selectTab", right); };
  const auto gone = [&] { return Selected() != left && Selected() != right; };
  Expect(shown() && Do("pageChanged", left, Quoted("url", "https://pair.test/away")), "the pane beside is away");
  orders.clear();
  Expect(Perform("closeTab") && Told("navigate", left) && !Told("navigate", right) && !Told("unload", left) && gone(), "it goes home, and both stay loaded");
  Expect(shown() && Do("pageAudible", left, ",\"on\":true"), "the pane beside plays");
  orders.clear();
  Expect(Perform("closeTab") && Told("leavePage", left) && Told("leavePage", right) && Do("pageAudible", left, ",\"on\":false"), "both pages are asked, which stops the sound");
  std::this_thread::sleep_for(std::chrono::milliseconds(2300));
  Settle();
  Expect(!PageAnswers(left, true) && PageAnswers(right, true) && Told("unload", left) && Told("unload", right) && gone(), "and both are unloaded, as when it was pressed");
}

// A load that fails doesn't name the tab after the page that says so (#1263).
void ErrorKeepsName() {
  NewSpace("Names");
  const std::string tab = Loaded("Kelpie", "https://names.test/a");
  const auto page = [&](const std::string& title, bool secure) { return Do("pageChanged", tab, Quoted("url", "https://names.test/a") + Quoted("title", title) + (secure ? ",\"on\":true" : ",\"on\":false") + ",\"x\":0,\"y\":0"); };
  Expect(page("Kelpie", true) && Do("pageGone", tab) && Do("pageCommitted", tab, Quoted("url", "https://names.test/a")) && page("names.test", false) && In("today", "names.test"), "the row says the site that can't be reached");
  Expect(Do("pageCommitted", tab, Quoted("url", "https://names.test/a")) && In("today", "Kelpie"), "its name is back once a page is");
  Expect(page("Selkie", true) && In("today", "Selkie"), "which may give another");
}

// Open Passwords shows the site's own, in the one tab (#905).
void SitesPasswords() {
  NewSpace("Keys");
  Loaded("Login", "https://www.login.test/in");
  Expect(Perform("openPasswords") && Has("chrome://password-manager/passwords?q=login.test"), "searched for the site");
  const std::string page = Selected();
  Expect(Do("selectTab", IdOf("Login")) && Perform("openPasswords") && Selected() == page && Count("\"url\":\"chrome://password-manager/passwords?q=login.test\"") == 1, "once");
}

// A tab opened behind the page is named for the list to scroll to.
void ShowsOpened() {
  NewSpace("Lists");
  const std::string page = Loaded("Long", "https://long.test/");
  const auto shown = [](const std::string& id) { return Has("\"openedRow\":{\"id\":\"" + id + "\""); };
  const std::string behind = Opened("https://long.test/a", page, false);
  Expect(shown(behind), "a Ctrl-click's row");
  Expect(Act(behind, "newFolderWith") && Do("renameItem", IdOf("New Folder")) , "in a folder");
  const std::string folder = IdOf("New Folder");
  Expect(Do("moveItem", page, Quoted("url", folder) + ",\"n\":0") && Setting("behavior", "linksStayInPinnedFolders", "on") && Do("selectTab", page), "with its page");
  const std::string kept = Opened("https://long.test/b", page, false);
  Expect(shown(kept) && Do("toggleFolder", folder), "a row in an open folder; then it is closed");
  Opened("https://long.test/c", page, false);
  Expect(shown(folder), "and the folder stands for it");
  Expect(Setting("behavior", "linksStayInPinnedFolders", "off") && Do("selectTab", page) && Perform("toggleSidebar"), "with the sidebar hidden");
  Expect(!shown(Opened("https://long.test/d", page, false)) && Perform("toggleSidebar"), "a toast says it instead");
}

// Share Favorites: a favorite moves to another profile's.
void MovesFavorite() {
  std::string folder;
  const std::string far = ProfileSpace("Atoll", folder), home = NewSpace("Basin"), star = Tab("Star"), id = folder.substr(8);
  // A row's keys are sorted: a space's favorites come before its id.
  const auto has = [](const std::string& space) {
    const size_t at = state.find("\"id\":\"" + space + "\"", state.find("\"spaces\":[")), from = state.rfind("\"favorites\":[", at);
    return state.substr(from, at - from).find("\"title\":\"Star\"") != std::string::npos;
  };
  Expect(Do("favoriteTab", star) && has(home) && !Has("\"sharedFavorites\":true") && !Act(star, "moveToProfile", Quoted("url", id)), "a space's own favorite moves to no profile");
  Expect(Setting("behavior", "sharedFavorites", "on") && Has("\"sharedFavorites\":true"), "shared");
  Expect(!Act(star, "moveToProfile", Quoted("url", star)) && Act(star, "moveToProfile", Quoted("url", id)) && !has(home) && has(far), "it goes to the other profile's");
  Expect(Act(star, "moveToProfile") && has(home) && !has(far), "and back to Default's");
  Expect(Setting("behavior", "sharedFavorites", "off"), "off again");
}

// A page that stays when several picks close isn't among those Ctrl+Shift+T brings back together.
void StaysOutOfReopen() {
  NewSpace("Picks");
  Loaded("Base", "https://pick.test/base");
  const std::string stays = Loaded("Barb", "https://pick.test/barb"), goes = Loaded("Fin", "https://pick.test/fin");
  Loaded("Gill", "https://pick.test/gill");
  Expect(Pick("Barb") && Pick("Fin") && Picked() == 3 && Perform("closeTab"), "Ctrl+W on three");
  Expect(PageAnswers(stays, false) && PageAnswers(goes, true) && PageAnswers(IdOf("Gill"), true) && In("today", "Barb") && !In("today", "Fin"), "one stays");
  Expect(Do("closeTab", stays) && PageAnswers(stays, true) && !In("today", "Barb"), "and closes later, alone");
  Expect(Perform("reopenClosedTab") && In("today", "Barb") && !In("today", "Fin") && !In("today", "Gill"), "it comes back alone");
  Expect(Perform("reopenClosedTab") && In("today", "Fin") && In("today", "Gill"), "then the others together");
}

void Opening(const std::string& only) {
  const std::pair<const char*, void (*)()> all[] = {{"clears", ClearsLast}, {"routes", RoutesLinks}, {"beside", OpensBesideItsPage}, {"extension", ExtensionsPage}, {"permission", PermissionMoves},
                                                    {"container", SeparatesInContainer}, {"wrap", SpacesWrap}, {"split", ClosesFavoriteSplit}, {"error", ErrorKeepsName}, {"passwords", SitesPasswords},
                                                    {"opened", ShowsOpened}, {"favorite", MovesFavorite}, {"picks", StaysOutOfReopen}};
  for (const auto& [name, check] : all) {
    if (only.empty() || only == name) check();
  }
}
