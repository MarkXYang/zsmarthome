# Testing & Debugging Guide

This guide covers host unit tests, `curl` endpoint tests, automated stress testing, serial shell checks, and how to capture & decode a hardware watchdog (WDT) crash dump.

---

## 1. Host Unit Tests

### Firmware (Zen-C, ASan + UBSan)
```bash
make -C devices/garage-door/firmware test
```
Runs four Zen-C host test suites:
- `test_door.zc` — state machine, relay pulse timing, rate limit, wrap-safe ticks, sensor truth & fault detection.
- `test_garage_http.zc` — Bearer / `?t=` authentication and command parsing.
- `test_debounce.zc` — 3-sample digital input debouncer.
- `test_garage_mqtt.zc` — MQTT topics, case-insensitive command parsing, and Home Assistant cover discovery JSON.

### Android App (JUnit)
```bash
cd apps/android && ./gradlew testDebugUnitTest
```

---

## 2. Manual HTTP Tests with `curl`

Replace `garage.local` with the device IP (e.g. `10.0.0.27`) if your host or phone does not resolve `.local` mDNS names.

```bash
HOST=10.0.0.27
TOKEN='<your_door_token>'

# Check door state (no auth required for read)
curl http://$HOST/api/door

# Check RTOS telemetry (uptime, free heap, stack canary, HTTP/WS counts)
curl http://$HOST/api/status

# Open / Close / Toggle (pass Bearer header and/or ?t=<token>&c=<cmd>)
curl -X POST -H "Authorization: Bearer $TOKEN" "http://$HOST/api/door?t=$TOKEN&c=open"
curl -X POST -H "Authorization: Bearer $TOKEN" "http://$HOST/api/door?t=$TOKEN&c=close"
curl -X POST -H "Authorization: Bearer $TOKEN" "http://$HOST/api/door?t=$TOKEN&c=toggle"

# Verify auth rejects missing/wrong token (expect HTTP 401)
curl -i -X POST "http://$HOST/api/door?c=toggle"
```

### LAN OTA Firmware Update (`curl`)
```bash
curl -X POST --data-binary @devices/garage-door/firmware/build/garage_door_esp8266.bin \
  "http://$HOST/api/ota?apply=1"
```

### Remote Shell over Wi-Fi (`POST /api/shell` / `wifi_shell.py`)
Run any `zensh>` command over Wi-Fi without a USB cable (protected by `door token`):
```bash
# One-shot via curl
curl -X POST -H "Authorization: Bearer $TOKEN" -d "wifi status" "http://$HOST/api/shell?t=$TOKEN"

# Interactive shell with history
python3 devices/garage-door/scripts/wifi_shell.py "$HOST" -t "$TOKEN"
```

---

## 3. Automated Open/Close Stress Test Script

[stress_test.py](../devices/garage-door/scripts/stress_test.py) runs `N` full open+close cycles, verifies each transition (`opening → open` and `closing → closed`), tracks `heap_free` and `stack_ok`, and flags any unexpected WDT reboot (`uptime_ms` drop):

```bash
python3 devices/garage-door/scripts/stress_test.py \
  -n 20 -t '<your_door_token>' --host 10.0.0.27 --wait 3.5
```

Options:
- `-n, --cycles`: number of open+close cycles (default `10`).
- `--host`: hostname or IP (default `garage.local`).
- `--wait`: seconds to wait after each command for travel completion (default `3.5` for the 3 s bench travel time; use `16` when `door travel 15000` is set).

---

## 4. Serial Console (`zensh>`) Diagnostics

