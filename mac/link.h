#pragma once
#include <stddef.h>
#include <stdint.h>

// Link states, mirrored by `Link` in link.blood.
enum { OT_SEARCHING = 0, OT_BT_OFF = 1, OT_DENIED = 2, OT_CONNECTING = 3, OT_READY = 4 };

// Starts the CoreBluetooth central once and returns a pipe fd that becomes readable on any change.
int32_t ot_start(void);
int32_t ot_state(void);
// Empties the wake pipe. Call before reading state or frames so no wake is lost.
void ot_drain(void);
// Copies the oldest unread notification into buf; returns its length, or 0 when none is left.
uint64_t ot_next(uint8_t *buf, size_t cap);
// Copies the peripheral's UTF-8 name into buf; returns its length.
uint64_t ot_name(uint8_t *buf, size_t cap);
// Queues one frame; returns 1 if the link was ready.
int32_t ot_send(const uint8_t *bytes, size_t len);
