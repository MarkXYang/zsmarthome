#!/usr/bin/env python3
"""Interactive & one-shot remote zensh> shell over Wi-Fi (HTTP POST /api/shell).

Usage:
  Interactive:
    python3 devices/garage-door/scripts/wifi_shell.py 10.0.0.15 -t '<token>'

  One-shot command:
    python3 devices/garage-door/scripts/wifi_shell.py 10.0.0.15 -t '<token>' "wifi status"
"""

import argparse
import sys
import urllib.error
import urllib.request

try:
    import readline  # noqa: F401 - enables arrow-key history in input()
except ImportError:
    pass


def run_cmd(host: str, token: str, cmd: str, timeout: float = 6.0) -> int:
    url = f"http://{host}/api/shell"
    if token:
        url += f"?t={token}"
    req = urllib.request.Request(
        url,
        data=cmd.encode("utf-8"),
        method="POST",
        headers={"Content-Type": "text/plain"},
    )
    if token:
        req.add_header("Authorization", f"Bearer {token}")
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            out = resp.read().decode("utf-8", errors="replace")
            if out:
                sys.stdout.write(out)
                if not out.endswith("\n"):
                    sys.stdout.write("\n")
            return 0
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace").strip()
        print(f"[error] HTTP {e.code}: {body or e.reason}", file=sys.stderr)
        return 1
    except Exception as e:
        print(f"[error] {e}", file=sys.stderr)
        return 1


def main() -> int:
    ap = argparse.ArgumentParser(description="Remote zensh> shell over Wi-Fi")
    ap.add_argument("host", help="Device IP or .local hostname (e.g. 10.0.0.15)")
    ap.add_argument("-t", "--token", default="", help="Auth token (if configured via `door token`)")
    ap.add_argument("cmd", nargs="*", help="Optional single command to execute and exit")
    args = ap.parse_args()

    host = args.host.strip().removeprefix("http://").removeprefix("https://").rstrip("/")

    if args.cmd:
        return run_cmd(host, args.token, " ".join(args.cmd))

    print(f"Connected to zensh@{host} over Wi-Fi (type 'exit' or Ctrl-D to quit).")
    while True:
        try:
            line = input(f"zensh@{host}> ").strip()
        except (EOFError, KeyboardInterrupt):
            print()
            return 0
        if not line:
            continue
        if line in ("exit", "quit"):
            return 0
        run_cmd(host, args.token, line)


if __name__ == "__main__":
    raise SystemExit(main())
