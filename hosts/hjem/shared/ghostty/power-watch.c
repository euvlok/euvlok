#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/ps/IOPSKeys.h>
#include <IOKit/ps/IOPowerSources.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>

extern char **environ;

static const char *sync_bin = NULL;
static int last_on_battery = -1;

static bool query_on_battery(void) {
    CFTypeRef info = IOPSCopyPowerSourcesInfo();
    if (info == NULL) {
        return false;
    }
    CFStringRef type = IOPSGetProvidingPowerSourceType(info);
    bool on_battery = (type != NULL) &&
        (CFStringCompare(type, CFSTR(kIOPSBatteryPowerValue), 0) == kCFCompareEqualTo);
    CFRelease(info);
    return on_battery;
}

static void run_sync(bool on_battery) {
    int state = on_battery ? 1 : 0;
    if (state == last_on_battery) {
        return;
    }
    last_on_battery = state;

    char *argv[] = {
        (char *)sync_bin,
        "sync",
        (char *)(on_battery ? "battery" : "ac"),
        NULL,
    };
    pid_t pid = 0;
    if (posix_spawn(&pid, sync_bin, NULL, NULL, argv, environ) == 0 && pid > 0) {
        int status = 0;
        (void)waitpid(pid, &status, 0);
    }
}

static void on_power_change(void *context) {
    (void)context;
    run_sync(query_on_battery());
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "--query") == 0) {
        puts(query_on_battery() ? "battery" : "ac");
        return 0;
    }
    if (argc != 2 || argv[1][0] == '\0') {
        fprintf(stderr, "usage: %s <sync-bin | --query>\n", argv[0]);
        return 2;
    }
    sync_bin = argv[1];

    // Apply current power state once before blocking in CFRunLoop.
    run_sync(query_on_battery());

    CFRunLoopSourceRef source = IOPSNotificationCreateRunLoopSource(on_power_change, NULL);
    if (source == NULL) {
        fprintf(stderr, "failed to create IOKit power source notification\n");
        return 1;
    }
    CFRunLoopAddSource(CFRunLoopGetCurrent(), source, kCFRunLoopDefaultMode);
    CFRelease(source);

    CFRunLoopRun();
    return 0;
}
