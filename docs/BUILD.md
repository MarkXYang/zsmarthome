# Build
- Host tests (door core + HTTP auth/parser, Zen-C): `make -C devices/garage-door/firmware test`
- Device firmware (ESP8266 ESP-01S, Zen-C on zen-rtos):
  1. Ensure `zen-rtos` (`feature/garage-door` branch) is built once: `make -C ../zen-rtos esp8266-wifi`
  2. Build garage door firmware: `make -C devices/garage-door/firmware firmware`
  3. Flash to ESP-01S: `make -C devices/garage-door/firmware flash PORT=/dev/ttyUSB0`
- First-time provisioning over serial shell (`zensh>` at 115200):
  - `wifi save <ssid> <pass>` then `wifi join` (auto-joins on future boots)
  - `door token <secret>` (optional bearer token for `POST /api/door` and `/ws?t=<secret>`)
  - `door status` / `door toggle` / `door set open|closed|unknown`

## M0 bring-up notes
- zen-rtos branch `feature/garage-door` adds `bsp_gpio_*` and shell `gpio <0|2> out0|out1|in`.
- 2026-12-05: the board enumerated as `/dev/ttyUSB2`. ROM sync succeeds but every command (ours and esptool 5.7) fails with ROM error `0x0105` (invalid message), so nothing was flashed. Suspect adapter/power/wiring (relay boards need a stable 5 V and a GPIO0-to-GND jumper for download mode); needs a hardware check.

## M0 result (2026-12-05)
- Relay board on `/dev/ttyUSB*` (port number changes on re-plug). `make esp8266-relaytest` (zen-rtos, branch `feature/garage-door`) toggles GPIO0 every 3 s; verified on external power.
- **Polarity: GPIO0 HIGH = relay ON (active-high).** The on-board LED (GPIO2, active-low) is lit when GPIO0 is LOW.
- The earlier garbled shell / ROM errors went away off USB power -> USB 5 V/noise issue, not firmware.
- **Risk:** GPIO0 must be HIGH at boot, and HIGH energizes the relay, so the relay may pulse during reset/power-up until firmware drives it LOW. Must be measured (duration) before wiring to a real opener; mitigations: add a pull-down/transistor stage change, or accept only if the pulse is too short to trigger the opener.
- Contacts (verified): relay red LED on = NO–COM closed; LED off = NC–COM closed. Wire **COM + NO** across the wall-button terminals (idle = open circuit, so a dead/unpowered board never triggers the door).

## Onboard Blue LED Status (GPIO2, active-LOW)
Single-color blue LED (cannot change color in software), driven by `app/led.zc`:
- **Power on / idle (no Wi-Fi saved):** slow 0.5 Hz blink (1000 ms ON / 1000 ms OFF)
- **Wi-Fi connecting:** fast 5 Hz blink (100 ms ON / 100 ms OFF)
- **Wi-Fi connected (IP bound):** solid ON
- **Wi-Fi connect failed (between retries):** double-blink (2x 100 ms ON/100 ms OFF, then 700 ms OFF)
