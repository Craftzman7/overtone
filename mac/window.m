#import <AppKit/AppKit.h>
#include "window.h"

int32_t ot_covered(void) {
    for (NSWindow *w in NSApp.windows)
        if (w.occlusionState & NSWindowOcclusionStateVisible) return 0;
    return 1;
}

static NSString *const MUSIC = @"followMusic";
int32_t ot_recall_music(void) { return [NSUserDefaults.standardUserDefaults boolForKey:MUSIC]; }
void ot_remember_music(int32_t on) { [NSUserDefaults.standardUserDefaults setBool:on != 0 forKey:MUSIC]; }
