# zsmarthome – Design & Plan (v0.1 draft)

Scope of this document: overall smarthome architecture + first product, **Garage Door Opener (GDO)** on ESP-01S.

## 1. Findings from zen-rtos (`/home/mark/projects/zen-rtos`)

Source: `docs/PORTING_PLAN_ESP8266_ESP01S.md`, `docs/TEST_GUIDE_ESP8266_ESP01S.md`, `net/`, `bsp/esp8266/`.

| Capability | State on ESP-01S | Use for GDO |
|---|---|---|
| Kernel, tasks, shell (`zensh>`) | Verified on HW | Control/sensor tasks |
| Wi-Fi STA, WPA2-PSK, DHCP, DNS, SNTP | Verified on HW (`make esp8266-wifi`) | Connectivity |
| `ZenHTTPD` (`/api/status`, `/api/led`, `/ws` server, `POST /api/ota`) | Built, host-tested; HW checklist in test guide | **Web UI + REST + WebSocket – already there** |
| `ZenMQTT` client, `ZenMDNS`, `ZenWS` client | Built | Optional HA integration, `garage.local` |
| `ZenKV` / `ZenFS` / `ZenOTA` (A/B slots) | Verified (KV/FS) | Config (Wi-Fi, token), OTA updates |
| TLS (`zen_tls*.zc`) | Exists, not sized for 80 KB DRAM | Not in v1 |

Constraints: 80 KB DRAM (~9 KB heap free after Wi-Fi connect!), 32 KB IRAM, code XIP from flash, 3 TCP sockets, HTTPD 512 B RX/TX buffers, 1 MB flash (A 512K / B 256K / FS 128K / KV 128K).
**Memory is the main design driver**: tiny HTML, no TLS, one or two simultaneous clients.

Gap list (work in zen-rtos, small):
1. GPIO output/input API in `bsp/esp8266` (only GPIO2 LED helper exists; registers are defined, so this is a thin generalisation).
2. `ZenHTTPD` has a hard-coded dashboard and `/api/led`; needs pluggable route/handler hooks (`/api/door`, `/api/door/toggle`) and a WS broadcast hook for status push.
3. Auth check hook (token header / query) in httpd.

**Language policy:** all embedded code (door logic, drivers, glue, tests) is written in Zen-C (`.zc`), transpiled with `zc --freestanding`. Plain C/asm only where zen-rtos already requires it (kernel, vectors, Wi-Fi blob adapters) or via `raw {}` blocks for static buffers. Web UI is HTML/JS; host tooling may use Goose.

## 2. Hardware

ESP-01S relay module (ESP8266 + 1 relay). Usable pins: GPIO0, GPIO2, GPIO1 (TX), GPIO3 (RX).
- **Relay: GPIO0** on the common LC-Technology ESP-01S relay board (verify polarity on your board, board versions differ: active-low vs. high). GPIO0 is a boot strap pin, so the relay can click at boot/flash; the firmware must set the safe level as early as possible. Reset-while-closing must never leave the relay latched.
- Relay is wired **in parallel with the wall push-button** (dry contact). Behaviour is momentary: **pulse 300–500 ms**, never hold. Most openers have a single toggle button; "open" and "close" are the same pulse, so the firmware must decide by state.
- **Hall sensor (stage 2):** only GPIO2 (boot strap, must be HIGH at boot; LED is on it) or GPIO3 (RX, loses UART0 shell) remain. Recommended: **GPIO2 with external pull-up, disable the LED use**, open-collector/latching hall (e.g. A3144 + pull-up). A single magnet/sensor gives only "closed / not closed". Two sensors (closed + open) would need an I2C/GPIO expander or move to ESP32 – see §7.
- Power: 5 V USB supply, tight on Wi-Fi TX peaks (docs cap TX power at 20 dBm for LDO stability). Keep short cables and a decoupling capacitor.

## 3. Communication technology comparison

