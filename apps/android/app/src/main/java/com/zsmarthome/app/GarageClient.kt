package com.zsmarthome.app

import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import java.io.IOException
import java.util.concurrent.TimeUnit

class GarageClient(
    private val onDoorUpdate: (DoorStatus) -> Unit,
    private val onWsStateChange: (Boolean) -> Unit,
    private val onAuthError: () -> Unit
) {
    private val client = OkHttpClient.Builder()
        .connectTimeout(4, TimeUnit.SECONDS)
        .readTimeout(4, TimeUnit.SECONDS)
        .writeTimeout(4, TimeUnit.SECONDS)
        .pingInterval(20, TimeUnit.SECONDS)
        .build()

    @Volatile
    private var webSocket: WebSocket? = null

    @Volatile
    var isWsConnected: Boolean = false
        private set

    fun connectWebSocket(host: String, token: String) {
        disconnectWebSocket()
        val cleanHost = host.trim().removePrefix("http://").removePrefix("https://").trimEnd('/')
        if (cleanHost.isEmpty()) return

        val url = if (token.isNotEmpty()) {
            "ws://$cleanHost/ws?t=$token"
        } else {
            "ws://$cleanHost/ws"
        }
        val reqBuilder = Request.Builder().url(url)
        if (token.isNotEmpty()) {
            reqBuilder.header("Authorization", "Bearer $token")
        }

        webSocket = client.newWebSocket(reqBuilder.build(), object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                isWsConnected = true
                onWsStateChange(true)
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                DoorParser.parseDoorJson(text)?.let(onDoorUpdate)
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                isWsConnected = false
                onWsStateChange(false)
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                isWsConnected = false
                onWsStateChange(false)
                if (response?.code == 401) {
                    onAuthError()
                }
            }
        })
    }

    fun disconnectWebSocket() {
        isWsConnected = false
        webSocket?.close(1000, "bye")
        webSocket = null
        onWsStateChange(false)
    }

    fun fetchDoor(host: String): Result<DoorStatus> {
        val cleanHost = host.trim().removePrefix("http://").removePrefix("https://").trimEnd('/')
        val req = Request.Builder().url("http://$cleanHost/api/door").get().build()
        return try {
            client.newCall(req).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) return Result.failure(IOException("HTTP ${resp.code}"))
                val parsed = DoorParser.parseDoorJson(body)
                    ?: return Result.failure(IOException("Invalid JSON"))
                Result.success(parsed)
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }

    fun fetchTelemetry(host: String): Result<DeviceTelemetry> {
        val cleanHost = host.trim().removePrefix("http://").removePrefix("https://").trimEnd('/')
        val req = Request.Builder().url("http://$cleanHost/api/status").get().build()
        return try {
            client.newCall(req).execute().use { resp ->
                val body = resp.body?.string().orEmpty()
                if (!resp.isSuccessful) return Result.failure(IOException("HTTP ${resp.code}"))
                val parsed = DoorParser.parseTelemetryJson(body)
                    ?: return Result.failure(IOException("Invalid JSON"))
                Result.success(parsed)
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }

    fun sendCommand(host: String, token: String, cmd: String): Result<DoorStatus?> {
        // Prefer the open WebSocket (zero new TCP sockets on ESP8266)
        val ws = webSocket
        if (isWsConnected && ws != null && ws.send(cmd)) {
            return Result.success(null)
        }

        val cleanHost = host.trim().removePrefix("http://").removePrefix("https://").trimEnd('/')
        val url = if (token.isNotEmpty()) {
            "http://$cleanHost/api/door?t=$token&c=$cmd"
        } else {
            "http://$cleanHost/api/door?c=$cmd"
        }
        val media = "application/json".toMediaType()
        val body = """{"cmd":"$cmd"}""".toRequestBody(media)
        val reqBuilder = Request.Builder().url(url).post(body)
        if (token.isNotEmpty()) {
            reqBuilder.header("Authorization", "Bearer $token")
        }

        return try {
            client.newCall(reqBuilder.build()).execute().use { resp ->
                val text = resp.body?.string().orEmpty()
                if (resp.code == 401) {
                    onAuthError()
                    return Result.failure(IOException("Unauthorized (401) — check token"))
                }
                if (resp.code == 409) {
                    return Result.failure(IOException("Relay pulse active (409)"))
                }
                if (resp.code == 429) {
                    return Result.failure(IOException("Rate limited — wait 2s (429)"))
                }
                if (!resp.isSuccessful) {
                    return Result.failure(IOException("HTTP ${resp.code}"))
                }
                Result.success(DoorParser.parseDoorJson(text))
            }
        } catch (e: Exception) {
            Result.failure(e)
        }
    }
}
