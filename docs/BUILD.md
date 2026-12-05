# Build
- Host tests of the door core: `make -C devices/garage-door/firmware test`
- Device image (planned, M1b): uses a zen-rtos checkout (`ZENRTOS_DIR`, default `../zen-rtos`) with `make esp8266-wifi`; door glue code needs GPIO + httpd route hooks in zen-rtos (see DESIGN.md §1 gaps).

## M0 bring-up notes
- zen-rtos branch `feature/garage-door` adds `bsp_gpio_*` and shell `gpio <0|2> out0|out1|in`.
- 2026-12-05: the board enumerated as `/dev/ttyUSB2`. ROM sync succeeds but every command (ours and esptool 5.7) fails with ROM error `0x0105` (invalid message), so nothing was flashed. Suspect adapter/power/wiring (relay boards need a stable 5 V and a GPIO0-to-GND jumper for download mode); needs a hardware check.

## M0 result (2026-12-05)
- Relay board on `/dev/ttyUSB*` (port number changes on re-plug). `make esp8266-relaytest` (zen-rtos, branch `feature/garage-door`) toggles GPIO0 every 3 s; verified on external power.
- **Polarity: GPIO0 HIGH = relay ON (active-high).** The on-board LED (GPIO2, active-low) is lit when GPIO0 is LOW.
- The earlier garbled shell / ROM errors went away off USB power -> USB 5 V/noise issue, not firmware.
- **Risk:** GPIO0 must be HIGH at boot, and HIGH energizes the relay, so the relay may pulse during reset/power-up until firmware drives it LOW. Must be measured (duration) before wiring to a real opener; mitigations: add a pull-down/transistor stage change, or accept only if the pulse is too short to trigger the opener.
- Contacts (verified): relay red LED on = NO–COM closed; LED off = NC–COM closed. Wire **COM + NO** across the wall-button terminals (idle = open circuit, so a dead/unpowered board never triggers the door).
