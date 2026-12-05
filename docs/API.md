# Garage door device API (v1)
Plain HTTP on port 80, mDNS `garage.local`. Write endpoints need `Authorization: Bearer <token>` (token in ZenKV key `door.token`).

| Method | Path | Body | Response |
|---|---|---|---|
| GET | `/` | | web UI |
| GET | `/api/door` | | `{"state":"closed\|open\|opening\|closing\|fault\|unknown","source":"assumed\|sensor"}` |
| POST | `/api/door` | `{"cmd":"open\|close\|toggle"}` | 202 + state JSON; 409 busy; 429 rate-limited; 401 unauthorized |
| WS | `/ws?t=<token>` | text JSON | server pushes the state JSON on every change |
| POST | `/api/ota` | firmware | existing zen-rtos OTA |

Future MQTT topics: `zsh/<site>/garage/door/state` (retained), `.../set` (`open|close|toggle`), `.../availability` (LWT).
