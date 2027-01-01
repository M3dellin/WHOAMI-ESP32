# BLE Deauth component

BLE advertising flood module ("BLE deauth") for the ESP32-WROOM-32, controlled
from the management webserver (`/ble`, `/ble/start`, `/ble/stop`, `/ble/status`).

## What it actually does

BLE has **no deauthentication frame**. Injecting `LL_TERMINATE_IND` into an
existing connection requires sniffing the connection (access address + CRC
init) and raw link-layer TX, which the stock ESP32 controller does not expose.

So, like every other "ESP32 BLE deauth" implementation, this module does the
closest thing the radio allows:

- creates a **new static random address every cycle**;
- stops/starts non-connectable advertising (`ADV_NONCONN_IND`) at a high rate,
  which forces an immediate burst on channels 37, 38 and 39 per cycle;
- keeps the advertising interval at the spec minimum (20 ms) on HIGH/INSANE;
- optionally injects vendor popup payloads:
  - **FLOOD** – random 31-byte payloads
  - **APPLE** – Continuity Proximity Pairing (AirPods popup) + Nearby Action
  - **SAMSUNG** – Easy Setup (Galaxy Watch / Buds popup, company 0x0075)
  - **WINDOWS** – Swift Pair (company 0x0006)
  - **ANDROID** – Fast Pair service data (UUID 0xFE2C, real model IDs)
  - **ALL** – rotates through every preset

Effect: congests the BLE advertising channels, slows or prevents discovery and
pairing around the ESP32 and can trigger pairing popups on nearby phones/PCs.
It **does not reliably drop established BLE connections**.

The pairings-dialog "crash" packet for iOS is intentionally **not** included.

## Intensity levels

| Level | Name   | Cycle (stop/start) | Adv interval | Approx. output |
|-------|--------|--------------------|--------------|----------------|
| 1     | LOW    | 250 ms             | 250 ms       | ~12 PDUs/s     |
| 2     | MEDIUM | 100 ms             | 100 ms       | ~30 PDUs/s     |
| 3     | HIGH   | 40 ms              | 20 ms        | ~150 PDUs/s    |
| 4     | INSANE | 12 ms              | 20 ms        | controller-bound |

## Duration

There is **no time limit**: the flood runs until `ble_deauth_stop()` is called
(the UI **PARAR** button, `POST /ble/stop`) or the ESP32 is reset/powered off.

## Coexistence with Wi-Fi

The ESP32 has a single 2.4 GHz radio shared between Wi-Fi and Bluetooth. The
management AP stays up, but while the flood runs the web UI may become laggy
and the AP range/throughput can drop, especially on INSANE. The webserver only
polls status every ~0.5 s, so the UI keeps working under normal conditions.

## Requirements

- ESP-IDF 4.1 (same as the main project), with Bluetooth enabled — see
  `sdkconfig.defaults` in the project root (`CONFIG_BT_ENABLED=y`,
  `CONFIG_BTDM_CTRL_MODE_BLE_ONLY=y`, `CONFIG_BT_BLUEDROID_ENABLED=y`).
- The Bluetooth stack is initialized **lazily** on the first `/ble/start` call,
  so its RAM is not consumed unless the BLE module is actually used.

## API

See `interface/ble_deauth.h`:
`ble_deauth_start(mode, intensity)` (no duration/timeout),
`ble_deauth_stop()`, `ble_deauth_get_status()`, `ble_deauth_mode_name()`.

## Legal / responsible use

This is a denial-of-service style radio interference module. Use only in a
controlled environment, on devices you own or have written authorization to
test. In Brazil, interfering with radio communications can violate Lei
4.117/1962 (Código Brasileiro de Telecomunicações) and Anatel rules; in other
countries similar telecom/interference laws apply.
