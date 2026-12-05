# Garage Door Opener (ESP8266 ESP-01S) Makefile
# - `make test`     : host unit tests (door core + HTTP auth/parser) in Zen-C
# - `make firmware` : ESP-01S firmware (.elf + .bin) linked against zen-rtos
# - `make flash`    : flash to ESP-01S

ZC         ?= zc
ZENRTOS    ?= /home/mark/projects/zen-rtos
PORT       ?= /dev/ttyUSB0
B          := build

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

.PHONY: test firmware flash shell clean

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

shell:
	python3 -m serial.tools.miniterm --dtr 0 --rts 0 --eol CR $(PORT) 115200

clean:
	rm -rf $(B)
