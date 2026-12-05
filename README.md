# zsmarthome
Smarthome system on zen-rtos. First device: ESP-01S garage door opener. See [DESIGN.md](DESIGN.md) and [requirement.txt](requirement.txt).

Status: M1 (Zen-C door core, GPIO relay glue, shell commands, ZenKV persistence) and M2 (HTTP REST `/api/door`, WebSocket push, auth token, embedded Web UI, mDNS `garage.local`) implemented and cross-compiled (`244 KB` `.bin`). Hardware verification on ESP-01S pending flash.
