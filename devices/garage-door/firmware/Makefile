# Garage Door Opener (ESP8266 ESP-01S & ESP32-C6) Makefile
# - `make test`             : host unit tests (door core, HTTP, debounce, MQTT) in Zen-C
# - `make firmware`         : ESP-01S firmware (.elf + .bin) linked against zen-rtos
# - `make firmware-esp32c6` : ESP32-C6 firmware (.elf + .bin) with dual sensors & RGB LED
# - `make flash`            : flash ESP-01S (PORT=/dev/ttyUSB0)
# - `make flash-esp32c6`    : flash ESP32-C6 (C6_PORT=/dev/ttyACM0)

ZC         ?= zc
ZENRTOS    ?= /home/mark/projects/zen-rtos
PORT       ?= /dev/ttyUSB0
C6_PORT    ?= /dev/ttyACM0
B          := build
CLANG      ?= clang
LLVM_OBJCOPY ?= llvm-objcopy
C6_WIFI_DIR := $(ZENRTOS)/third_party/esp32c6_wifi

XR         := $(ZENRTOS)/third_party/xtensa-lx106-elf/bin/xtensa-lx106-elf-gcc
WIFI_DIR   := $(ZENRTOS)/third_party/esp8266_wifi
ZB         := $(ZENRTOS)/build

CFLAGS_ESP := -mlongcalls -mtext-section-literals -Os -Wall -Wextra -ffreestanding \
              -Wno-unused-parameter -Wno-unused-variable -Wno-unused-function \
              -Wno-incompatible-pointer-types \
              -DRTOS_ARCH_XTENSA_LX106 -DESP8266_IRAM_48K -DZC_FUNC= -DZC_GLOBAL= \
              -I$(ZENRTOS)/kernel/include -I$(ZENRTOS)/bsp/esp8266 -I$(ZENRTOS)/bsp/esp32c6 \
              -I$(ZENRTOS)/net/include -I$(ZENRTOS)/storage/include -I$(ZENRTOS)/ota/include \
              -I$(WIFI_DIR)/include -I$(ZENRTOS)/arch/xtensa/lx106 \
              -fdata-sections -ffunction-sections

LDFLAGS_ESP := -nostdlib \
               -Wl,-T,$(ZENRTOS)/bsp/esp8266/link_wifi.ld \
               -Wl,-T,$(WIFI_DIR)/ld/eagle.rom.addr.v6.ld \
               -Wl,--gc-sections

WIFI_LIBS := -Wl,--start-group \
             $(WIFI_DIR)/lib/libnet80211.a $(WIFI_DIR)/lib/libpp.a $(WIFI_DIR)/lib/libcore.a \
             $(WIFI_DIR)/lib/libphy.a $(WIFI_DIR)/lib/librtc.a $(WIFI_DIR)/lib/libclk.a \
             $(WIFI_DIR)/lib/libhal.a -Wl,--end-group

ZENRTOS_SRCS := \
    $(ZENRTOS)/kernel/rtos.c \
    $(ZENRTOS)/arch/xtensa/lx106/vectors.S \
    $(ZENRTOS)/arch/xtensa/lx106/context.S \
    $(ZENRTOS)/bsp/esp8266/startup.S \
    $(ZENRTOS)/bsp/esp8266/xip_boot.c \
    $(ZENRTOS)/bsp/esp8266/flash_hal.c \
    $(ZENRTOS)/bsp/esp8266/wifi_libc.c \
    $(ZENRTOS)/bsp/esp8266/wifi_osi.c \
    $(ZB)/esp8266_zc.c $(ZB)/esp8266_wifi_heap_zc.c $(ZB)/esp8266_wifi_zc.c \
    $(ZB)/esp32c6_wpa2_crypto_zc.c $(ZB)/esp32c6_wifi_wpa2_zc.c \
    $(ZB)/zen_net_zc.c $(ZB)/net_utils_zc.c $(ZB)/zen_tcp_zc.c \
    $(ZB)/zen_mqtt_zc.c $(ZB)/zen_ws_zc.c $(ZB)/zen_mdns_zc.c $(ZB)/zen_httpd_zc.c \
    $(ZB)/zen_kv_zc.c $(ZB)/zen_fs_zc.c $(ZB)/zen_ota_zc.c $(ZB)/zen_tls_crypto_zc.c

.PHONY: test firmware firmware-esp32c6 flash flash-esp32c6 shell shell-esp32c6 clean

