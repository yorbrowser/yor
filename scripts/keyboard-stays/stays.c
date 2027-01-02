// stays.dylib, loaded by scripts/scenario.sh into every copy of Cra that runs behind other apps: macOS never gives that copy
// the keyboard. A panel that opens without bringing its app forward (the command bar, a Little Window, a menu) asks macOS for the
// keys of the app in front, and gets them even behind every window: what a person types there, or a screen scenario running
// meanwhile, lands in the test copy. AppKit hears here that it got them, so the panel is key to Cra as always.
//
// Nor does the copy come to the front as it starts. AppKit asks for that at every launch, as it handles the event that
// opens the app (_handleAEOpenEvent:) or what it was started with (finishLaunching), and macOS says yes when the app in front
// is the one the copy was started from, such as VS Code. On 2 Jan 2027 a copy was in front for a second that way, and its
// window then read as inactive in floating-sidebar-swipe-ground. What Cra or a scenario asks for later goes through.
#include <dlfcn.h>
#include <execinfo.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

extern int32_t CPSStealKeyFocusReturningID(uint32_t connection, uint32_t options, uint32_t *given);
extern int32_t CPSReleaseKeyFocusWithID(uint32_t given);
extern int32_t SLSSetFrontProcessWithInfo(uint64_t, uint64_t, uint64_t, uint64_t, uint64_t, uint64_t);

// How many requests of a launch were left unanswered, for Tests/KeyboardStaysTests.m.
__attribute__((visibility("default"))) int keyboard_stays_launches;

static int32_t keep(uint32_t connection, uint32_t options, uint32_t *given) {
  (void)connection, (void)options;
  if (given) *given = 1;
  return 0;
}

static int32_t give_back(uint32_t given) {
  (void)given;
  return 0;
}

static int is_the_launch(void) {
  void *callers[32];
  int count = backtrace(callers, 32);
  for (int i = 0; i < count; i++) {
    Dl_info caller;
    if (dladdr(callers[i], &caller) && caller.dli_sname && (strstr(caller.dli_sname, "_handleAEOpenEvent") || strstr(caller.dli_sname, " finishLaunching]"))) return 1;
  }
  return 0;
}

static int32_t come_forward(uint64_t a, uint64_t b, uint64_t c, uint64_t d, uint64_t e, uint64_t f) {
  if (!is_the_launch()) return SLSSetFrontProcessWithInfo(a, b, c, d, e, f);
  keyboard_stays_launches++;
  return 0;
}

// The engine's helpers start without it: they run sandboxed and take no keys.
__attribute__((constructor)) static void only_this_process(void) { unsetenv("DYLD_INSERT_LIBRARIES"); }

__attribute__((used, section("__DATA,__interpose"))) static const struct {
  const void *with, *what;
} hooks[] = {{(const void *)keep, (const void *)CPSStealKeyFocusReturningID},
             {(const void *)give_back, (const void *)CPSReleaseKeyFocusWithID},
             {(const void *)come_forward, (const void *)SLSSetFrontProcessWithInfo}};
