# zsmarthome
Smarthome system on zen-rtos. First device: ESP-01S garage door opener. See [DESIGN.md](DESIGN.md) and [requirement.txt](requirement.txt).

Status: M0 (ESP-01S relay bring-up), M1 (Zen-C door core, GPIO0 relay glue, `door` shell commands, ZenKV persistence), and M2 (HTTP REST `/api/door`, multiplexed WebSocket `/ws`, auth token, embedded Web UI, mDNS `garage.local`) are implemented and verified on ESP-01S hardware. Next: M3 hardening / M4 hall sensor.
