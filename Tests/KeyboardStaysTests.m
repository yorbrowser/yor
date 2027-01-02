// scripts/keyboard-stays: a program that isn't in front makes a panel key. macOS leaves the keyboard with the app in front, and
// the panel is key to its own app all the same. Nor does the program come to the front as AppKit would have it at launch. Run by scripts/test-keyboard-stays.sh with the library loaded.
#import <AppKit/AppKit.h>
#import <dlfcn.h>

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

int main(int count, const char **arguments) {
  @autoreleasepool {
    [NSApplication.sharedApplication setActivationPolicy:NSApplicationActivationPolicyRegular];
    // AppKit asks another way when a window is open already, as Cra's sometimes is, and for what it takes an argument to open.
    NSWindow *window = nil;
    if (count > 1 && strcmp(arguments[1], "window") == 0) {
      window = [[NSWindow alloc] initWithContentRect:NSMakeRect(40, 40, 120, 60) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
      window.releasedWhenClosed = NO;
      [window orderBack:nil];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC / 2), dispatch_get_main_queue(), ^{
      [NSApp stop:nil];
      [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0
                                      windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
    });
    [NSApp run];
    int *launches = dlsym(RTLD_DEFAULT, "keyboard_stays_launches");
    if (!launches || *launches < 1) { puts("AppKit's request to come forward at launch went through"); return 1; }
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
