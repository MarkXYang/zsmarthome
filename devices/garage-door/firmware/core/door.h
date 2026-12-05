/* Garage door controller core: hardware- and RTOS-independent, host-testable.
 * All time is injected (ms ticks); the relay is driven through a callback. */
#ifndef ZSH_DOOR_H
#define ZSH_DOOR_H
#include <stdint.h>
#include <stdbool.h>

typedef enum { DOOR_UNKNOWN = 0, DOOR_CLOSED, DOOR_OPEN, DOOR_OPENING, DOOR_CLOSING, DOOR_FAULT } door_state_t;
typedef enum { DOOR_CMD_OPEN = 0, DOOR_CMD_CLOSE, DOOR_CMD_TOGGLE } door_cmd_t;
typedef enum { DOOR_OK = 0, DOOR_ERR_BUSY, DOOR_ERR_RATE, DOOR_ERR_NOOP } door_result_t;
typedef enum { DOOR_SRC_ASSUMED = 0, DOOR_SRC_SENSOR } door_source_t;

typedef struct {
    uint32_t pulse_ms;      /* relay on-time, default 400 */
    uint32_t min_gap_ms;    /* min time between pulses, default 2000 */
    uint32_t travel_ms;     /* full travel time, default 15000 */
} door_cfg_t;

typedef struct {
    door_cfg_t cfg;
    void (*relay)(bool on, void *ctx);
    void *ctx;
    door_state_t state;
    door_source_t source;
    bool pulse_active;
    uint32_t pulse_start, last_pulse_end, travel_start;
    bool have_pulse;
    bool sensor_present;
    bool sensor_closed;
} door_t;

void door_init(door_t *d, const door_cfg_t *cfg, void (*relay)(bool, void *), void *ctx, door_state_t restored);
door_result_t door_command(door_t *d, door_cmd_t cmd, uint32_t now);
void door_tick(door_t *d, uint32_t now);                 /* call every <=50 ms */
void door_sensor_update(door_t *d, bool closed, uint32_t now); /* debounced input */
void door_set_state(door_t *d, door_state_t s);           /* manual resync (assumed) */
const char *door_state_name(door_state_t s);
int door_status_json(const door_t *d, char *buf, int cap);
#endif
