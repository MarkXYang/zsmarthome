package com.zsmarthome.app

import android.app.Application
import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

data class GarageUiState(
    val host: String = "garage.local",
    val token: String = "",
    val door: DoorStatus = DoorStatus(),
    val telemetry: DeviceTelemetry? = null,
    val wsConnected: Boolean = false,
    val online: Boolean = false,
    val busy: Boolean = false,
    val message: String = "",
    val discovering: Boolean = false
)

class GarageViewModel(application: Application) : AndroidViewModel(application) {
    private val prefs = application.getSharedPreferences("zsmarthome_prefs", Context.MODE_PRIVATE)

    private val _ui = MutableStateFlow(
        GarageUiState(
            host = prefs.getString("host", "garage.local") ?: "garage.local",
            token = prefs.getString("token", "") ?: ""
        )
    )
    val ui: StateFlow<GarageUiState> = _ui.asStateFlow()

    private val garageClient = GarageClient(
        onDoorUpdate = { status ->
            _ui.update { it.copy(door = status, online = true, message = "") }
        },
        onWsStateChange = { connected ->
            _ui.update { it.copy(wsConnected = connected, online = if (connected) true else it.online) }
        },
        onAuthError = {
            _ui.update { it.copy(message = "Unauthorized (401) — check token in Settings") }
        }
    )

    private var pollJob: Job? = null
    private var nsdManager: NsdManager? = null
    private var discoveryListener: NsdManager.DiscoveryListener? = null

    init {
        reconnect()
    }

    fun saveSettings(host: String, token: String) {
        val cleanHost = host.trim().ifEmpty { "garage.local" }
        prefs.edit().putString("host", cleanHost).putString("token", token.trim()).apply()
        _ui.update { it.copy(host = cleanHost, token = token.trim(), message = "") }
        reconnect()
    }

    fun reconnect() {
        val cur = _ui.value
        garageClient.connectWebSocket(cur.host, cur.token)
        startPolling()
        refreshNow()
    }

    fun refreshNow() {
        viewModelScope.launch(Dispatchers.IO) {
            val host = _ui.value.host
            garageClient.fetchDoor(host).onSuccess { st ->
                _ui.update { it.copy(door = st, online = true, message = "") }
            }.onFailure { err ->
                _ui.update { it.copy(online = false, message = "Offline: ${err.message}") }
            }
            garageClient.fetchTelemetry(host).onSuccess { tel ->
                _ui.update { it.copy(telemetry = tel, online = true) }
            }
        }
    }

    fun triggerCommand(cmd: String) {
        val cur = _ui.value
        _ui.update { it.copy(busy = true, message = "") }
        viewModelScope.launch(Dispatchers.IO) {
            val res = garageClient.sendCommand(cur.host, cur.token, cmd)
            res.onSuccess { immediate ->
                if (immediate != null) {
                    _ui.update { it.copy(door = immediate, online = true, busy = false) }
                } else {
                    _ui.update { it.copy(busy = false) }
                }
            }.onFailure { err ->
                _ui.update { it.copy(busy = false, message = err.message ?: "Command failed") }
            }
        }
    }

    fun discoverOnLan(onFound: (String) -> Unit) {
        stopDiscovery()
        _ui.update { it.copy(discovering = true, message = "Searching LAN for garage.local…") }
        val mgr = getApplication<Application>().getSystemService(Context.NSD_SERVICE) as? NsdManager
        if (mgr == null) {
            _ui.update { it.copy(discovering = false, message = "mDNS discovery unavailable") }
            return
        }
        nsdManager = mgr
        val listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(serviceType: String) {}
            override fun onDiscoveryStopped(serviceType: String) {
                _ui.update { it.copy(discovering = false) }
            }
            override fun onStartDiscoveryFailed(serviceType: String, errorCode: Int) {
                _ui.update { it.copy(discovering = false, message = "Discovery failed ($errorCode)") }
            }
            override fun onStopDiscoveryFailed(serviceType: String, errorCode: Int) {}
            override fun onServiceLost(serviceInfo: NsdServiceInfo) {}

            override fun onServiceFound(serviceInfo: NsdServiceInfo) {
                val name = serviceInfo.serviceName.lowercase()
                if (name.contains("garage") || name.contains("zen")) {
                    @Suppress("DEPRECATION")
                    mgr.resolveService(serviceInfo, object : NsdManager.ResolveListener {
                        override fun onResolveFailed(si: NsdServiceInfo, errorCode: Int) {}
                        override fun onServiceResolved(si: NsdServiceInfo) {
                            @Suppress("DEPRECATION")
                            val ip = si.host?.hostAddress ?: return
                            _ui.update { it.copy(discovering = false, message = "Found $ip") }
                            onFound(ip)
                            stopDiscovery()
                        }
                    })
                }
            }
        }
        discoveryListener = listener
        try {
            mgr.discoverServices("_http._tcp.", NsdManager.PROTOCOL_DNS_SD, listener)
        } catch (e: Exception) {
            _ui.update { it.copy(discovering = false, message = "Discovery error: ${e.message}") }
        }
        viewModelScope.launch {
            delay(5000)
            if (_ui.value.discovering) {
                stopDiscovery()
                _ui.update { it.copy(discovering = false, message = "Try garage.local or enter IP") }
            }
        }
    }

    private fun stopDiscovery() {
        val mgr = nsdManager
        val listener = discoveryListener
        if (mgr != null && listener != null) {
            try { mgr.stopServiceDiscovery(listener) } catch (_: Exception) {}
        }
        discoveryListener = null
    }

    private fun startPolling() {
        pollJob?.cancel()
        pollJob = viewModelScope.launch(Dispatchers.IO) {
            while (isActive) {
                val cur = _ui.value
                val waitMs = if (cur.door.state.isTransit && !cur.wsConnected) 1000L else 10000L
                delay(waitMs)
                if (!garageClient.isWsConnected) {
                    garageClient.fetchDoor(cur.host).onSuccess { st ->
                        _ui.update { it.copy(door = st, online = true) }
                    }.onFailure {
                        _ui.update { it.copy(online = false) }
                    }
                    garageClient.connectWebSocket(cur.host, cur.token)
                }
                garageClient.fetchTelemetry(cur.host).onSuccess { tel ->
                    _ui.update { it.copy(telemetry = tel, online = true) }
                }
            }
        }
    }

    override fun onCleared() {
        super.onCleared()
        pollJob?.cancel()
        stopDiscovery()
        garageClient.disconnectWebSocket()
    }
}
