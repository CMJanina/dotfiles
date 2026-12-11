#include <ApplicationServices/ApplicationServices.h>
#include <stdio.h>

static CGEventRef tapCallback(CGEventTapProxy proxy,
                              CGEventType type, CGEventRef event, void *userInfo) {
    if (type == kCGEventScrollWheel &&
        CGEventGetIntegerValueField(event, kCGScrollWheelEventIsContinuous) == 0) {
        int64_t delta = CGEventGetIntegerValueField(event, kCGScrollWheelEventPointDeltaAxis1);
        CGEventSetIntegerValueField(event, kCGScrollWheelEventDeltaAxis1, 3 * ((delta > 0) - (delta < 0)));
    }
    return event;
}

int main(void) {
    CFMachPortRef tap = CGEventTapCreate(
        kCGSessionEventTap, kCGHeadInsertEventTap, kCGEventTapOptionDefault,
        CGEventMaskBit(kCGEventScrollWheel), tapCallback, NULL
    );
    if (!tap) {
        fputs("discretescroll: could not create event tap. Check Accessibility permissions.\n", stderr);
        return 1;
    }

    CFRunLoopSourceRef source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0);
    if (!source) {
        CFRelease(tap);
        fputs("discretescroll: could not create run loop source.\n", stderr);
        return 1;
    }

    CFRunLoopAddSource(CFRunLoopGetCurrent(), source, kCFRunLoopDefaultMode);
    CFRunLoopRun();
    CFRelease(source);
    CFRelease(tap);
    return 0;
}
