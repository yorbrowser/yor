// scripts/keyboard-stays: a program that isn't in front makes a panel key. macOS leaves the keyboard with the app in front, and
// the panel is key to its own app all the same. Run by scripts/test-keyboard-stays.sh with the library loaded.
#import <AppKit/AppKit.h>

extern int32_t CPSGetKeyFocusProcess(uint64_t *process, uint64_t *own);
#pragma clang diagnostic ignored "-Wdeprecated-declarations"

@interface KeyPanel : NSPanel
@end
@implementation KeyPanel
- (BOOL)canBecomeKeyWindow { return YES; }
@end

static pid_t keyboard(void) {
  uint64_t process = 0, own = 0;
  pid_t pid = 0;
  if (CPSGetKeyFocusProcess(&process, &own) != 0) return 0;
  GetProcessPID((ProcessSerialNumber *)&process, &pid);
  return pid;
}

int main(void) {
  @autoreleasepool {
    [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp finishLaunching];
    NSPanel *panel = [[KeyPanel alloc] initWithContentRect:NSMakeRect(40, 40, 60, 20)
                                                 styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                                   backing:NSBackingStoreBuffered defer:NO];
    void (^settle)(void) = ^{ [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]]; };
    settle();
    if (NSApp.isActive) { puts("The test program came to the front"); return 1; }
    [panel orderBack:nil];
    [panel makeKeyWindow];
    settle();
    BOOL key = panel.isKeyWindow, took = keyboard() == getpid(), passedOn = getenv("DYLD_INSERT_LIBRARIES") != NULL;
    [panel orderOut:nil];
    settle();
    if (!key) puts("The panel isn't key to its own app");
    if (took) puts("The panel took the keyboard from the app in front");
    if (passedOn) puts("The program's own children would load the library too");
    return key && !took && !passedOn ? 0 : 1;
  }
}
