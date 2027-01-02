// The person's keys, in the computer's own store (desktop/shell/Secrets.swift): scripts/test-desktop-secrets.sh. A part of shell_test.cc.

// "session": nothing keeps them; "save", then "again" in a new process.
void Secrets(const std::string& what) {
  using Test = int (*)(const char*, const char*, const char*);
#ifdef _WIN32
  const Test test = reinterpret_cast<Test>(reinterpret_cast<void*>(GetProcAddress(GetModuleHandleA("YorShell.dll"), "cra_shell_test_secret")));
#else
  const Test test = reinterpret_cast<Test>(dlsym(RTLD_DEFAULT, "cra_shell_test_secret"));
#endif
  Expect(test, "a shell made for tests");
  const char *key = "sk-made-up-0123456789-wxyz", *other = "sk-made-up-0123456789-abcd";
  if (what == "session") {
    Expect(test("save", "max.one", key) == 2 && test("read", "max.one", key) == 2, "with no keyring a key is known until Yor quits");
    Expect(test("read", "max.two", key) == 0, "and only that one");
  } else if (what == "save") {
    Expect(test("save", "max.one", other) == 1 && test("save", "max.one", key) == 1 && test("read", "max.one", key) == 1, "the computer keeps it, the newer over the older");
    Expect(test("save", "max.two", other) == 1 && test("read", "max.two", other) == 1 && test("read", "max.one", key) == 1, "each by its name");
  } else {
    Expect(test("read", "max.one", key) == 1 && test("read", "max.two", other) == 1, "there at the next start");
    Expect(test("remove", "max.one", "") == 1 && test("read", "max.one", key) == 0 && test("read", "max.two", other) == 1, "removed alone");
    Expect(test("remove", "max.one", "") == 1, "and again, with nothing there");
  }
  Expect(test("save", "Max One", key) == 0 && test("save", "max.one", "two words") == 0, "nothing by another name, and no text that isn't a key");
}
