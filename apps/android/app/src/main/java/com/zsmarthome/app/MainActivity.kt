package com.zsmarthome.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.lifecycle.viewmodel.compose.viewModel

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            MaterialTheme(colorScheme = darkColorScheme()) {
                Surface(modifier = Modifier.fillMaxSize(), color = Color(0xFF0F172A)) {
                    GarageDoorScreen()
                }
            }
        }
    }
}

@Composable
fun GarageDoorScreen(vm: GarageViewModel = viewModel()) {
    val ui by vm.ui.collectAsState()
    var showSettings by remember { mutableStateOf(false) }
    var showCloseConfirm by remember { mutableStateOf(false) }

    val statusColor = when (ui.door.state) {
        DoorState.CLOSED -> Color(0xFF16A34A)
        DoorState.OPEN -> Color(0xFFDC2626)
        DoorState.OPENING, DoorState.CLOSING -> Color(0xFFD97706)
        DoorState.FAULT -> Color(0xFF9F1239)
        DoorState.UNKNOWN -> Color(0xFF475569)
    }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(20.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.SpaceBetween
    ) {
        // Header bar
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically
        ) {
            Column {
                Text("zSmartHome", fontSize = 22.sp, fontWeight = FontWeight.Bold, color = Color(0xFF38BDF8))
                Text("Garage Door • ${ui.host}", fontSize = 13.sp, color = Color(0xFF94A3B8))
            }
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedButton(onClick = { vm.refreshNow() }) { Text("Refresh") }
                OutlinedButton(onClick = { showSettings = true }) { Text("Settings") }
            }
        }

        // Main status card + control button
        Column(
            modifier = Modifier.fillMaxWidth(),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(16.dp)
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(20.dp))
                    .background(statusColor)
                    .padding(vertical = 36.dp, horizontal = 20.dp),
                contentAlignment = Alignment.Center
            ) {
                Column(horizontalAlignment = Alignment.CenterHorizontally) {
                    Text(
                        text = ui.door.state.name,
                        fontSize = 36.sp,
                        fontWeight = FontWeight.ExtraBold,
                        color = Color.White
                    )
                    Spacer(Modifier.height(6.dp))
                    val srcLabel = if (ui.door.source == DoorSource.SENSOR) {
                        "Sensor Confirmed"
                    } else {
                        "Assumed (No Sensor)"
                    }
                    val connLabel = when {
                        ui.wsConnected -> "Live WS"
                        ui.online -> "HTTP Polling"
                        else -> "Offline"
                    }
                    Text(
                        text = "$srcLabel  •  $connLabel",
                        fontSize = 14.sp,
                        color = Color.White.copy(alpha = 0.9f)
                    )
                    if (ui.door.state.isTransit) {
                        Spacer(Modifier.height(14.dp))
                        LinearProgressIndicator(
                            modifier = Modifier.fillMaxWidth(0.6f),
                            color = Color.White,
                            trackColor = Color.White.copy(alpha = 0.3f)
                        )
                    }
                }
            }

            Button(
                onClick = {
                    val cmd = ui.door.state.primaryCommand()
                    if (cmd == "close") {
                        showCloseConfirm = true
                    } else {
                        vm.triggerCommand(cmd)
                    }
                },
                enabled = !ui.busy,
                modifier = Modifier
                    .fillMaxWidth()
                    .height(64.dp),
                shape = RoundedCornerShape(16.dp),
                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF38BDF8), contentColor = Color(0xFF0F172A))
            ) {
                Text(
                    text = if (ui.busy) "Sending…" else ui.door.state.primaryLabel(),
                    fontSize = 20.sp,
                    fontWeight = FontWeight.Bold
                )
            }

            if (ui.message.isNotEmpty()) {
                Text(ui.message, color = Color(0xFFFBBF24), fontSize = 13.sp)
            }
        }

        // Device telemetry footer
        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(containerColor = Color(0xFF1E293B)),
            shape = RoundedCornerShape(14.dp)
        ) {
            val tel = ui.telemetry
            Column(modifier = Modifier.padding(14.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text("Device Telemetry", fontWeight = FontWeight.SemiBold, color = Color(0xFF38BDF8), fontSize = 13.sp)
                if (tel != null) {
                    Text("IP: ${tel.ip} (${tel.hostname})", color = Color(0xFFE2E8F0), fontSize = 13.sp)
                    Text(
                        "Uptime: ${tel.uptimeMs / 1000}s  •  Heap: ${tel.heapFree} B  •  Stack: ${if (tel.stackOk) "OK" else "FAIL"}",
                        color = Color(0xFF94A3B8),
                        fontSize = 12.sp
                    )
                } else {
                    Text("Waiting for device telemetry…", color = Color(0xFF94A3B8), fontSize = 12.sp)
                }
            }
        }
    }

    if (showCloseConfirm) {
        AlertDialog(
            onDismissRequest = { showCloseConfirm = false },
            title = { Text("Close Garage Door?") },
            text = { Text("Confirm closing the garage door.") },
            confirmButton = {
                Button(onClick = {
                    showCloseConfirm = false
                    vm.triggerCommand("close")
                }) { Text("Close") }
            },
            dismissButton = {
                TextButton(onClick = { showCloseConfirm = false }) { Text("Cancel") }
            }
        )
    }

    if (showSettings) {
        SettingsDialog(
            initialHost = ui.host,
            initialToken = ui.token,
            discovering = ui.discovering,
            onDiscover = { onIp -> vm.discoverOnLan(onIp) },
            onDismiss = { showSettings = false },
            onSave = { h, t ->
                vm.saveSettings(h, t)
                showSettings = false
            }
        )
    }
}

@Composable
private fun SettingsDialog(
    initialHost: String,
    initialToken: String,
    discovering: Boolean,
    onDiscover: ((String) -> Unit) -> Unit,
    onDismiss: () -> Unit,
    onSave: (String, String) -> Unit
) {
    var host by remember { mutableStateOf(initialHost) }
    var token by remember { mutableStateOf(initialToken) }
    var showToken by remember { mutableStateOf(false) }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Device Settings") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(12.dp)) {
                OutlinedTextField(
                    value = host,
                    onValueChange = { host = it },
                    label = { Text("Host or IP") },
                    singleLine = true,
                    placeholder = { Text("garage.local or 10.0.0.27") }
                )
                OutlinedTextField(
                    value = token,
                    onValueChange = { token = it },
                    label = { Text("Door Token (optional)") },
                    singleLine = true,
                    visualTransformation = if (showToken) VisualTransformation.None else PasswordVisualTransformation(),
                    trailingIcon = {
                        TextButton(onClick = { showToken = !showToken }) {
                            Text(if (showToken) "Hide" else "Show")
                        }
                    }
                )
                OutlinedButton(
                    onClick = { onDiscover { foundIp -> host = foundIp } },
                    enabled = !discovering,
                    modifier = Modifier.fillMaxWidth()
                ) {
                    Text(if (discovering) "Discovering…" else "Discover on LAN (mDNS)")
                }
            }
        },
        confirmButton = {
            Button(onClick = { onSave(host, token) }) { Text("Save") }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel") }
        }
    )
}
