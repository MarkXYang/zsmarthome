#include "door.h"
#include <stdio.h>

static const door_cfg_t DEF = { 400, 2000, 15000 };

const char *door_state_name(door_state_t s) {
    static const char *n[] = { "unknown", "closed", "open", "opening", "closing", "fault" };
    return (unsigned)s <= DOOR_FAULT ? n[s] : "unknown";
}

void door_init(door_t *d, const door_cfg_t *cfg, void (*relay)(bool, void *), void *ctx, door_state_t restored) {
    *d = (door_t){0};
    d->cfg = cfg ? *cfg : DEF;
    d->relay = relay; d->ctx = ctx;
    /* A transit state cannot be trusted after a reboot. */
    d->state = (restored == DOOR_CLOSED || restored == DOOR_OPEN) ? restored : DOOR_UNKNOWN;
    d->source = DOOR_SRC_ASSUMED;
    if (d->relay) d->relay(false, d->ctx);   /* safe level first */
}

static void set_relay(door_t *d, bool on) { if (d->relay) d->relay(on, d->ctx); }

door_result_t door_command(door_t *d, door_cmd_t cmd, uint32_t now) {
    if (d->pulse_active) return DOOR_ERR_BUSY;
    door_state_t next;
    switch (cmd) {
    case DOOR_CMD_OPEN:
        if (d->state == DOOR_OPEN || d->state == DOOR_OPENING) return DOOR_ERR_NOOP;
        next = DOOR_OPENING; break;
    case DOOR_CMD_CLOSE:
        if (d->state == DOOR_CLOSED || d->state == DOOR_CLOSING) return DOOR_ERR_NOOP;
        next = DOOR_CLOSING; break;
    default: /* toggle: a moving door is stopped/reversed by the opener, direction flips */
        next = (d->state == DOOR_CLOSED || d->state == DOOR_CLOSING) ? DOOR_OPENING : DOOR_CLOSING;
        if (d->state == DOOR_UNKNOWN || d->state == DOOR_FAULT) next = DOOR_OPENING;
    }
    if (d->have_pulse && (uint32_t)(now - d->last_pulse_end) < d->cfg.min_gap_ms) return DOOR_ERR_RATE;
    d->pulse_active = true; d->pulse_start = now; d->travel_start = now;
    set_relay(d, true);
    d->state = next;
    return DOOR_OK;
}

void door_tick(door_t *d, uint32_t now) {
    if (d->pulse_active && (uint32_t)(now - d->pulse_start) >= d->cfg.pulse_ms) {
        set_relay(d, false);
        d->pulse_active = false; d->have_pulse = true; d->last_pulse_end = now;
    }
    if ((d->state == DOOR_OPENING || d->state == DOOR_CLOSING) &&
        (uint32_t)(now - d->travel_start) >= d->cfg.travel_ms) {
        if (d->sensor_present) {
            /* Sensor contradicts the expected end state => fault. */
            bool want_closed = (d->state == DOOR_CLOSING);
            d->state = (d->sensor_closed == want_closed) ? (want_closed ? DOOR_CLOSED : DOOR_OPEN) : DOOR_FAULT;
        } else {
            d->state = (d->state == DOOR_OPENING) ? DOOR_OPEN : DOOR_CLOSED;
        }
    }
}

void door_sensor_update(door_t *d, bool closed, uint32_t now) {
    d->sensor_present = true; d->sensor_closed = closed; d->source = DOOR_SRC_SENSOR;
    if (closed) { d->state = DOOR_CLOSED; }
    else if (d->state == DOOR_CLOSED || d->state == DOOR_UNKNOWN || d->state == DOOR_FAULT) {
        /* left the closed position without our command (remote/wall button) */
        d->state = DOOR_OPENING; d->travel_start = now;
    } else if (d->state == DOOR_CLOSING && !d->pulse_active) {
        /* still not closed; tick() will decide at travel timeout */
    }
}

void door_set_state(door_t *d, door_state_t s) { d->state = s; d->source = DOOR_SRC_ASSUMED; }

int door_status_json(const door_t *d, char *buf, int cap) {
    return snprintf(buf, cap, "{\"state\":\"%s\",\"source\":\"%s\"}",
                    door_state_name(d->state), d->source == DOOR_SRC_SENSOR ? "sensor" : "assumed");
}
