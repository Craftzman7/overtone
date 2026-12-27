#pragma once
#include <stddef.h>
#include <stdint.h>

// Starts (or restarts) listening to what this Mac is playing, or stops. Returns at once; macOS
// asks for permission the first time, and until it is given every sample is zero.
void ot_tap_listen(int32_t on);
// Copies the newest unread mono samples into buf, at most cap; returns how many.
uint64_t ot_tap_read(float *buf, size_t cap);
// Samples per second, or 0 while not listening.
float ot_tap_rate(void);
