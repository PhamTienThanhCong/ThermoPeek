#include "CSensors.h"

#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/hidsystem/IOHIDEventSystemClient.h>
#include <IOKit/hidsystem/IOHIDServiceClient.h>
#include <stdlib.h>
#include <string.h>

// MARK: SMC

// Layout the AppleSMC kernel driver expects. The size check matters more than the unused fields.
typedef struct {
    uint32_t key;
    struct {
        uint8_t major, minor, build, reserved;
        uint16_t release;
    } version;
    struct {
        uint16_t version, length;
        uint32_t cpu, gpu, memory;
    } powerLimit;
    struct {
        uint32_t size, type;
        uint8_t attributes;
    } info;
    uint8_t result, status, command;
    uint32_t index;
    uint8_t bytes[32];
} SMCMessage;
_Static_assert(sizeof(SMCMessage) == 80, "AppleSMC message must be 80 bytes");

enum { kSelector = 2, kReadBytes = 5, kReadKeyAtIndex = 8, kReadKeyInfo = 9, kKeyNotFound = 0x84 };

static CSStatus call(uint32_t connection, const SMCMessage *in, SMCMessage *out) {
    if (connection == 0) return CSStatusDisconnected;
    memset(out, 0, sizeof *out);
    size_t size = sizeof *out;
    if (IOConnectCallStructMethod(connection, kSelector, in, sizeof *in, out, &size) != kIOReturnSuccess)
        return CSStatusDisconnected;
    if (out->result == kKeyNotFound) return CSStatusMissing;
    return out->result == 0 ? CSStatusOK : CSStatusUnreadable;
}

uint32_t cs_smc_open(void) {
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (service == IO_OBJECT_NULL) return 0;
    io_connect_t connection = IO_OBJECT_NULL;
    kern_return_t result = IOServiceOpen(service, mach_task_self(), 0, &connection);
    IOObjectRelease(service);
    return result == kIOReturnSuccess ? connection : 0;
}

void cs_smc_close(uint32_t connection) {
    if (connection != 0) IOServiceClose(connection);
}

CSStatus cs_smc_key_info(uint32_t connection, uint32_t key, CSKeyInfo *info) {
    SMCMessage in = {.key = key, .command = kReadKeyInfo}, out;
    CSStatus status = call(connection, &in, &out);
    if (status == CSStatusOK) *info = (CSKeyInfo){.size = out.info.size, .type = out.info.type};
    return status;
}

CSStatus cs_smc_read(uint32_t connection, uint32_t key, uint32_t size, uint8_t bytes[32]) {
    if (size == 0 || size > 32) return CSStatusUnreadable;
    SMCMessage in = {.key = key, .info.size = size, .command = kReadBytes}, out;
    CSStatus status = call(connection, &in, &out);
    if (status == CSStatusOK) memcpy(bytes, out.bytes, size);
    return status;
}

CSStatus cs_smc_key_at_index(uint32_t connection, uint32_t index, uint32_t *key) {
    SMCMessage in = {.command = kReadKeyAtIndex, .index = index}, out;
    CSStatus status = call(connection, &in, &out);
    if (status == CSStatusOK) *key = out.key;
    return status;
}

// MARK: HID

// Exported by IOKit but not in the public headers. Weak, so that a macOS release without them
// costs us the fallback sensors and not the launch.
typedef struct __IOHIDEvent *IOHIDEventRef;
extern IOHIDEventSystemClientRef IOHIDEventSystemClientCreate(CFAllocatorRef) __attribute__((weak_import));
extern int IOHIDEventSystemClientSetMatching(IOHIDEventSystemClientRef, CFDictionaryRef) __attribute__((weak_import));
extern IOHIDEventRef IOHIDServiceClientCopyEvent(IOHIDServiceClientRef, int64_t type, int32_t options, int64_t timeout)
    __attribute__((weak_import));
