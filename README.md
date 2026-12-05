# zsmarthome
Smarthome system on zen-rtos. First device: ESP-01S garage door opener. See [DESIGN.md](DESIGN.md) and [requirement.txt](requirement.txt).

Status: M0 (ESP-01S relay bring-up), M1 (Zen-C door core, GPIO0 relay glue, `door` shell commands, ZenKV config), M2 (HTTP REST `/api/door`, multiplexed WebSocket `/ws`, auth token, embedded Web UI, mDNS `garage.local`, blue LED status patterns), and M3 (hardware WDT, gateway keepalive, periodic mDNS re-announce, `vPortETSIntrLock` NMI fix — verified with 20 automated CLI cycles + 10 manual web cycles, 0 resets) are complete. Next: M4 hall sensor / M5 MQTT / M6 Android app.
