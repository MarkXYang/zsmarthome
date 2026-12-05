# Build
- Host tests of the door core: `make -C devices/garage-door/firmware test`
- Device image (planned, M1b): uses a zen-rtos checkout (`ZENRTOS_DIR`, default `../zen-rtos`) with `make esp8266-wifi`; door glue code needs GPIO + httpd route hooks in zen-rtos (see DESIGN.md §1 gaps).
