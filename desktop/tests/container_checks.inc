// Tab containers (shell_test containers): Move to Container ▸, a space's default one, Settings' page, what is asked, their extensions. A part of shell_test.cc.

const char kPersonal[] = "C0A7A1E5-0000-4000-8000-000000000001", kWork[] = "C0A7A1E5-0000-4000-8000-000000000002";
const std::string kFolder = std::string("\"profile\":\"Container ") + kPersonal + "\"";

bool Contain(const std::string& title, const std::string& id = "", const std::string& more = "") {
  return Send("{\"do\":\"containers\",\"title\":\"" + title + "\"" + (id.empty() ? "" : ",\"id\":\"" + id + "\"") + more + "}");
}

void MoveToContainer() {
  const std::string page = Loaded("Sea", "https://sea.test/"), space = Space();
  Expect(Has("\"containers\":{\"list\":[{\"color\":\"#37ADFF\",\"id\":\"" + std::string(kPersonal) + "\",\"name\":\"Personal\"}") && Has("\"defaultContainer\""), "a space lists Firefox's four");
  Expect(!Has("\"container\":{") && !Has(kFolder), "no tab is in one");
  Expect(Act(page, "moveToContainer", Quoted("url", kPersonal)) && Has("\"container\":{\"color\":\"#37ADFF\"") && Has(kFolder), "a tab moved to one loads in its folder");
  Expect(!Act(page, "moveToContainer", Quoted("url", page)) && !Act(space, "moveToContainer", Quoted("url", kPersonal)), "not in one there isn't");
  Expect(Do("openTab", "", ",\"url\":\"https://sea.test/new\",\"title\":\"New\"") && state.find(kFolder) == state.rfind(kFolder), "a new tab is in none");
  Expect(Act(page, "duplicate") && state.find(kFolder) != state.rfind(kFolder), "its duplicate stays with it");
  Expect(Act(page, "moveToContainer") && Act(page, "newContainer") && Has("\"name\":\"Container 5\"") && Has("\"color\":\"#00C79A\""), "out of it, then in a new one, of a colour none has");
  Expect(Act(space, "header.defaultContainer", Quoted("url", kWork)) && Has("\"usual\":\"" + std::string(kWork) + "\""), "the space's own");
  Expect(Send("{\"do\":\"perform\",\"title\":\"newTab\"}") && Send("{\"do\":\"barQuery\",\"title\":\"fresh.test\"}") && Send("{\"do\":\"barReturn\"}") && Has(std::string("\"profile\":\"Container ") + kWork + "\""), "where Ctrl+T's tabs open");
  Expect(!Act(space, "header.defaultContainer", Quoted("url", page)) && Act(space, "header.defaultContainer") && !Has("\"usual\":\"C0A7"), "none again");
}

// A Little Window opened from a container's tab is in it, and so is the tab its page becomes (LittleWindowController.containerID).
void ContainerLittle() {
  const std::string first = window, page = Loaded("Bay", "https://bay.test/");
  Expect(Act(page, "moveToContainer", Quoted("url", kPersonal)), "a tab in a container");
  Expect(Send("{\"do\":\"openLinkInLittle\",\"id\":\"" + page + "\",\"url\":\"https://small.test/\"}") && NewWindow(false) == 1 && Has("\"little\":{") && Has(kFolder), "its link's Little Window is in it too");
  const std::string little = window;
  Expect(Send("{\"do\":\"little\",\"title\":\"open\"}"), "its page is sent to the space");
  cra_shell_window_closed(little.c_str());
  Turn(first);
  const size_t at = state.find("\"url\":\"https://small.test/\"");
  Expect(at != std::string::npos && state.rfind("\"container\":{\"color\":\"#37ADFF\"", at) != std::string::npos, "and stays in the container");
  const std::string sent = Selected();
  Expect(Says("pageGone", sent, "") && Act(sent, "archive") && Says("pageGone", page, "") && Act(page, "archive") && !Has("bay.test"), "put away");
}