| Option | Fit for ESP8266 GDO | Verdict |
|---|---|---|
| **HTTP REST + WebSocket (device-hosted)** | Already in zen-rtos; no broker; browser/phone talk to device directly; push status via WS; ~1 KB RAM/connection | **v1 choice** |
| **MQTT** | Client exists; needs broker (Mosquitto/Home Assistant); best for many devices, retained state, LWT "offline"; decouples apps from device; enables remote access via broker | **v2 – add alongside, same firmware, as the multi-device backbone** |
| Zigbee / Thread | Needs 802.15.4 radio. ESP8266/ESP-01S **cannot**. ESP32-C6 can (zen-rtos has `ieee802154/`). Needs coordinator hub | Future for battery sensors on ESP32-C6, not GDO v1 |
| BLE | No BLE on ESP8266; ESP32/C6 yes. Good for provisioning / proximity | Future (ESP32) |
| CoAP, HTTP polling | Lighter than HTTP but no browser support; polling is wasteful | No |
| Cloud (vendor) | Privacy, dependency, TLS needed | No |

**Recommendation:** Device exposes **REST + WebSocket** (v1, standalone). Add **MQTT** in v2 as the system-wide bus (the hub, phone apps, Home Assistant, future ESP32/STM32 nodes all speak it). Use mDNS for discovery. For remote access use VPN (WireGuard) or an MQTT broker over TLS; **never port-forward the device itself** (no TLS, small stack).

## 4. Architecture

```
 Browser / Android / iOS ──HTTP+WS──►  ESP-01S (zen-rtos)
        │                                │ relay pulse (GPIO0)
        └── (v2) MQTT ◄──► Broker ◄──────┤ hall sensor (GPIO2, stage 2)
                         (Mosquitto/HA)  └ OTA, KV config
```

Firmware tasks (zen-rtos):
- `door_task`: owns the state machine and relay; command queue; the *only* writer of relay GPIO.
- `sensor_task` (stage 2): debounce hall input (e.g. 50 ms), publishes state events.
- `httpd_task` (existing): routes call `door_cmd()` and read `door_state()`.
- `net_task`/`mqtt_task` (v2): publish state, subscribe to commands.
- `shell`: `door open|close|toggle|status` for bring-up.

State machine: `UNKNOWN → CLOSED | OPEN | OPENING | CLOSING`.
- Stage 1 (no sensor): state is **assumed**, set on each pulse and via a travel timer (e.g. 15 s configurable) – shown as "assumed". Persist last state in ZenKV. Provide a "set state" override in the UI to resync.
- Stage 2: sensor gives truth for CLOSED; "not closed" + timer ⇒ OPEN/OPENING; timeout without expected sensor change ⇒ `FAULT` (door stuck/obstructed).
- Safety: relay pulse rate-limit (min 2 s), ignore commands while a pulse is active, watchdog-safe, boot with relay off, optional auto-close reminder (notification in v2).

### API (v1)
| Method | Path | Result |
|---|---|---|
| GET | `/` | Web UI (single static page, from flash, < 3 KB gzip-free) |
| GET | `/api/door` | `{"state":"closed","source":"assumed|sensor","uptime":..}` |
| POST | `/api/door` body `{"cmd":"open|close|toggle"}` | 202 + state |
| WS | `/ws` | pushes `{"state":...}` on change, accepts same commands |
| POST | `/api/ota` | existing OTA |

Auth (v1): shared secret token stored in ZenKV, sent as `Authorization: Bearer` / `?t=`; set at provisioning via shell. This is only LAN-grade protection since it's plain HTTP – document the risk. TLS on ESP8266 is a v3 research item (memory). MQTT v2 can use broker auth + TLS at broker side/bridge.

### Web UI (v1)
One HTML file with inline CSS/JS (no framework, no build). Big Open/Close button (single toggle labelled by current state), status badge, WS with auto-reconnect and polling fallback, "assumed" indicator, confirm on close. Mobile-friendly, installable later as PWA (needs HTTPS for service worker on most browsers; only on `localhost`/HTTPS, so PWA is limited without TLS – native apps are the answer).

## 5. Software framework recommendations

| Layer | Recommendation | Why |
|---|---|---|
| Firmware | zen-rtos + Zen-C (`.zc`), C for BSP/drivers | Per requirement; httpd/mqtt/ws exist |
| Web UI v1 | Plain HTML/JS embedded in firmware | RAM/flash budget |
| Web UI v2 (hub/gateway) | Svelte or Preact (small) hosted off-device, talks MQTT-over-WebSocket | Rich UI without MCU limits |
| Android | Kotlin + Jetpack Compose (reuse patterns from `~/projects/go-chess-android`) | Native, simple |
| iOS | SwiftUI (see `~/projects/go-chess-ios`) | Native |
| Cross-platform alternative | Flutter or Kotlin Multiplatform | One codebase for both apps; choose if app count grows |
| Message protocol | JSON now; define topic scheme `zsh/<site>/<device>/<capability>/{state,set}` for MQTT | Home Assistant friendly (MQTT discovery later) |
| Hub (optional v2) | Mosquitto + Home Assistant, or tiny Goose/Zen-C gateway | Don't reinvent; keep own system interoperable |