test:
	@mkdir -p $(B)
	$(ZC) transpile --freestanding core/door.zc -o $(B)/door_zc.c
	$(ZC) transpile tests/test_door.zc -o $(B)/test_door_zc.c
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -DZC_FUNC= -DZC_GLOBAL=static -c $(B)/door_zc.c -o $(B)/door.o
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -c $(B)/test_door_zc.c -o $(B)/test_door.o
	gcc -fsanitize=address,undefined $(B)/door.o $(B)/test_door.o -o $(B)/test_door
	./$(B)/test_door
	$(ZC) transpile --freestanding app/garage_http.zc -o $(B)/garage_http_zc.c
	$(ZC) transpile tests/test_garage_http.zc -o $(B)/test_garage_http_zc.c
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -DZC_FUNC= -DZC_GLOBAL=static -c $(B)/garage_http_zc.c -o $(B)/garage_http.o
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -c $(B)/test_garage_http_zc.c -o $(B)/test_garage_http.o
	gcc -fsanitize=address,undefined $(B)/garage_http.o $(B)/test_garage_http.o -o $(B)/test_garage_http
	./$(B)/test_garage_http
	$(ZC) transpile --freestanding core/debounce.zc -o $(B)/debounce_zc.c
	$(ZC) transpile tests/test_debounce.zc -o $(B)/test_debounce_zc.c
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -DZC_FUNC= -DZC_GLOBAL=static -c $(B)/debounce_zc.c -o $(B)/debounce.o
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -c $(B)/test_debounce_zc.c -o $(B)/test_debounce.o
	gcc -fsanitize=address,undefined $(B)/debounce.o $(B)/test_debounce.o -o $(B)/test_debounce
	./$(B)/test_debounce
	$(ZC) transpile --freestanding app/garage_mqtt.zc -o $(B)/garage_mqtt_zc.c
	$(ZC) transpile tests/test_garage_mqtt.zc -o $(B)/test_garage_mqtt_zc.c
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -DZC_FUNC= -DZC_GLOBAL=static -c $(B)/garage_mqtt_zc.c -o $(B)/garage_mqtt.o
	gcc -std=gnu11 -Wall -Wextra -Wno-unused -fsanitize=address,undefined -c $(B)/test_garage_mqtt_zc.c -o $(B)/test_garage_mqtt.o
	gcc -fsanitize=address,undefined $(B)/garage_mqtt.o $(B)/test_garage_mqtt.o -o $(B)/test_garage_mqtt
	./$(B)/test_garage_mqtt

$(B)/web_ui.c: ../web/index.html scripts/embed_html.py
	@mkdir -p $(B)
	python3 scripts/embed_html.py $< $@

firmware: $(B)/garage_door_esp8266.bin $(B)/garage_door_esp8266.elf
	@ls -lh $(B)/garage_door_esp8266.elf $(B)/garage_door_esp8266.bin

$(B)/garage_door_esp8266.elf: $(B)/web_ui.c core/door.zc core/debounce.zc app/garage_http.zc app/garage_mqtt.zc app/led.zc app/main.zc $(ZENRTOS_SRCS)
	@mkdir -p $(B)
	$(ZC) transpile --freestanding core/door.zc -o $(B)/door_zc.c
	$(ZC) transpile --freestanding core/debounce.zc -o $(B)/debounce_zc.c
	$(ZC) transpile --freestanding app/garage_http.zc -o $(B)/garage_http_zc.c
	$(ZC) transpile --freestanding app/garage_mqtt.zc -o $(B)/garage_mqtt_zc.c
	$(ZC) transpile --freestanding app/led.zc -o $(B)/led_zc.c
	$(ZC) transpile --freestanding app/main.zc -I$(ZENRTOS)/kernel/include -o $(B)/main_zc.c
	$(XR) $(CFLAGS_ESP) $(LDFLAGS_ESP) \
	    $(ZENRTOS_SRCS) $(B)/web_ui.c $(B)/door_zc.c $(B)/debounce_zc.c $(B)/garage_http_zc.c $(B)/garage_mqtt_zc.c $(B)/led_zc.c $(B)/main_zc.c \
	    $(WIFI_LIBS) -lgcc -o $@

$(B)/garage_door_esp8266.bin: $(B)/garage_door_esp8266.elf
	python3 $(ZENRTOS)/scripts/esp8266_load.py --image-only $< $@

flash: $(B)/garage_door_esp8266.elf
	python3 $(ZENRTOS)/scripts/esp8266_load.py $(PORT) $<

# ----------------------------------------------------------------------
# ESP32-C6 Target (RISC-V RV32IMAC, Dual Sensors + RGB LED + HTTP/WS/MQTT)
# ----------------------------------------------------------------------
CFLAGS_C6 := --target=riscv32-unknown-elf -march=rv32imac_zicsr_zifencei -mabi=ilp32 \
             -mcmodel=medany -O2 -Wall -Wextra -ffreestanding \
             -Wno-unused-parameter -Wno-unused-variable -Wno-unused-function \
             -Wno-parentheses-equality -Wno-incompatible-pointer-types \
             -DRTOS_ARCH_RISCV -DZC_FUNC= -DZC_GLOBAL= \
             -I$(ZENRTOS)/kernel/include -I$(ZENRTOS)/bsp/esp32c6 \
             -I$(ZENRTOS)/net/include -I$(ZENRTOS)/ble/include \
             -I$(ZENRTOS)/storage/include -I$(ZENRTOS)/ota/include \
             -I$(ZENRTOS)/ieee802154/include -I$(C6_WIFI_DIR)/include \
             -I$(ZENRTOS)/arch/riscv/rv32 \
             -fdata-sections -ffunction-sections

