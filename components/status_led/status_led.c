/**
 * @file status_led.c
 * @brief Drives the onboard blue LED (GPIO2 by default) while an attack/flood runs.
 *
 * Default: GPIO2, active high (3.3 V turns the LED on) - the standard onboard
 * blue LED of ESP32-WROOM-32 DevKit boards. If your board wires the LED
 * differently, change STATUS_LED_GPIO / STATUS_LED_ACTIVE_LEVEL below.
 */
#include "status_led.h"

#include "driver/gpio.h"
#include "freertos/FreeRTOS.h"

#ifndef STATUS_LED_GPIO
#define STATUS_LED_GPIO 2
#endif

/* 1 = active high (GPIO high turns LED on), 0 = active low */
#ifndef STATUS_LED_ACTIVE_LEVEL
#define STATUS_LED_ACTIVE_LEVEL 1
#endif

static portMUX_TYPE s_led_mux = portMUX_INITIALIZER_UNLOCKED;
static bool s_inited = false;
static bool s_wifi_running = false;
static bool s_ble_running = false;

static void led_apply_locked(void) {
    bool on = s_wifi_running || s_ble_running;
    gpio_set_level(STATUS_LED_GPIO, on ? STATUS_LED_ACTIVE_LEVEL : !STATUS_LED_ACTIVE_LEVEL);
}

void status_led_init(void) {
    gpio_config_t io_conf = {
        .pin_bit_mask = (1ULL << STATUS_LED_GPIO),
        .mode = GPIO_MODE_OUTPUT,
        .pull_up_en = GPIO_PULLUP_DISABLE,
        .pull_down_en = GPIO_PULLDOWN_DISABLE,
        .intr_type = GPIO_INTR_DISABLE,
    };
    gpio_config(&io_conf);

    portENTER_CRITICAL(&s_led_mux);
    s_inited = true;
    s_wifi_running = false;
    s_ble_running = false;
    led_apply_locked(); /* start OFF */
    portEXIT_CRITICAL(&s_led_mux);
}

void status_led_set_wifi(bool running) {
    portENTER_CRITICAL(&s_led_mux);
    s_wifi_running = running;
    if (s_inited) {
        led_apply_locked();
    }
    portEXIT_CRITICAL(&s_led_mux);
}

void status_led_set_ble(bool running) {
    portENTER_CRITICAL(&s_led_mux);
    s_ble_running = running;
    if (s_inited) {
        led_apply_locked();
    }
    portEXIT_CRITICAL(&s_led_mux);
}