Open the serial shell (note: opening `/dev/ttyUSB0` pulses the programmer's auto-reset circuit and reboots the ESP-01S once):

```bash
make -C devices/garage-door/firmware shell PORT=/dev/ttyUSB0
```
*(Exit `miniterm` with `Ctrl+]`.)*

Useful commands:
```text
door status                  # Current JSON state
door open | close | toggle   # Trigger relay pulse
door travel 3000             # Set travel duration in ms (500..60000, saved in ZenKV)
door name                    # Show current mDNS/MQTT device name (default: garage-<mac4>)
door name garage2            # Set custom hostname (garage2.local) & MQTT device ID
door name clear              # Revert to MAC-based default (garage-<mac4>.local)
door sensor                  # Show hall sensor mode (off | gpio2 high | gpio2 low)
door sensor sim closed       # Simulate debounced sensor CLOSED
door sensor sim open         # Simulate debounced sensor OPEN (not closed)
door mqtt                    # Show MQTT broker config & TX/RX status
door mqtt <ip> [port] [u] [p]# Enable MQTT + Home Assistant discovery (saved in ZenKV)
door mqtt off                # Disable MQTT and clear broker from ZenKV
mem                          # Per-task stack high-watermarks + 0xDEADBEEF canary check
ps / uptime                  # Task table, CPU load, and system uptime
wifi [status|mac|init|scan]  # Universal Wi-Fi commands (ESP8266, ESP32-C6, ESP32)
wifi save <ssid> [pass]      # Save Wi-Fi credentials to ZenKV NVS
wifi connect [<ssid> [pass]] # Connect to saved AP (no args) or specified AP
wifi disconnect              # Disconnect from AP
net  (alias: ifconfig)       # IPv4, DHCP, mask, gateway, DNS & packet stats
dns <host> (alias: nslookup) # DNS lookup
ntp [srv] (alias: sntp)      # Sync UTC clock via NTP (ESP8266 & ESP32-C6)
ping <ip|host>               # ICMP echo ping
mdns name <n> (alias: mdns hostname <n>) # Set .local hostname & announce
```

### Reading `wifi status` Lock Telemetry
```text
[wifi] Heap  : 6720 B free (oom=0)
[wifi] Locks : depth=0 max=2 max_us=542 uf=0 spin=1 to=0 nmi_crit=0 ra=0x40100F4C
```
- `oom`: `wifi_heap_malloc()` failures (should be `0`).
- `depth` / `max`: current and peak `vPortEnterCritical()` nesting depth (`depth` must be `0` when idle).
- `max_us` / `ra`: longest masked-interrupt window (µs) and its caller return address.
- `uf`: unmatched `vPortExitCritical()` underflows (should be `0`).
- `spin` / `to`: WDEV register write spin iterations / timeouts (should be `to=0`).
- `nmi_crit`: WDEV NMIs that fired while `s_crit_depth > 0`.

---

## 5. Capturing & Decoding a Watchdog (WDT) Crash Dump

When the ESP8266 hardware watchdog (`~6.5 s`) resets the board, runtime breadcrumbs written into **ESP8266 RTC User Memory (`0x60001200`)** survive the reset. On the next boot (before Wi-Fi starts), `task_door` persists that breadcrumb to **ZenKV Flash (`door.crash`)** and prints it to UART0.

### Step 1 — Fetch the Crash Breadcrumb
Over Wi-Fi (no USB cable needed):
```bash
curl http://10.0.0.27/api/crash
```
Or in `zensh>`:
```text
door crash
door crash clear    # Clear after inspecting
```

Example output:
```json
{
  "present": true,
  "tick": 128737,
  "step": 6,
  "crit_depth": 0,
  "crit_ra": "0x40100EF0",
  "nmi_epc3": "0x40100348",
  "heap": 5968,
  "oom": 0
}
```

Field reference:
- `tick`: RTOS millisecond tick when the last breadcrumb was recorded.
- `step`: last `task_door` phase (`1=loop`, `2=wifi_join`, `3=net_up`, `4=mdns`, `5=gw_ping`, `6=door_tick`), or `0xEE0000XX` if `rtos_sem_wait()` caught a masked-IRQ block (`XX` = Xtensa `PS` register value).
- `crit_depth`: `vPortEnterCritical()` nesting depth at the time of reset.
- `crit_ra`: caller return address of the last `vPortEnterCritical()` (or offending `rtos_sem_wait()` caller when `step = 0xEE0000XX`).
- `nmi_epc3`: exact CPU program counter (`EPC3`) interrupted by the last WDEV NMI — captures where the CPU was spinning even if Level-1 interrupts were masked!
- `heap` / `oom`: free Wi-Fi heap bytes and OOM count right before the reset.

*(If Level-1 interrupts were enabled during the stall, WDT Stage-0 `IRQ #8` also prints `[WDT STAGE0] EPC1=0x... PS=0x... TASK=... TICK=...` on UART0 ~3.2 s before Stage-1 resets the chip.)*

### Step 2 — Resolve Addresses to Functions & Instructions
Use the Xtensa toolchain against the matching `.elf` file:
```bash
ELF=devices/garage-door/firmware/build/garage_door_esp8266.elf
XT=/home/mark/projects/zen-rtos/third_party/xtensa-lx106-elf/bin

# Resolve function name
$XT/xtensa-lx106-elf-addr2line -f -e "$ELF" 0x40100348 0x40100EF0

# Disassemble instructions around the captured PC
$XT/xtensa-lx106-elf-objdump -d --start-address=0x40100320 --stop-address=0x40100370 "$ELF"
```
