#include "../core/door.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

static bool g_relay; static int g_edges;
static void relay(bool on, void *c) { (void)c; if (on != g_relay) g_edges++; g_relay = on; }
static door_t d;
static void fresh(door_state_t s) { g_relay = false; g_edges = 0; door_init(&d, NULL, relay, NULL, s); }

int main(void) {
    fresh(DOOR_CLOSED);
    assert(d.state == DOOR_CLOSED && !g_relay);

    /* open: pulse 400 ms then relay off */
    assert(door_command(&d, DOOR_CMD_OPEN, 1000) == DOOR_OK);
    assert(g_relay && d.state == DOOR_OPENING);
    door_tick(&d, 1399); assert(g_relay);
    door_tick(&d, 1400); assert(!g_relay);
    /* busy / rate limit / noop */
    assert(door_command(&d, DOOR_CMD_OPEN, 1500) == DOOR_ERR_NOOP);
    assert(door_command(&d, DOOR_CMD_CLOSE, 1500) == DOOR_ERR_RATE);
    assert(door_command(&d, DOOR_CMD_CLOSE, 3400) == DOOR_OK);   /* reverse */
    assert(d.state == DOOR_CLOSING);
    door_tick(&d, 3800);
    /* travel timeout without sensor => closed (assumed) */
    door_tick(&d, 3400 + 15000); assert(d.state == DOOR_CLOSED);

    /* toggle direction */
    assert(door_command(&d, DOOR_CMD_TOGGLE, 30000) == DOOR_OK && d.state == DOOR_OPENING);
    door_tick(&d, 30400); door_tick(&d, 45000); assert(d.state == DOOR_OPEN);
    assert(door_command(&d, DOOR_CMD_TOGGLE, 50000) == DOOR_OK && d.state == DOOR_CLOSING);
    door_tick(&d, 50400);

    /* busy while pulsing */
    fresh(DOOR_OPEN);
    assert(door_command(&d, DOOR_CMD_CLOSE, 0) == DOOR_OK);
    assert(door_command(&d, DOOR_CMD_OPEN, 100) == DOOR_ERR_BUSY);

    /* reboot while moving restores to unknown */
    fresh(DOOR_OPENING); assert(d.state == DOOR_UNKNOWN);

    /* tick wrap-around safe */
    fresh(DOOR_CLOSED);
    assert(door_command(&d, DOOR_CMD_OPEN, 0xFFFFFF00u) == DOOR_OK);
    door_tick(&d, 0xFFFFFF00u + 400u); assert(!g_relay);

    /* sensor: closed truth, stuck detection */
    fresh(DOOR_UNKNOWN);
    door_sensor_update(&d, true, 0); assert(d.state == DOOR_CLOSED && d.source == DOOR_SRC_SENSOR);
    assert(door_command(&d, DOOR_CMD_OPEN, 1000) == DOOR_OK);
    door_sensor_update(&d, false, 2000);
    door_tick(&d, 1400); door_tick(&d, 16000); assert(d.state == DOOR_OPEN);
    assert(door_command(&d, DOOR_CMD_CLOSE, 20000) == DOOR_OK);
    door_tick(&d, 20400); door_tick(&d, 35000);       /* sensor still says not closed */
    assert(d.state == DOOR_FAULT);
    door_sensor_update(&d, true, 36000); assert(d.state == DOOR_CLOSED);
    /* wall-button opening detected */
    door_sensor_update(&d, false, 40000); assert(d.state == DOOR_OPENING);

    char b[64]; door_status_json(&d, b, sizeof b);
    assert(strstr(b, "\"opening\"") && strstr(b, "sensor"));
    puts("door core: all tests passed");
    return 0;
}
