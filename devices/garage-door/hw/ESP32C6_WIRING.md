# ESP32-C6 Garage Door Wiring & Bring-Up Guide

The ESP32-C6 port (`app/main_esp32c6.zc`) runs the same Zen-C door controller, Web UI, REST/WebSocket API, mDNS, and MQTT + Home Assistant auto-discovery as the ESP-01S build, while taking advantage of the ESP32-C6's **512 KB SRAM**, **RISC-V 160 MHz core**, **built-in USB-Serial/JTAG**, **WS2812B RGB status LED**, and extra GPIOs for **dual open + closed limit sensors**.

## Pinout (Waveshare ESP32-C6-Pico)

| Function | GPIO | Polarity / Notes |
|---|---|---|
| Relay control | `GPIO2` | Active-HIGH (`HIGH` = relay ON, glitch-free `LOW` on boot); wire relay `COM + NO` across wall button |
| Closed limit sensor (Hall / Reed) | `GPIO3` | Internal pull-up enabled; wire NO reed/Hall switch between `GPIO3` and `GND` (active-LOW) |
| Open limit sensor (Hall / Reed) | `GPIO4` | Internal pull-up enabled; wire NO reed/Hall switch between `GPIO4` and `GND` (active-LOW) |
| Status RGB LED (WS2812B) | `GPIO8` | Onboard NeoPixel — same Wi-Fi patterns as ESP-01S (`app/led.zc`): slow blue blink = idle, fast blue blink = connecting, solid green = connected, red double-blink = failed |
| Console / Flashing | USB-C | Built-in USB-Serial/JTAG (`/dev/ttyACM0`) |

> None of `GPIO2`, `GPIO3`, or `GPIO4` are boot-strapping or USB-JTAG pins, so sensors can safely stay LOW at power-on without affecting boot.

## Dual-Sensor Behavior

Enable dual sensors in the serial shell:
```text
door sensor low     # Active-LOW (reed/Hall closes to GND, recommended)
door sensor high    # Active-HIGH
door sensor off     # Disable sensors (reverts to timed assumed state)
```

Bench simulation without hardware switches:
```text
door sensor sim closed
door sensor sim mid
door sensor sim open
```

Fault detection:
- **Both switches active simultaneously** → immediate `fault` state (shorted/stuck switch).
- **Opening or closing exceeds `door travel <ms>`** without reaching the target switch → `fault` state.

## Build & Flash

```bash
# 1. Build zen-rtos ESP32-C6 Wi-Fi base once
make -C ../zen-rtos esp32c6-wifi

# 2. Build & flash ESP32-C6 garage door firmware
make -C devices/garage-door/firmware firmware-esp32c6
make -C devices/garage-door/firmware flash-esp32c6 C6_PORT=/dev/ttyACM0

# 3. Open USB-Serial shell and provision Wi-Fi + optional name/token/MQTT
make -C devices/garage-door/firmware shell-esp32c6 C6_PORT=/dev/ttyACM0
# Inside zensh>:
#   wifi save <ssid> <password>
#   wifi connect
#   door name garage-c6
#   door token <your_secret>
#   door sensor low
#   door mqtt <broker_ip>
```
