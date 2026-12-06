# zSmartHome iOS App (SwiftUI)

Native iOS 16+ SwiftUI app for controlling **zSmartHome** garage door openers over local Wi-Fi.

## Features
- **Live WebSocket (`/ws`)** with automatic HTTP REST fallback (`/api/door`) and 1 s transit polling when WS is disconnected.
- **Safety confirmation dialog** before closing the door + haptic feedback on actions.
- **LAN Bonjour / mDNS discovery** (`_http._tcp.`) that lists all `garage-*.local` devices on your Wi-Fi network and resolves their IPv4 addresses.
- **Device telemetry card** (`/api/status`: IP, `.local` hostname, uptime, free heap, HTTP request count, stack canary).
- **Zero third-party dependencies** — pure `SwiftUI` + `Foundation` (`URLSessionWebSocketTask`, `NetServiceBrowser`).

## Build & Run in Xcode (macOS)

1. Generate the Xcode project with [XcodeGen](https://github.com/yonaskolb/XcodeGen):
   ```bash
   brew install xcodegen
   cd apps/ios
   xcodegen generate
   ```
2. Open `ZSmartHome.xcodeproj` in **Xcode**:
   ```bash
   open ZSmartHome.xcodeproj
   ```
3. In **Signing & Capabilities**, select your Apple Developer Team (free personal team works for local installs).
4. Select your connected iPhone (or iOS Simulator) and press **Cmd + R** to build and run.
5. Run unit tests in Xcode with **Cmd + U** (or via CLI):
   ```bash
   xcodebuild test -project ZSmartHome.xcodeproj -scheme ZSmartHome \
     -destination 'platform=iOS Simulator,name=iPhone 15'
   ```

## First-Time Setup on iPhone
1. Connect your iPhone to the same Wi-Fi network as the ESP-01S.
2. When prompted, allow **Local Network** access (required by iOS for LAN HTTP/WebSocket and Bonjour discovery).
3. Tap the gear icon (**Settings**) → **Discover Garage Doors on LAN** to pick your device, or type its IP/hostname (e.g. `10.0.0.15` or `garage-9a97.local`).
4. Enter your `door token` (if configured) and tap **Save**.