// One for a page from nothing is in its space's default container, as a tab there (Discussion #1749): a link, or an address typed in the card.
void DefaultContainerLittle() {
  const std::string first = window, space = Space(), work = std::string("\"profile\":\"Container ") + kWork + "\"";
  const auto closed = [&] { cra_shell_window_closed(window.c_str()); Turn(first); };
  const auto link = [] { return Send("{\"do\":\"openLinkInLittle\",\"url\":\"https://outside.test/\"}") && NewWindow(false) == 1 && Has("outside.test"); };
  Expect(link() && !Has("\"profile\":\"Container"), "a space with no default container opens it in none");
  closed();
  Expect(Act(space, "header.defaultContainer", Quoted("url", kWork)), "the space's own");
  Expect(link() && Has(work), "a link's Little Window is in it");
  closed();
  Expect(Perform("newLittleWindow") && NewWindow(false) == 1 && Has("\"card\":true") && Send("{\"do\":\"activateWindow\"}"), "a card");
  Expect(Send("{\"do\":\"barQuery\",\"title\":\"typed.test/little\",\"on\":true}") && Send("{\"do\":\"barReturn\"}"), "with an address typed");
  Until([] { return Has("typed.test/little") && Has("\"card\":false"); }, "its page");
  Expect(Has(work), "is in it as well");
  closed();
  Expect(Act(space, "header.defaultContainer"), "none again");
}

void ContainerSettings() {
  Expect(!Contain("add"), "only from Settings");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"containers\"}") && Has("\"add\":\"Add Container to Default\"") && Has("\"title\":\"Turquoise\""), "Settings \u25b8 Containers");
  Expect(Contain("name", kPersonal, ",\"text\":\"Me\"") && Has("\"name\":\"Me\"") && Contain("colour", kPersonal, ",\"text\":\"red\"") && !Contain("colour", kPersonal, ",\"text\":\"beige\""), "a name and a colour");
  orders.clear();
  Expect(Contain("add") && Has("\"name\":\"Container 6\"") && !Contain("add", kPersonal), "one more");
  Until([] { return Ordered("\"do\":\"webFonts\"") && Ordered(std::string("\\\"Container ") + kPersonal + "\\\":\\\"Default\\\""); }, "each container has its profile's fonts (#3311)");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"tabContainersEnabled\",\"url\":\"off\"}") && Has("\"off\":true") && !Has("\"defaultContainer\""), "off, the menus have none");
  Expect(Send("{\"do\":\"setSetting\",\"title\":\"tabContainersEnabled\",\"url\":\"on\"}") && Has("\"defaultContainer\""), "on again");
  Expect(Contain("clear", kPersonal) && !Has("\"settings\":{") && Has("chrome://settings/clearBrowserData") && Has(kFolder), "Clear Data\u2026 is Chromium's page, in the container");
  Expect(Send("{\"do\":\"openSettings\",\"title\":\"containers\"}") && Contain("remove", kPersonal) && !Has(kFolder) && !Contain("remove", kPersonal) && Send("{\"do\":\"closeSettings\"}"), "removed, its tabs are the space's");
}

void ContainerAsks() {
  const std::string link = "{\"do\":\"outsideLink\",\"url\":\"ext+container:name=work&url=https%3A%2F%2Flink.test%2Fa\"}", folder = std::string("\"profile\":\"Container ") + kWork + "\"";
  Expect(Send("{\"do\":\"outsideLink\",\"url\":\"ext+container:name=work&url=file%3A%2F%2F%2Fetc\"}") && Has("This Container Link") && Send("{\"do\":\"dialog\",\"n\":0}") && !Has("/etc"), "a link to a file is refused");
  Expect(Send(link) && Has("Open link.test in \u201cWork\u201d?") && !Has("\"url\":\"https://link.test/a\"") && Send("{\"do\":\"dialog\",\"n\":1}") && !Has("link.test"), "one to a page asks first");
  Expect(Send(link) && Send("{\"do\":\"dialog\",\"n\":0}") && Has("\"url\":\"https://link.test/a\"") && Has(folder), "and opens it there");
  // The space takes another profile: its tabs in Default's containers are asked about, once.
  const std::string here = Space();
  Expect(Send("{\"do\":\"newProfile\",\"title\":\"Office\",\"ids\":[\"" + here + "\"]}") && Has("Containers Belong to a Profile") && Has("to a new space on Default"), "the space on another profile asks about them");
  Expect(Send("{\"do\":\"dialog\",\"n\":0}") && !Has("Containers Belong to a Profile") && Has("\"title\":\"Containers\"") && Has(folder) && Space() == here, "moved, they keep their containers in a space made for them");
  Expect(Send("{\"do\":\"setProfile\",\"id\":\"" + here + "\"}"), "back");
}

