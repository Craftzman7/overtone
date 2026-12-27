#pragma once
#include <stdint.h>

// 1 when none of the app's windows can be seen: covered, minimised or on another space.
// Main thread only.
int32_t ot_covered(void);
// Whether "follow the music" was on last time; 0 if it was never touched. Kept in the app's preferences.
int32_t ot_recall_music(void);
void ot_remember_music(int32_t on);
