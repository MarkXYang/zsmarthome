package com.zsmarthome.app

import org.json.JSONObject

enum class DoorState {
    CLOSED, OPEN, OPENING, CLOSING, FAULT, UNKNOWN;

    val isTransit: Boolean get() = this == OPENING || this == CLOSING

    fun primaryCommand(): String = when (this) {
        CLOSED -> "open"
        OPEN -> "close"
        else -> "toggle"
    }

    fun primaryLabel(): String = when (this) {
        CLOSED -> "Open Door"
        OPEN -> "Close Door"
        OPENING -> "Stop / Reverse"
        CLOSING -> "Stop / Reverse"
        else -> "Toggle Door"
    }
}

enum class DoorSource {
    ASSUMED, SENSOR
}

data class DoorStatus(
    val state: DoorState = DoorState.UNKNOWN,
    val source: DoorSource = DoorSource.ASSUMED
)

data class DeviceTelemetry(
    val hostname: String = "",
    val ip: String = "",
    val uptimeMs: Long = 0,
    val heapFree: Int = 0,
    val stackOk: Boolean = true,
    val httpReqs: Int = 0,
    val wsSessions: Int = 0
)

object DoorParser {
    fun parseDoorJson(raw: String): DoorStatus? {
        return try {
            val obj = JSONObject(raw)
            val stateStr = obj.optString("state", "")
            if (stateStr.isEmpty()) return null
            val state = when (stateStr.lowercase()) {
                "closed" -> DoorState.CLOSED
                "open" -> DoorState.OPEN
                "opening" -> DoorState.OPENING
                "closing" -> DoorState.CLOSING
                "fault" -> DoorState.FAULT
                else -> DoorState.UNKNOWN
            }
            val source = if (obj.optString("source", "assumed").lowercase() == "sensor") {
                DoorSource.SENSOR
            } else {
                DoorSource.ASSUMED
            }
            DoorStatus(state = state, source = source)
        } catch (_: Exception) {
            null
        }
    }

    fun parseTelemetryJson(raw: String): DeviceTelemetry? {
        return try {
            val obj = JSONObject(raw)
            if (!obj.has("ip") && !obj.has("uptime_ms")) return null
            DeviceTelemetry(
                hostname = obj.optString("hostname", ""),
                ip = obj.optString("ip", ""),
                uptimeMs = obj.optLong("uptime_ms", 0L),
                heapFree = obj.optInt("heap_free", 0),
                stackOk = obj.optBoolean("stack_ok", true),
                httpReqs = obj.optInt("http_reqs", 0),
                wsSessions = obj.optInt("ws_sessions", 0)
            )
        } catch (_: Exception) {
            null
        }
    }
}
