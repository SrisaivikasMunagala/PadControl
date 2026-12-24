#include "MultitouchBridge.h"
#include <dlfcn.h>
#include <stddef.h>

typedef int32_t (*MTContactCallback)(MTDeviceRef, MTTouch *, int32_t, double, int32_t);
typedef CFMutableArrayRef (*MTDeviceCreateListFn)(void);
typedef void (*MTRegisterContactFrameCallbackFn)(MTDeviceRef, MTContactCallback);
typedef void (*MTUnregisterContactFrameCallbackFn)(MTDeviceRef, MTContactCallback);
typedef void (*MTDeviceStartFn)(MTDeviceRef, int32_t);
typedef void (*MTDeviceStopFn)(MTDeviceRef);
typedef bool (*MTDeviceIsRunningFn)(MTDeviceRef);
typedef bool (*MTDeviceIsBuiltInFn)(MTDeviceRef);
typedef int32_t (*MTDeviceGetDeviceIDFn)(MTDeviceRef, uint64_t *);

static void *gFrameworkHandle = NULL;
static MTDeviceCreateListFn gCreateList = NULL;
static MTRegisterContactFrameCallbackFn gRegisterCallback = NULL;
static MTUnregisterContactFrameCallbackFn gUnregisterCallback = NULL;
static MTDeviceStartFn gDeviceStart = NULL;
static MTDeviceStopFn gDeviceStop = NULL;
static MTDeviceIsRunningFn gDeviceIsRunning = NULL;
static MTDeviceIsBuiltInFn gDeviceIsBuiltIn = NULL;
static MTDeviceGetDeviceIDFn gDeviceGetID = NULL;

static MTSwiftFrameHandler gSwiftHandler = NULL;

static int32_t mt_frame_trampoline(MTDeviceRef device,
                                   MTTouch *touches,
                                   int32_t numTouches,
                                   double timestamp,
                                   int32_t frame) {
    if (gSwiftHandler != NULL) {
        gSwiftHandler(device, touches, numTouches, timestamp, frame);
    }
    return 0;
}

bool MTBridgeLoadFramework(void) {
    if (gFrameworkHandle != NULL) {
        return true;
    }

    const char *path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport";
    gFrameworkHandle = dlopen(path, RTLD_LAZY);
    if (gFrameworkHandle == NULL) {
        return false;
    }

    gCreateList = (MTDeviceCreateListFn)dlsym(gFrameworkHandle, "MTDeviceCreateList");
    gRegisterCallback = (MTRegisterContactFrameCallbackFn)dlsym(gFrameworkHandle, "MTRegisterContactFrameCallback");
    gUnregisterCallback = (MTUnregisterContactFrameCallbackFn)dlsym(gFrameworkHandle, "MTUnregisterContactFrameCallback");
    gDeviceStart = (MTDeviceStartFn)dlsym(gFrameworkHandle, "MTDeviceStart");
    gDeviceStop = (MTDeviceStopFn)dlsym(gFrameworkHandle, "MTDeviceStop");
    gDeviceIsRunning = (MTDeviceIsRunningFn)dlsym(gFrameworkHandle, "MTDeviceIsRunning");
    gDeviceIsBuiltIn = (MTDeviceIsBuiltInFn)dlsym(gFrameworkHandle, "MTDeviceIsBuiltIn");
    gDeviceGetID = (MTDeviceGetDeviceIDFn)dlsym(gFrameworkHandle, "MTDeviceGetDeviceID");

    return gCreateList != NULL
        && gRegisterCallback != NULL
        && gDeviceStart != NULL
        && gDeviceStop != NULL;
}

void MTBridgeSetFrameHandler(MTSwiftFrameHandler handler) {
    gSwiftHandler = handler;
}

CFArrayRef MTBridgeCreateDeviceList(void) {
    if (gCreateList == NULL) {
        return NULL;
    }
    return gCreateList();
}

bool MTBridgeRegisterAndStartDevice(MTDeviceRef device) {
    if (device == NULL || gRegisterCallback == NULL || gDeviceStart == NULL) {
        return false;
    }
    gRegisterCallback(device, mt_frame_trampoline);
    gDeviceStart(device, 0);
    return true;
}

void MTBridgeStopAndUnregisterDevice(MTDeviceRef device) {
    if (device == NULL) {
        return;
    }
    if (gUnregisterCallback != NULL) {
        gUnregisterCallback(device, mt_frame_trampoline);
    }
    if (gDeviceStop != NULL) {
        gDeviceStop(device);
    }
}

bool MTBridgeDeviceIsRunning(MTDeviceRef device) {
    if (device == NULL || gDeviceIsRunning == NULL) {
        return false;
    }
    return gDeviceIsRunning(device);
}

bool MTBridgeDeviceIsBuiltIn(MTDeviceRef device) {
    if (device == NULL || gDeviceIsBuiltIn == NULL) {
        return false;
    }
    return gDeviceIsBuiltIn(device);
}

uint64_t MTBridgeDeviceGetID(MTDeviceRef device) {
    if (device == NULL || gDeviceGetID == NULL) {
        return (uint64_t)(uintptr_t)device;
    }
    uint64_t deviceID = 0;
    if (gDeviceGetID(device, &deviceID) == 0) {
        return deviceID;
    }
    return (uint64_t)(uintptr_t)device;
}
