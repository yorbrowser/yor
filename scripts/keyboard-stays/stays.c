// stays.dylib, loaded by scripts/scenario.sh into every copy of Cra that runs behind other apps: macOS never gives that copy
// the keyboard. A panel that opens without bringing its app forward (the command bar, a Little Window, a menu) asks macOS for the
// keys of the app in front, and gets them even behind every window: what a person types there, or a screen scenario running
// meanwhile, lands in the test copy. AppKit hears here that it got them, so the panel is key to Cra as always.
#include <stdint.h>
#include <stdlib.h>

extern int32_t CPSStealKeyFocusReturningID(uint32_t connection, uint32_t options, uint32_t *given);
extern int32_t CPSReleaseKeyFocusWithID(uint32_t given);

static int32_t keep(uint32_t connection, uint32_t options, uint32_t *given) {
  (void)connection, (void)options;
  if (given) *given = 1;
  return 0;
}

static int32_t give_back(uint32_t given) {
  (void)given;
  return 0;
}

// The engine's helpers start without it: they run sandboxed and take no keys.
__attribute__((constructor)) static void only_this_process(void) { unsetenv("DYLD_INSERT_LIBRARIES"); }

__attribute__((used, section("__DATA,__interpose"))) static const struct {
  const void *with, *what;
} hooks[] = {{(const void *)keep, (const void *)CPSStealKeyFocusReturningID},
             {(const void *)give_back, (const void *)CPSReleaseKeyFocusWithID}};
