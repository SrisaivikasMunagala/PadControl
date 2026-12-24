#ifndef MultitouchBridge_h
#define MultitouchBridge_h

#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct {
    float x;
    float y;
} MTPoint;

typedef struct {
    MTPoint position;
    MTPoint velocity;
} MTVector;

typedef enum {
    MTStateNotTouching = 0,
    MTStateStarting = 1,
    MTStateHovering = 2,
    MTStateMakeContact = 3,
    MTStateTouching = 4,
    MTStateBreakContact = 5,
    MTStateLingerInRange = 6,
    MTStateOutOfRange = 7
} MTState;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t identifier;
    MTState state;
    int32_t unknown1;
    int32_t unknown2;
    MTVector normalizedVector;
    float size;
    int32_t unknown3;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absoluteVector;
    int32_t unknown4[2];
    float density;
} MTTouch;

typedef void *MTDeviceRef;

typedef void (*MTSwiftFrameHandler)(MTDeviceRef device,
                                    const MTTouch *touches,
                                    int32_t numTouches,
                                    double timestamp,
                                    int32_t frame);

bool MTBridgeLoadFramework(void);
void MTBridgeSetFrameHandler(MTSwiftFrameHandler handler);
CFArrayRef MTBridgeCreateDeviceList(void);
bool MTBridgeRegisterAndStartDevice(MTDeviceRef device);
void MTBridgeStopAndUnregisterDevice(MTDeviceRef device);
bool MTBridgeDeviceIsRunning(MTDeviceRef device);
bool MTBridgeDeviceIsBuiltIn(MTDeviceRef device);
uint64_t MTBridgeDeviceGetID(MTDeviceRef device);

#ifdef __cplusplus
}
#endif

#endif /* MultitouchBridge_h */
