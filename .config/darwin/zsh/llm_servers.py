"""Status and process checks for the two local Splash zsh launchers (macOS)."""

import http.client
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time
from typing import NamedTuple


class Server(NamedTuple):
    port: int
    model: str
    key: str


SERVERS = {
    "inkling": Server(8089, "TokenAI-zer/Inkling-2-Mini-Uncensored-oQ6-mtp", ".omlx/inkling-api-key"),
    "qwen4": Server(8092, "vanch007/Qwen4-35B-A3B-Uncensored-oQ6e-mtp", ".local/state/omlx-qwen4/api-key"),
}


def listener(server):
    """Return (PID, process identity) or None. A port or stale lock alone is not ownership."""
    port = server.port
    proc = subprocess.run(["/usr/sbin/lsof", "-nP", f"-iTCP:{port}", "-sTCP:LISTEN", "-Fpun"],
                          capture_output=True, text=True, timeout=5)
    if proc.returncode == 1 and not proc.stdout and not proc.stderr:
        return None
    fields = proc.stdout.splitlines()
    pids = [int(x[1:]) for x in fields if x.startswith("p")]
    if (proc.returncode or len(pids) != 1 or pids[0] <= 1 or f"u{os.getuid()}" not in fields
            or [x for x in fields if x.startswith("n")] != [f"n127.0.0.1:{port}"]):
        raise ValueError(f"cannot verify a single local listener owned by you on :{port}")
    pid = pids[0]
    lock = Path.home() / f"Library/Application Support/Splash/runtime/serve-{port}.lock"
    try:
        record = json.loads(lock.read_text())
    except FileNotFoundError:
        raise ValueError(f"PID {pid} occupies :{port}; not a verified Splash server") from None
    if not isinstance(record, dict) or any(record.get(k) != v for k, v in
            {"pid": pid, "host": "127.0.0.1", "port": port, "model": server.model}.items()):
        raise ValueError(f"port :{port} is occupied; no matching Splash lock")
    ident = subprocess.check_output(["/bin/ps", "-ww", "-p", str(pid), "-o", "lstart=,command="],
                                    text=True, timeout=3).strip()
    if not all(s in f" {ident} " for s in (" -m server.server ", f" --model {server.model} ", f" --port {port} ")):
        raise ValueError(f"PID {pid} does not match the expected Splash command")
    return pid, ident


def status(server):
    # Call only after verifying the listener. No proxy, redirects, or secret in argv.
    conn = http.client.HTTPConnection("127.0.0.1", server.port, timeout=3)
    try:
        key = (Path.home() / server.key).read_text().strip()
        if not key or not key.isascii() or not key.isprintable() or any(c.isspace() for c in key):
            raise ValueError("missing or malformed local bearer key")
        conn.request("GET", "/status", headers={"Authorization": "Bearer " + key})
        res = conn.getresponse()
        if res.status != 200:
            raise ValueError(f"/status returned HTTP {res.status}")
        data = json.loads(res.read(2_000_000))
    finally:
        conn.close()
    if not isinstance(data, dict) or not isinstance(data.get("active_requests"), list):
        raise ValueError("/status did not report active requests")
    weights = data.get("weights")
    state = "unknown"
    if isinstance(weights, dict):
        if weights.get("restoring") is True:
            state = "restoring"
        elif isinstance(weights.get("released"), bool):
            state = "released" if weights["released"] else "resident"
    return len(data["active_requests"]), state


def manage(action, name, server):
    owner = listener(server)
    if not owner:
        if action == "status":
            print(f"{name:<9} :{server.port}  not listening")
        elif action == "start":
            print(name + "-server")  # Only stdout from preflight is the allowlisted launcher name.
        else:
            print(f"{name} is not listening on :{server.port}; nothing stopped.")
        return
    pid, _ = owner
    active, weights = status(server)
    if action == "status":
        print(f"{name:<9} :{server.port}  listening  PID {pid}  weights={weights}  requests={active}  {server.model}")
    elif action == "start":
        print(f"{name} already running on :{server.port} (PID {pid}).", file=sys.stderr)
    else:
        if active:
            raise ValueError(f"{active} active request(s); wait and retry")
        if listener(server) != owner:
            raise ValueError("listener changed during verification; not stopping it")
        os.kill(pid, signal.SIGTERM)
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            try:
                os.kill(pid, 0)
            except ProcessLookupError:
                print(f"Stopped {name} (PID {pid}).")
                return
            time.sleep(0.1)
        raise ValueError(f"sent TERM to PID {pid}; exit not confirmed (no force-kill)")


def main(args):
    if args == ["status"]:
        names = SERVERS
    elif len(args) == 2 and args[0] in ("start", "stop", "status") and args[1] in SERVERS:
        names = [args[1]]
    else:
        print("Usage: llm status [inkling|qwen4] | llm start|stop inkling|qwen4", file=sys.stderr)
        return 2
    result = 0
    for name in names:
        try:
            manage(args[0], name, SERVERS[name])
        except (OSError, ValueError, http.client.HTTPException, subprocess.SubprocessError) as error:
            print(f"{name} :{SERVERS[name].port}: {error}", file=sys.stderr)
            result = 1
    return result


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
