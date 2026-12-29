#ifndef CSENSORS_H
#define CSENSORS_H

#include <stdbool.h>
#include <stdint.h>

// Read-only access to the AppleSMC user client and to the HID temperature sensors.
// Not thread safe: use each connection from one thread at a time.

typedef enum __attribute__((enum_extensibility(closed))) {
    CSStatusOK = 0,
    CSStatusMissing = 1,      // the SMC answered: no such key
    CSStatusUnreadable = 2,   // the SMC answered with another error; the key may work later
    CSStatusDisconnected = 3, // the kernel call itself failed; reopen the connection
} CSStatus;

typedef struct {
    uint32_t size;
    uint32_t type; // four characters, first one in the highest byte
} CSKeyInfo;

/// Returns 0 when there is no SMC, as in most virtual machines.
uint32_t cs_smc_open(void);
void cs_smc_close(uint32_t connection);
CSStatus cs_smc_key_info(uint32_t connection, uint32_t key, CSKeyInfo *info);
/// `size` must come from cs_smc_key_info and be at most 32. Fills the first `size` bytes.
CSStatus cs_smc_read(uint32_t connection, uint32_t key, uint32_t size, uint8_t bytes[32]);
CSStatus cs_smc_key_at_index(uint32_t connection, uint32_t index, uint32_t *key);

typedef struct CSHIDSensors CSHIDSensors;

/// Lists the temperature services once. Returns NULL on failure. Close with cs_hid_close.
CSHIDSensors *cs_hid_open(void);
void cs_hid_close(CSHIDSensors *sensors);
int32_t cs_hid_count(const CSHIDSensors *sensors);
/// Valid until cs_hid_close. Empty when the service has no name.
const char *cs_hid_name(const CSHIDSensors *sensors, int32_t index);
bool cs_hid_celsius(const CSHIDSensors *sensors, int32_t index, double *celsius);

#endif
