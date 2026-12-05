package com.zsmarthome.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class DoorParserTest {
    @Test
    fun parseDoorJson_parsesStatesAndSources() {
        val closed = DoorParser.parseDoorJson("""{"state":"closed","source":"assumed"}""")
        assertEquals(DoorStatus(DoorState.CLOSED, DoorSource.ASSUMED), closed)
        assertEquals("open", closed!!.state.primaryCommand())

        val opening = DoorParser.parseDoorJson("""{"state":"opening","source":"sensor"}""")
        assertEquals(DoorStatus(DoorState.OPENING, DoorSource.SENSOR), opening)
        assertTrue(opening!!.state.isTransit)

        val fault = DoorParser.parseDoorJson("""{"state":"fault","source":"sensor"}""")
        assertEquals(DoorStatus(DoorState.FAULT, DoorSource.SENSOR), fault)

        assertNull(DoorParser.parseDoorJson("not-json"))
    }

    @Test
    fun parseTelemetryJson_parsesDeviceStatus() {
        val raw = """{"rtos":"ZenRTOS","hostname":"garage.local","ip":"10.0.0.27","uptime_ms":12345,"heap_free":7248,"stack_ok":true,"http_reqs":42,"ws_sessions":1}"""
        val tel = DoorParser.parseTelemetryJson(raw)
        assertNotNull(tel)
        assertEquals("garage.local", tel!!.hostname)
        assertEquals("10.0.0.27", tel.ip)
        assertEquals(12345L, tel.uptimeMs)
        assertEquals(7248, tel.heapFree)
        assertTrue(tel.stackOk)
        assertEquals(42, tel.httpReqs)
        assertEquals(1, tel.wsSessions)
    }
}
