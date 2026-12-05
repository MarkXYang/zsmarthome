# Build
- Host tests of the door core: `make -C devices/garage-door/firmware test`
- Device image (planned, M1b): uses a zen-rtos checkout (`ZENRTOS_DIR`, default `../zen-rtos`) with `make esp8266-wifi`; door glue code needs GPIO + httpd route hooks in zen-rtos (see DESIGN.md §1 gaps).

## M0 bring-up notes
- zen-rtos branch `feature/garage-door` adds `bsp_gpio_*` and shell `gpio <0|2> out0|out1|in`.
- 2026-12-05: the board enumerated as `/dev/ttyUSB2`. ROM sync succeeds but every command (ours and esptool 5.7) fails with ROM error `0x0105` (invalid message), so nothing was flashed. Suspect adapter/power/wiring (relay boards need a stable 5 V and a GPIO0-to-GND jumper for download mode); needs a hardware check.
