// Listens to this Mac's sound output through a Core Audio process tap. Samples stay in a short
// ring in memory and are overwritten as new ones come; what they mean is worked out in Blood.
#import <CoreAudio/AudioHardwareTapping.h>
#import <CoreAudio/CATapDescription.h>
#import <CoreAudio/CoreAudio.h>
#import <Foundation/Foundation.h>
#include <stdatomic.h>
#include "tap.h"

enum { RING = 8192 };
static _Atomic float g_ring[RING];
static _Atomic uint64_t g_head;
static _Atomic float g_rate;
static uint64_t g_tail;  // Only the reader touches this.

// Only `queue()` touches these.
static AudioObjectID g_tap = kAudioObjectUnknown, g_device = kAudioObjectUnknown;
static AudioDeviceIOProcID g_proc;

static dispatch_queue_t queue(void) {
    static dispatch_queue_t q;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("overtone.tap", DISPATCH_QUEUE_SERIAL); });
    return q;
}

// Runs on the audio thread: no locks, no allocation.
static OSStatus take(AudioObjectID device, const AudioTimeStamp *now, const AudioBufferList *in,
                     const AudioTimeStamp *inTime, AudioBufferList *out, const AudioTimeStamp *outTime, void *ctx) {
    if (!in || in->mNumberBuffers == 0) return noErr;
    const AudioBuffer *b = &in->mBuffers[0];
    if (!b->mData || b->mNumberChannels == 0) return noErr;
    const float *samples = b->mData;
    size_t n = b->mDataByteSize / sizeof(float) / b->mNumberChannels;
    uint64_t head = atomic_load_explicit(&g_head, memory_order_relaxed);
    for (size_t i = 0; i < n; i++)
        atomic_store_explicit(&g_ring[(head + i) % RING], samples[i * b->mNumberChannels], memory_order_relaxed);
    atomic_store_explicit(&g_head, head + n, memory_order_release);
    return noErr;
}

static void stop(void) {
    if (g_proc) {
        AudioDeviceStop(g_device, g_proc);
        AudioDeviceDestroyIOProcID(g_device, g_proc);
        g_proc = NULL;
    }
    if (g_device != kAudioObjectUnknown) AudioHardwareDestroyAggregateDevice(g_device);
    if (g_tap != kAudioObjectUnknown) AudioHardwareDestroyProcessTap(g_tap);
    g_device = g_tap = kAudioObjectUnknown;
    atomic_store(&g_rate, 0);
    for (size_t i = 0; i < RING; i++) atomic_store_explicit(&g_ring[i], 0, memory_order_relaxed);
}

static OSStatus start(void) {
    CATapDescription *what = [[CATapDescription alloc] initMonoGlobalTapButExcludeProcesses:@[]];
    what.name = @"Overtone";
    what.privateTap = YES;
    what.muteBehavior = CATapUnmuted;
    OSStatus err = AudioHardwareCreateProcessTap(what, &g_tap);
    if (err) return err;

    AudioStreamBasicDescription format = {0};
    UInt32 size = sizeof format;
    AudioObjectPropertyAddress at = {kAudioTapPropertyFormat, kAudioObjectPropertyScopeGlobal, kAudioObjectPropertyElementMain};
    if ((err = AudioObjectGetPropertyData(g_tap, &at, 0, NULL, &size, &format))) return err;
    if (!(format.mFormatFlags & kAudioFormatFlagIsFloat) || format.mBitsPerChannel != 32) return kAudioHardwareUnsupportedOperationError;

    // The tap alone, with no real device beside it: opening the headphones' microphone would drop
    // the music to call quality.
    NSDictionary *device = @{
        @kAudioAggregateDeviceNameKey: @"Overtone",
        @kAudioAggregateDeviceUIDKey: NSUUID.UUID.UUIDString,
        @kAudioAggregateDeviceIsPrivateKey: @YES,
        @kAudioAggregateDeviceTapListKey: @[@{@kAudioSubTapUIDKey: what.UUID.UUIDString}],
    };
    if ((err = AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)device, &g_device))) return err;
    if ((err = AudioDeviceCreateIOProcID(g_device, take, NULL, &g_proc))) return err;
    atomic_store(&g_rate, (float)format.mSampleRate);
    return AudioDeviceStart(g_device, g_proc);
}

void ot_tap_listen(int32_t on) {
    dispatch_async(queue(), ^{
        stop();
        if (!on) return;
        OSStatus err = start();
        if (!err) return;
        NSLog(@"Overtone cannot listen to this Mac's sound: error %d", (int)err);
        stop();
    });
}

uint64_t ot_tap_read(float *buf, size_t cap) {
    uint64_t head = atomic_load_explicit(&g_head, memory_order_acquire);
    uint64_t n = MIN(head - g_tail, (uint64_t)MIN(cap, (size_t)RING / 2));
    for (uint64_t i = 0; i < n; i++)
        buf[i] = atomic_load_explicit(&g_ring[(head - n + i) % RING], memory_order_relaxed);
    g_tail = head;
    return n;
}

float ot_tap_rate(void) { return atomic_load(&g_rate); }
