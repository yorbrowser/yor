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

void Opening(const std::string& only) {
  const std::pair<const char*, void (*)()> all[] = {{"clears", ClearsLast}};
  for (const auto& [name, check] : all) {
    if (only.empty() || only == name) check();
  }
}
