#pragma once
#include <stddef.h>
#include <stdint.h>

// What was picked in the menu bar, mirrored by `tray` in main.blood.
enum { OT_TRAY_NONE = 0, OT_TRAY_OPEN = 1, OT_TRAY_QUIT = 2 };

// Main thread only.
// A pipe that becomes readable when something is picked, or -1.
int32_t ot_tray_fd(void);
// The oldest pick not yet read.
int32_t ot_tray_next(void);
// Sets the menu's first line, UTF-8. The first call adds the icon, so the window must be open by then.
void ot_tray_say(const uint8_t *line, size_t len);
// Shows or hides the Dock icon.
void ot_dock(int32_t on);
