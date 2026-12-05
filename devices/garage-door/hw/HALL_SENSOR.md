# M4 Hall / Reed Sensor Wiring (ESP-01S)

ESP-01S exposes `GPIO0` (relay) and `GPIO2` (onboard blue LED). Enabling the hall sensor re-assigns `GPIO2` as a debounced input (`75 ms`, 3 consecutive 25 ms samples) and disables the blue LED.

## Boot-strap Warning (Important!)
On ESP8266, **`GPIO2` must be HIGH at power-on/reset** to boot from SPI Flash.
- If the door is normally **closed**, avoid wiring an active-LOW sensor that holds `GPIO2` LOW while closed — otherwise a power outage while the door is closed will stop the ESP-01S from booting!
- **Recommended wiring (`door sensor gpio2 high`):** use a **normally-open magnetic reed switch** (or active-LOW A3144 + NPN inverter) wired so **closed = HIGH** (pulled up to 3.3 V with 10 kΩ) and **open = LOW**. Then the door's normal closed resting state keeps `GPIO2` HIGH at boot.
- **Alternative (`door sensor gpio2 low`):** active-LOW A3144 (`VCC=3.3V`, `GND`, `OUT → GPIO2` with 10 kΩ pull-up to 3.3 V) — safe when the magnet is only present in the less common state or when moving to ESP32.

## Shell Configuration (`zensh>`)
- `door sensor gpio2 high` — enable on GPIO2 (HIGH = closed), saved in ZenKV
- `door sensor gpio2 low` — enable on GPIO2 (LOW = closed), saved in ZenKV
- `door sensor off` — disable sensor and restore blue LED status on GPIO2
- `door sensor sim closed` / `door sensor sim open` — bench-test sensor truth, wall-button open detection, and `fault` timeout without wiring hardware yet
