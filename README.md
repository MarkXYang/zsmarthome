# zsmarthome
Smarthome system on zen-rtos. First device: ESP-01S garage door opener. See [DESIGN.md](DESIGN.md) and [requirement.txt](requirement.txt).

Status: M0–M3 verified on ESP-01S hardware (20 CLI + 10 web cycles, 0 resets). M4 (Zen-C debounced hall/reed sensor on GPIO2 with ZenKV config, bench simulation commands, fault detection, and wiring guide) implemented and host-tested. Next: M4 hardware test / M5 MQTT / M6 Android app.
