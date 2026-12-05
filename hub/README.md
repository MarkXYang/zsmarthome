# zsmarthome Hub — MQTT Broker & Home Assistant Discovery

The garage door firmware includes a built-in MQTT 3.1.1 client (`ZenMQTT`) with
**Home Assistant MQTT Cover Auto-Discovery**. It is **disabled by default** so
devices work standalone over HTTP/WebSocket without a broker; once configured,
the device connects automatically after Wi-Fi is up and publishes its discovery
config, availability, and live state.

## 1. Run a Mosquitto Broker

### Option A: Docker (recommended)

```bash
cd hub
docker run -d --name mosquitto --restart unless-stopped \
  -p 1883:1883 \
  -v "$(pwd)/mosquitto.conf:/mosquitto/config/mosquitto.conf:ro" \
  eclipse-mosquitto:2
```

### Option B: Native Linux (`apt`)

```bash
sudo apt install mosquitto mosquitto-clients
sudo cp hub/mosquitto.conf /etc/mosquitto/conf.d/zsmarthome.conf
sudo systemctl restart mosquitto
```

> **Optional authentication:** Edit `mosquitto.conf` to set `allow_anonymous false`
> and point `password_file` to a file created with `mosquitto_passwd -c /etc/mosquitto/passwd garage`.

## 2. Provision the Garage Door

Connect to the device serial shell (`make -C devices/garage-door/firmware shell`)
and configure the broker IPv4 address (credentials and port are optional):

```text
# Anonymous broker on default port 1883:
door mqtt 10.0.0.10

# Custom port and username/password:
door mqtt 10.0.0.10 1883 garage secret

# Check current MQTT configuration & connection status:
door mqtt

# Disable MQTT (clears saved broker host and disconnects):
door mqtt off
```

Settings are persisted in ZenKV (`mqtt.host`, `mqtt.port`, `mqtt.user`, `mqtt.pass`).
Because the ESP8266 does not run a DNS resolver for MQTT hosts, pass the broker's
**IPv4 address** (e.g. `10.0.0.10`).

## 3. MQTT Topics & Payloads

| Topic | Direction | Retain | Payload |
|---|---|---|---|
| `homeassistant/cover/zsh_<name>/config` | Device → Broker | Yes | Home Assistant MQTT Cover discovery JSON |
| `zsh/home/<name>/door/availability` | Device → Broker | Yes | `online` |
| `zsh/home/<name>/door/state` | Device → Broker | Yes | `closed`, `opening`, `open`, `closing`, `unknown`, `fault` |
| `zsh/home/<name>/door/set` | Broker → Device | No | `open`, `close`, `toggle`, `stop` (case-insensitive) |

*(By default `<name>` is `garage-<last4mac>`, e.g. `garage-a10f`; customize it per board with `door name <name>` so multiple garage doors never collide.)*

## 4. Test with `mosquitto_sub` / `mosquitto_pub`

Watch discovery, availability, and state transitions in one terminal:

```bash
mosquitto_sub -h 10.0.0.10 -v -t 'zsh/home/garage/#' -t 'homeassistant/cover/zsh_garage_door/#'
```

Send a command from another terminal:

```bash
mosquitto_pub -h 10.0.0.10 -t 'zsh/home/garage/door/set' -m 'toggle'
mosquitto_pub -h 10.0.0.10 -t 'zsh/home/garage/door/set' -m 'open'
mosquitto_pub -h 10.0.0.10 -t 'zsh/home/garage/door/set' -m 'close'
mosquitto_pub -h 10.0.0.10 -t 'zsh/home/garage/door/set' -m 'stop'
```

## 5. Home Assistant Integration

1. In Home Assistant, go to **Settings → Devices & Services → Add Integration → MQTT**.
2. Point it at the same Mosquitto broker (`10.0.0.10:1883`).
3. As soon as the ESP-01S connects, **Garage Door** (`cover.garage_door`, device `zsmarthome Garage Door`) appears automatically with Open / Close / Stop controls and live state.

## 6. ESP8266 Socket Budget Note

The ESP8266 TCP stack has **3 concurrent sockets** (`ZEN_TCP_MAX_SOCKS = 3`):
- 1 socket for the HTTP listening server (`:80`),
- 1 socket for the persistent MQTT client (when enabled),
- 1 socket remaining for an active HTTP request or WebSocket client.

When MQTT is enabled, keep only one Web UI / Android WebSocket session open at a
time, or rely on Home Assistant for multi-client fan-out.
