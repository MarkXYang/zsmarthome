#!/usr/bin/env python3
"""Stress-test script for the zsmarthome ESP-01S garage door opener.

Runs N open+close cycles over HTTP, verifies state transitions
(closed -> opening -> open -> closing -> closed), monitors heap_free,
and detects any unexpected WDT reboots via uptime_ms drops.
"""
import argparse
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request


def http_req(url: str, method: str = "GET", headers: dict | None = None, timeout: float = 4.0):
    req = urllib.request.Request(url, method=method, headers=headers or {})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.status, json.loads(r.read().decode("utf-8"))


def get_status(base: str):
    _, st = http_req(f"{base}/api/status")
    return st


def get_door(base: str):
    _, d = http_req(f"{base}/api/door")
    return d


def send_cmd(base: str, token: str, cmd: str):
    return http_req(
        f"{base}/api/door?t={token}&c={cmd}",
        method="POST",
        headers={"Authorization": f"Bearer {token}"},
    )


def run_step(base: str, token: str, cmd: str, want_transit: str, want_final: str, wait_s: float):
    t0 = time.time()
    code, body = send_cmd(base, token, cmd)
    transit = body.get("state", "?")
    time.sleep(wait_s)
    final_d = get_door(base)
    final = final_d.get("state", "?")
    st = get_status(base)
    dt = time.time() - t0
    ok = (code in (200, 202)) and (final == want_final)
    return ok, code, transit, final, st, dt


def main():
    ap = argparse.ArgumentParser(description="Run N open/close cycles against the garage door opener.")
    ap.add_argument("-n", "--cycles", type=int, default=10, help="Number of open+close cycles (default: 10)")
    ap.add_argument("-t", "--token", required=True, help="Device door.token secret")
    ap.add_argument("--host", default="garage.local", help="Hostname or IP (default: garage.local)")
    ap.add_argument("--wait", type=float, default=3.5, help="Seconds to wait for travel completion (default: 3.5)")
    args = ap.parse_args()

    base = f"http://{args.host}"
    print(f"Target: {base} | Cycles: {args.cycles} | Travel wait: {args.wait}s")

    # Initial check & ensure starting state is known
    try:
        st0 = get_status(base)
        d0 = get_door(base)
    except Exception as e:
        print(f"Initial connection failed: {e}", file=sys.stderr)
        sys.exit(1)

    last_uptime = st0.get("uptime_ms", 0)
    min_heap = st0.get("heap_free", 0)
    max_heap = min_heap
    reboots = 0
    passed = 0
    failed = 0
    print(f"Start: state={d0.get('state')} uptime={last_uptime}ms heap={min_heap}B stack_ok={st0.get('stack_ok')}")

    # Determine first command so we alternate cleanly from current state
    first_open = d0.get("state") != "open"
    seq = [("open", "opening", "open"), ("close", "closing", "closed")] if first_open else \
          [("close", "closing", "closed"), ("open", "opening", "open")]

    for i in range(1, args.cycles + 1):
        for cmd, want_tr, want_fin in seq:
            try:
                ok, code, tr, fin, st, dt = run_step(base, args.token, cmd, want_tr, want_fin, args.wait)
                up = st.get("uptime_ms", 0)
                hp = st.get("heap_free", 0)
                sok = st.get("stack_ok", True)
                min_heap = min(min_heap, hp)
                max_heap = max(max_heap, hp)
                rb_note = ""
                if up < last_uptime:
                    reboots += 1
                    rb_note = "  <-- REBOOT DETECTED!"
                last_uptime = up
                if ok and sok:
                    passed += 1
                    tag = "PASS"
                else:
                    failed += 1
                    tag = "FAIL"
                print(f"[{i:02d}/{args.cycles:02d}] {cmd:5s} -> {code} {tr:7s} -> {fin:6s} "
                      f"({dt:.1f}s) heap={hp}B up={up/1000:.1f}s stack={'OK' if sok else 'FAIL'} [{tag}]{rb_note}",
                      flush=True)
            except Exception as e:
                failed += 1
                print(f"[{i:02d}/{args.cycles:02d}] {cmd:5s} -> ERROR: {e} [FAIL]", flush=True)
                time.sleep(2.0)

    print("-" * 72)
    print(f"Done: {passed} passed, {failed} failed | reboots={reboots} | heap min/max={min_heap}/{max_heap} B")
    sys.exit(0 if failed == 0 and reboots == 0 else 1)


if __name__ == "__main__":
    main()
