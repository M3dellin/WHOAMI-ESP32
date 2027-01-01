/**
 * @file ble_deauth.h
 * @brief BLE advertising flood ("BLE deauth") module for ESP32-WROOM-32.
 *
 * IMPORTANT — what this module is and what it is NOT:
 * Bluetooth Low Energy has no "deauthentication" frame like 802.11 has.
 * Injecting LL_TERMINATE_IND into an established connection requires sniffing
 * the connection (access address + CRC init) and raw link-layer TX, which the
 * stock ESP32 controller does not expose. So this module implements what in
 * the ESP32 scene is called "BLE deauth": a high-rate, randomized,
 * non-connectable advertising flood on BLE advertising channels 37/38/39,
 * optionally carrying vendor-specific payloads (Apple Continuity, Samsung,
 * Microsoft Swift Pair, Google Fast Pair).
 *
 * It congests the advertising channels, slows/denies discovery and pairing and
 * can pop pairing dialogs on nearby devices. It does NOT reliably drop already
 * established BLE connections.
 *
 * Use only on devices and environments you own or are explicitly authorized to
 * test.
 */

#ifndef BLE_DEAUTH_H
#define BLE_DEAUTH_H

#include <stdint.h>
#include <stdbool.h>
#include "esp_err.h"

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief Payload preset used during the flood.
 */
typedef enum {
    BLE_DEAUTH_MODE_FLOOD = 0,   ///< random 31-byte advertisements, no vendor payload
    BLE_DEAUTH_MODE_APPLE,       ///< Apple Continuity (Proximity Pair + Nearby Action popups)
    BLE_DEAUTH_MODE_SAMSUNG,     ///< Samsung Easy Setup (Galaxy Watch/Buds popup)
    BLE_DEAUTH_MODE_WINDOWS,     ///< Microsoft Swift Pair
    BLE_DEAUTH_MODE_ANDROID,     ///< Google Fast Pair (service data 0xFE2C)
    BLE_DEAUTH_MODE_ALL,         ///< rotates through every preset above
    BLE_DEAUTH_MODE_MAX          ///< sentinel, not a valid mode
} ble_deauth_mode_t;

#define BLE_DEAUTH_INTENSITY_MIN 1  ///< LOW    (~250 ms rotation)
#define BLE_DEAUTH_INTENSITY_MAX 4  ///< INSANE (~12 ms rotation)

/**
 * @brief Snapshot of the module state.
 */
typedef struct {
    bool     running;      ///< true while the flood is active
    uint8_t  mode;         ///< ble_deauth_mode_t
    uint8_t  intensity;    ///< 1..4
    uint8_t  reserved;
    uint32_t adv_cycles;   ///< completed advertising cycles (each cycle = up to 3 PDUs)
    uint32_t elapsed_s;    ///< seconds since the current flood started
    uint32_t free_heap;    ///< free heap in bytes at the time of the call
} ble_deauth_status_t;

/**
 * @brief Human readable name of a mode.
 */
const char *ble_deauth_mode_name(uint8_t mode);

/**
 * @brief Starts (or reconfigures) the BLE advertising flood.
 *
 * The Bluetooth controller + Bluedroid stack are initialized lazily on the
 * first successful call. Safe to call from the webserver task.
 *
 * There is no time limit: the flood runs until ble_deauth_stop() is called
 * (or the ESP32 is reset/powered off).
 *
 * @param mode       payload preset
 * @param intensity  1 (LOW) .. 4 (INSANE); values are clamped
 * @return ESP_OK on success
 */
esp_err_t ble_deauth_start(ble_deauth_mode_t mode, uint8_t intensity);

/**
 * @brief Stops the BLE advertising flood. Safe to call when not running.
 */
esp_err_t ble_deauth_stop(void);

/**
 * @brief Fills @p out with the current module state.
 */
void ble_deauth_get_status(ble_deauth_status_t *out);

#ifdef __cplusplus
}
#endif

#endif /* BLE_DEAUTH_H */