extern double IOHIDEventGetFloatValue(IOHIDEventRef, int32_t field) __attribute__((weak_import));

enum { kTemperatureEvent = 15, kTemperatureLevelField = kTemperatureEvent << 16 };

typedef struct { char text[64]; } SensorName;

struct CSHIDSensors {
    IOHIDEventSystemClientRef client;
    CFArrayRef services; // owns the service clients
    SensorName *names;
    int32_t count;
};

static CFDictionaryRef copyTemperatureMatching(void) {
    int32_t page = 0xff00, usage = 5; // Apple vendor page, temperature sensor
    CFNumberRef pageNumber = CFNumberCreate(NULL, kCFNumberSInt32Type, &page);
    CFNumberRef usageNumber = CFNumberCreate(NULL, kCFNumberSInt32Type, &usage);
    const void *keys[] = {CFSTR("PrimaryUsagePage"), CFSTR("PrimaryUsage")};
    const void *values[] = {pageNumber, usageNumber};
    CFDictionaryRef matching = CFDictionaryCreate(
        NULL, keys, values, 2, &kCFTypeDictionaryKeyCallBacks, &kCFTypeDictionaryValueCallBacks);
    CFRelease(pageNumber);
    CFRelease(usageNumber);
    return matching;
}

static IOHIDServiceClientRef serviceAt(const CSHIDSensors *sensors, int32_t index) {
    return (IOHIDServiceClientRef)CFArrayGetValueAtIndex(sensors->services, index);
}

CSHIDSensors *cs_hid_open(void) {
    if (!IOHIDEventSystemClientCreate || !IOHIDEventSystemClientSetMatching || !IOHIDServiceClientCopyEvent
        || !IOHIDEventGetFloatValue)
        return NULL;
    CSHIDSensors *sensors = calloc(1, sizeof *sensors);
    if (!sensors) return NULL;
    sensors->client = IOHIDEventSystemClientCreate(kCFAllocatorDefault);
    if (sensors->client) {
        CFDictionaryRef matching = copyTemperatureMatching();
        IOHIDEventSystemClientSetMatching(sensors->client, matching);
        CFRelease(matching);
        sensors->services = IOHIDEventSystemClientCopyServices(sensors->client);
    }
    if (sensors->services) {
        sensors->count = (int32_t)CFArrayGetCount(sensors->services);
        sensors->names = calloc((size_t)sensors->count + 1, sizeof *sensors->names);
    }
    if (!sensors->names) {
        cs_hid_close(sensors);
        return NULL;
    }
    for (int32_t i = 0; i < sensors->count; i++) {
        CFTypeRef name = IOHIDServiceClientCopyProperty(serviceAt(sensors, i), CFSTR("Product"));
        if (!name) continue;
        if (CFGetTypeID(name) == CFStringGetTypeID()
            && !CFStringGetCString(name, sensors->names[i].text, sizeof sensors->names[i].text, kCFStringEncodingUTF8))
            sensors->names[i].text[0] = '\0';
        CFRelease(name);
    }
    return sensors;
}

void cs_hid_close(CSHIDSensors *sensors) {
    if (!sensors) return;
    if (sensors->services) CFRelease(sensors->services);
    if (sensors->client) CFRelease(sensors->client);
    free(sensors->names);
    free(sensors);
}

int32_t cs_hid_count(const CSHIDSensors *sensors) { return sensors->count; }

const char *cs_hid_name(const CSHIDSensors *sensors, int32_t index) { return sensors->names[index].text; }

bool cs_hid_celsius(const CSHIDSensors *sensors, int32_t index, double *celsius) {
    IOHIDEventRef event = IOHIDServiceClientCopyEvent(serviceAt(sensors, index), kTemperatureEvent, 0, 0);
    if (!event) return false;
    *celsius = IOHIDEventGetFloatValue(event, kTemperatureLevelField);
    CFRelease(event);
    return true;
}
