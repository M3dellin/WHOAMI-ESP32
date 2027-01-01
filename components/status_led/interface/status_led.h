/**
 * @file status_led.h
 * @brief Onboard blue status LED: ON while a Wi-Fi attack or BLE flood is running.
 */
#pragma once

#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/**
 * @brief Configure the LED GPIO (off initially). Call once at startup.
 */
void status_led_init(void);

/**
 * @brief Mark the Wi-Fi module as running / idle.
 * The LED is ON while either Wi-Fi or BLE is active.
 */
void status_led_set_wifi(bool running);

/**
 * @brief Mark the BLE module as running / idle.
 * The LED is ON while either Wi-Fi or BLE is active.
 */
void status_led_set_ble(bool running);

#ifdef __cplusplus
}
#endif
