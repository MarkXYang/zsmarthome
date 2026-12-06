# zSmartHome

Smarthome system built on [zen-rtos](https://github.com/MarkXYang/zen-rtos) using **Zen-C** (embedded firmware), HTML/JS (embedded Web UI), and Kotlin + Jetpack Compose (Android app).

**First device:** Garage Door Opener on **ESP8266 ESP-01S + Relay**.

## Status
- **M0–M5 (Firmware, Hardware & Hub):** Verified on ESP-01S hardware — Zen-C door state machine, GPIO0 active-HIGH relay pulse (`COM+NO`), HTTP REST (`/api/door`, `/api/status`, `/api/crash`), multiplexed WebSocket (`/ws`), Bearer/`?t=` auth, embedded Web UI, mDNS (`garage.local`), blue LED status patterns, hardware WDT + RTC/ZenKV crash breadcrumb, gateway keepalive, debounced hall/reed sensor support on GPIO2, and optional MQTT 3.1.1 client with Home Assistant Cover auto-discovery (`door mqtt`).
- **M6 (Android App):** Verified on Android hardware — Kotlin + Jetpack Compose app in `apps/android/` with live WebSocket, REST fallback, LAN mDNS discovery, Close confirmation dialog, and device telemetry.
- **M7 (iOS App):** Native SwiftUI app in `apps/ios/` (`XcodeGen` `project.yml`, iOS 16+, `URLSessionWebSocketTask`, Bonjour `_http._tcp.` discovery, Close confirmation dialog, telemetry, and `XCTest` unit tests).
- **M8 (ESP32-C6 Port):** RISC-V ESP32-C6 garage door firmware (`firmware-esp32c6`) sharing 100% of Zen-C core/HTTP/MQTT/Web UI with dual open+closed sensors (`GPIO3`/`GPIO4`), `GPIO2` relay, and color-coded WS2812B RGB LED (`GPIO8`).

## Firmware Quickstart (ESP8266 ESP-01S)
```bash
# 1. Build zen-rtos (main branch) once
make -C ../zen-rtos esp8266-wifi

# 2. Run Zen-C host unit tests
make -C devices/garage-door/firmware test

# 3. Build & flash garage door firmware
make -C devices/garage-door/firmware firmware
make -C devices/garage-door/firmware flash PORT=/dev/ttyUSB0

# 4. Provision Wi-Fi & optional auth token over serial shell (115200)
make -C devices/garage-door/firmware shell PORT=/dev/ttyUSB0
# Inside zensh>:
#   wifi save <ssid> <password>
#   wifi connect
#   door token <your_secret>
```

## Android App Installation (`apps/android/`)

### Prerequisites
- JDK 17+ and Android SDK (`compileSdk 34`, `minSdk 24`).
- Create `apps/android/local.properties` pointing to your SDK (e.g. `sdk.dir=/home/mark/Android/Sdk`).

### Build & Install via USB (`adb`)
```bash
cd apps/android

# Run unit tests & build debug APK
./gradlew testDebugUnitTest assembleDebug

# Install onto a connected Android phone (enable USB Debugging on the phone)
adb install -r app/build/outputs/apk/debug/app-debug.apk
```
The built APK is at `apps/android/app/build/outputs/apk/debug/app-debug.apk` (you can also copy it to the phone and install it directly).

### First-Time App Setup
1. Connect your Android phone to the same Wi-Fi network as the ESP-01S.
2. Open **zSmartHome** and tap **Settings**.
3. Tap **Discover on LAN (mDNS)** to auto-fill the device IP, or enter the IP directly (e.g. `10.0.0.27`).
4. Enter your `door token` (if configured) and tap **Save**.

## iOS App Installation (`apps/ios/`)
See [apps/ios/README.md](apps/ios/README.md) for full macOS / Xcode instructions:
```bash
brew install xcodegen
cd apps/ios
xcodegen generate
open ZSmartHome.xcodeproj   # Select your Team & iPhone, then Cmd + R
```

## Documentation
- [DESIGN.md](DESIGN.md) — system architecture, protocol/framework comparison, milestones
- [docs/API.md](docs/API.md) — HTTP REST, WebSocket, and planned MQTT spec
- [docs/BUILD.md](docs/BUILD.md) — build, flash, relay polarity, and LED patterns
- [docs/TESTING.md](docs/TESTING.md) — unit tests, `curl` tests, stress test script, and WDT crash dump decoding
- [hub/README.md](hub/README.md) — M5 Mosquitto broker setup, `door mqtt` provisioning, and Home Assistant auto-discovery
- [devices/garage-door/hw/HALL_SENSOR.md](devices/garage-door/hw/HALL_SENSOR.md) — M4 ESP-01S hall/reed sensor wiring & GPIO2 boot-strap guide
- [devices/garage-door/hw/ESP32C6_WIRING.md](devices/garage-door/hw/ESP32C6_WIRING.md) — M8 ESP32-C6 dual-sensor wiring, RGB LED status, and build/flash guide
