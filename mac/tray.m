// The menu bar icon. It also takes over quitting and reopening: the window library reports Cmd+Q
// and log out as if the window had been closed, and closing only hides it.
#import <AppKit/AppKit.h>
#include <fcntl.h>
#include <unistd.h>
#include "tray.h"

static int g_pipe[2] = {-1, -1};
static NSStatusItem *g_item;
static NSMenuItem *g_line;

static void pick(uint8_t what) { (void)!write(g_pipe[1], &what, 1); }

@interface OTTray : NSObject
@end

@implementation OTTray
- (void)open:(id)sender { pick(OT_TRAY_OPEN); }
- (void)quit:(id)sender { pick(OT_TRAY_QUIT); }
- (void)reopened:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply { pick(OT_TRAY_OPEN); }
- (void)quitted:(NSAppleEventDescriptor *)event reply:(NSAppleEventDescriptor *)reply { pick(OT_TRAY_QUIT); }
@end

static OTTray *g_tray;

int32_t ot_tray_fd(void) {
    if (g_pipe[0] < 0 && pipe(g_pipe) == 0) {
        fcntl(g_pipe[0], F_SETFL, O_NONBLOCK);
        fcntl(g_pipe[1], F_SETFL, O_NONBLOCK);
    }
    return g_pipe[0];
}

int32_t ot_tray_next(void) {
    uint8_t what = OT_TRAY_NONE;
    return read(g_pipe[0], &what, 1) == 1 ? what : OT_TRAY_NONE;
}

static void add(void) {
    g_tray = [OTTray new];
    NSMenu *menu = [NSMenu new];
    g_line = [menu addItemWithTitle:@"" action:nil keyEquivalent:@""];
    [menu addItem:NSMenuItem.separatorItem];
    [menu addItemWithTitle:@"Open Overtone" action:@selector(open:) keyEquivalent:@""].target = g_tray;
    [menu addItemWithTitle:@"Quit Overtone" action:@selector(quit:) keyEquivalent:@""].target = g_tray;
    g_item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    g_item.button.image = [NSImage imageWithSystemSymbolName:@"headphones" accessibilityDescription:@"Overtone"];
    g_item.menu = menu;

    for (NSMenuItem *top in NSApp.mainMenu.itemArray)
        for (NSMenuItem *item in top.submenu.itemArray)
            if (item.action == NSSelectorFromString(@"cmdQuit:")) {
                item.target = g_tray;
                item.action = @selector(quit:);
            }
    NSAppleEventManager *events = NSAppleEventManager.sharedAppleEventManager;
    [events setEventHandler:g_tray andSelector:@selector(quitted:reply:) forEventClass:kCoreEventClass andEventID:kAEQuitApplication];
    [events setEventHandler:g_tray andSelector:@selector(reopened:reply:) forEventClass:kCoreEventClass andEventID:kAEReopenApplication];
}

void ot_tray_say(const uint8_t *line, size_t len) {
    if (!g_item) add();
    g_line.title = [[NSString alloc] initWithBytes:line length:len encoding:NSUTF8StringEncoding] ?: @"";
}

void ot_dock(int32_t on) {
    [NSApp setActivationPolicy:on ? NSApplicationActivationPolicyRegular : NSApplicationActivationPolicyAccessory];
}