The requirement lists Goose; suggested use: host-side tooling/gateway/test clients (Goose is a good fit for the hub service and CLI tools), not the MCU firmware.

## 6. Repo layout (proposed)

```
zsmarthome/
  requirement.txt
  DESIGN.md
  common/            # protocol spec (API, MQTT topics), shared constants
  devices/garage-door/
    firmware/        # Zen-C app on zen-rtos (app/, board config, Makefile using ../../zen-rtos)
    web/             # index.html (embedded to .rodata by build script)
    hw/              # wiring, photos (ref: ../esp8266-garage-control)
  apps/android/  apps/ios/    # v2+
  hub/                        # v2+ (broker config / gateway)
  docs/
```
Existing reference: `/home/mark/projects/esp8266-garage-control` (Arduino-based Wemos D1 mini version, with `garage-mount.stl` mount) – useful for relay timing/wiring ideas.

## 7. Plan / milestones

| # | Milestone | Deliverable | Exit criterion |
|---|---|---|---|
| M0 | Bring-up | Flash current `esp8266-wifi` image on the ESP-01S relay board; run test-guide HTTP/WS checks; identify relay GPIO/polarity | Relay clicks from shell via a throwaway GPIO test; baseline RAM free recorded |
| M1 | GPIO + door core | GPIO API in BSP; `door_task`, pulse, state machine, `door` shell cmds, ZenKV persistence | `door toggle` pulses 400 ms; no relay glitch on reset/OTA |
| M2 | Web UI v1 | `/api/door`, WS push, auth token, `index.html`, mDNS `garage.local` | Phone browser opens/closes the door; status updates live; 24 h soak, free heap stable |
| M3 | Hardening | OTA via UI/curl, watchdog, Wi-Fi reconnect, rate-limit, logging | Router reboot / power-cut recovery tests pass |
| M4 | Hall sensor (stage 2) | GPIO2 input, debounce, true state, fault detect, UI "sensor" badge | State matches reality across 50 cycles |
| M5 | MQTT (v2) | Broker topics, LWT, HA discovery, optional TLS via broker | HA shows door entity |
| M6 | Android app | Compose app: mDNS discover, REST/WS (or MQTT), notifications | Feature parity with web |
| M7 | iOS app | SwiftUI app | Parity |
| M8 | Next devices | ESP32 / STM32 nodes (zen-rtos ports exist for ESP32, ESP32-C6; check STM32), BLE/Zigbee evaluation on C6 | Per-device specs |

## 8. Risks / open questions

1. **Heap (~9 KB free) with HTTPD + WS + MQTT together** – may not fit on ESP-01S; mitigation: measure in M0, make MQTT and HTTPD mutually configurable, or move to ESP32 for richer nodes.
2. Relay GPIO0 boot behaviour/polarity – hardware verification in M0 (and do not leave the relay driven while flashing).
3. Plain-HTTP security on LAN; safe-by-default means no WAN exposure.
4. Single toggle opener cannot distinguish open vs. close without a sensor; stage 1 is "assumed state" only.
5. Hall sensor pin on ESP-01S (GPIO2 vs. losing shell on GPIO3).
6. Does the garage opener need a safety-rated interface? Most openers' wall button input is a low-voltage dry contact; confirm for your model and keep the relay on the low-voltage side only.
7. STM32 support in zen-rtos – not checked yet.

## 9. Decisions needed from you
1. Confirm v1 = device-hosted HTTP+WS (no broker) and MQTT in v2.
2. Is a Home Assistant / Mosquitto broker available or planned?
3. Remote (outside home) access needed in v1? (VPN assumed otherwise.)
4. Mobile: native (Kotlin + SwiftUI) vs. Flutter?
5. Relay board model/polarity and which pin the hall sensor should use.