LDFLAGS_C6 := --target=riscv32-unknown-elf -march=rv32imac_zicsr_zifencei -mabi=ilp32 \
              -nostdlib -fuse-ld=lld \
              -Wl,-T,$(ZENRTOS)/bsp/esp32c6/link_wifi.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.api.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.libgcc.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.phy.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.coexist.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.net80211.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.pp.ld \
              -Wl,-T,$(C6_WIFI_DIR)/ld/esp32c6.rom.systimer.ld \
              -Wl,--gc-sections

C6_WIFI_LIBS := -Wl,--start-group \
                $(C6_WIFI_DIR)/lib/libnet80211.a $(C6_WIFI_DIR)/lib/libpp.a \
                $(C6_WIFI_DIR)/lib/libcore.a $(C6_WIFI_DIR)/lib/libcoexist.a \
                $(C6_WIFI_DIR)/lib/libphy.a $(C6_WIFI_DIR)/lib/libbtbb.a \
                $(C6_WIFI_DIR)/lib/libble_app.a -Wl,--end-group

ZENRTOS_C6_SRCS := \
    $(ZENRTOS)/kernel/rtos.c \
    $(ZENRTOS)/arch/riscv/rv32/context.s \
    $(ZENRTOS)/bsp/esp32c6/startup.s \
    $(ZENRTOS)/bsp/esp32c6/wifi_libc.c \
    $(ZENRTOS)/bsp/esp32c6/wifi_osi.c \
    $(ZENRTOS)/bsp/esp32c6/ble_osi.c \
    $(ZENRTOS)/bsp/esp32c6/flash_hal.c \
    $(ZENRTOS)/bsp/esp32c6/zb_hal.c \
    $(ZB)/esp32c6_zc.c $(ZB)/esp32c6_wifi_heap_zc.c $(ZB)/esp32c6_wifi_zc.c \
    $(ZB)/esp32c6_wpa2_crypto_zc.c $(ZB)/esp32c6_wifi_wpa2_zc.c \
    $(ZB)/zen_net_zc.c $(ZB)/net_utils_zc.c $(ZB)/zen_tcp_zc.c $(ZB)/zen_net6_zc.c \
    $(ZB)/zen_mqtt_zc.c $(ZB)/zen_ws_zc.c $(ZB)/zen_mdns_zc.c $(ZB)/zen_httpd_zc.c \
    $(ZB)/zen_tls_crypto_zc.c $(ZB)/zen_tls_zc.c \
    $(ZB)/zen_ble_zc.c $(ZB)/zen_ble_gatt_zc.c $(ZB)/zen_ble_smp_zc.c \
    $(ZB)/zen_kv_zc.c $(ZB)/zen_fs_zc.c $(ZB)/zen_ota_zc.c $(ZB)/zen_154_zc.c

firmware-esp32c6: $(B)/garage_door_esp32c6.bin $(B)/garage_door_esp32c6.elf
	@ls -lh $(B)/garage_door_esp32c6.elf $(B)/garage_door_esp32c6.bin

$(B)/garage_door_esp32c6.elf: $(B)/web_ui.c core/door.zc core/debounce.zc app/garage_http.zc app/garage_mqtt.zc app/led.zc app/main_esp32c6.zc $(ZENRTOS_C6_SRCS)
	@mkdir -p $(B)
	$(ZC) transpile --freestanding core/door.zc -o $(B)/door_zc.c
	$(ZC) transpile --freestanding core/debounce.zc -o $(B)/debounce_zc.c
	$(ZC) transpile --freestanding app/garage_http.zc -o $(B)/garage_http_zc.c
	$(ZC) transpile --freestanding app/garage_mqtt.zc -o $(B)/garage_mqtt_zc.c
	$(ZC) transpile --freestanding app/led.zc -o $(B)/led_zc.c
	$(ZC) transpile --freestanding app/main_esp32c6.zc -I$(ZENRTOS)/kernel/include -o $(B)/main_esp32c6_zc.c
	$(CLANG) $(CFLAGS_C6) $(LDFLAGS_C6) \
	    $(ZENRTOS_C6_SRCS) $(B)/web_ui.c $(B)/door_zc.c $(B)/debounce_zc.c $(B)/garage_http_zc.c $(B)/garage_mqtt_zc.c $(B)/led_zc.c $(B)/main_esp32c6_zc.c \
	    $(C6_WIFI_DIR)/include/phy_init_data.c $(C6_WIFI_LIBS) -o $@

$(B)/garage_door_esp32c6.bin: $(B)/garage_door_esp32c6.elf
	$(LLVM_OBJCOPY) -O binary $< $@

flash-esp32c6: $(B)/garage_door_esp32c6.bin
	python3 $(ZENRTOS)/scripts/esp32c6_load.py $(C6_PORT) $< --raw-flash

shell-esp32c6:
	python3 -m serial.tools.miniterm --dtr 0 --rts 0 --eol CR $(C6_PORT) 115200

shell:
	python3 -m serial.tools.miniterm --dtr 0 --rts 0 --eol CR $(PORT) 115200

clean:
	rm -rf $(B)