void ContainerExtensionsAre() {
  const std::string folder = std::string("Container ") + kWork, anchor(32, 'a'), buoy(32, 'b');
  const auto one = [](const std::string& id, bool on) { return "{\"id\":\"" + id + "\",\"name\":\"" + id.substr(0, 1) + "\",\"version\":\"1\",\"on\":" + (on ? "true" : "false") + ",\"store\":true}"; };
  orders.clear();
  Expect(Send("{\"do\":\"profileSettings\",\"profile\":\"Default\",\"on\":true}") && Lists("listExtensions", "Default", "[" + one(anchor, true) + "]"), "Default has one");
  Expect(Ordered("\"do\":\"shareExtensions\"") && Ordered("\\\"" + folder + "\\\":[\\\"" + anchor + "\\\"]"), "Chromium keeps it in the containers");
  Expect(Send("{\"do\":\"profileSettings\",\"profile\":\"" + folder + "\",\"on\":true}") && Lists("listExtensions", folder, "[]") && Ordered("\"do\":\"addExtension\",\"profile\":\"" + folder + "\",\"text\":\"" + anchor + "\""), "one that loads gets it");
  Expect(Lists("addExtension", folder, "") && Lists("listExtensions", folder, "[" + one(anchor, true) + "," + one(buoy, true) + "]"), "and has it");
  orders.clear();
  Expect(Send("{\"do\":\"extensions\",\"extensions\":[{\"id\":\"" + buoy + "\",\"name\":\"B\",\"options\":false,\"fromWebStore\":true}]}") && Lists("listExtensions", "Default", "[" + one(anchor, false) + "]"), "turned off in Default");
  Expect(!Ordered("\"do\":\"dropExtension\""), "the person's own stays");
  orders.clear();
  Expect(Send("{\"do\":\"extensions\",\"extensions\":[{\"id\":\"mine\",\"name\":\"M\",\"options\":false,\"fromWebStore\":false}]}") &&
         Lists("listExtensions", "Default", "[" + one(anchor, true) + ",{\"id\":\"mine\",\"name\":\"M\",\"version\":\"1\",\"on\":true,\"store\":false,\"folder\":\"/tmp/mine\"}]"), "one run from a folder");
  Expect(Ordered("\"do\":\"loadExtension\",\"profile\":\"" + folder + "\",\"text\":\"/tmp/mine\""), "is run from it in the container too");
}

// A container with no page open for five minutes has its extensions rest (ContainerRest, #3000), in seconds here (CRA_SLEEP_SPEED).
void ContainersRest() {
  const std::string folder = std::string("Container ") + kWork, named = "\"profile\":\"" + folder + "\"";
  const auto says = [&](bool open) {
    Until([] { return !Token("containersLoaded", "").empty(); }, "the engine is asked which containers have a page open");
    Expect(Ordered(folder) && AnswerTo("containersLoaded", "", "{\\\"" + folder + "\\\":" + (open ? "true" : "false") + "}"), "and says it");
  };
  orders.clear();
  for (int i = 0; i < 6; ++i) Settle();
  Expect(!Ordered("containersLoaded"), "none has loaded, none is asked about");
  Expect(Act(Loaded("Dock", "https://dock.test/"), "moveToContainer", Quoted("url", kWork)) && Send("{\"do\":\"profileSettings\"," + named + ",\"on\":true}"), "one loads, for a tab");
  for (int i = 0; i < 8; ++i) {
    says(true);
    orders.clear();
    Settle();
  }
  Expect(!Ordered("restExtensions"), "with a page open its extensions stay");
  says(false);
  Expect(!Ordered("restExtensions"), "and for a while once it has none");
  Until([&] {
    if (!Token("containersLoaded", "").empty()) {
      const std::string text = "{\\\"" + folder + "\\\":false}";
      AnswerTo("containersLoaded", "", text);
    }
    const bool rests = orders.find("\"do\":\"restExtensions\"," + named) != std::string::npos;
    if (!rests) orders.clear();
    return rests;
  }, "then they rest");
}

void Containers() {
  Expect(Send(R"({"do":"paneArea","x":900,"y":700})"), "a window");
  MoveToContainer();
  ContainerLittle();
  DefaultContainerLittle();
  ContainerSettings();
  ContainerAsks();
  ContainerExtensionsAre();
}
