#!/usr/bin/env python3
"""Prints, as one JSON line every few seconds, how much of the GPU other programs are using:
{"others": 42.0, "self": 6.0}, in percent of the GPU's time.

"self" is the panel: the process that started this script. The compositor (Hyprland) is
left out of both, since it is busy drawing whatever everyone else draws, the panel included.

NVIDIA GPUs are read with `nvidia-smi pmon`. Other GPUs (AMD, Intel) are read from the DRM
statistics the kernel keeps for each open GPU file in /proc/<pid>/fdinfo.

Usage: gpuwatch.py [seconds between readings, default 3]
"""

import json
import os
import re
import shutil
import subprocess
import sys
import time

SELF = os.getppid()
COMPOSITORS = {"Hyprland", "Xwayland"}


def name(pid):
    try:
        with open(f"/proc/{pid}/comm") as f:
            return f.read().strip()
    except OSError:
        return ""


def nvidia():
    """Shader (SM) use per process, from one nvidia-smi sample."""
    out = subprocess.run(["nvidia-smi", "pmon", "-c", "1", "-s", "u"],
                         capture_output=True, text=True, timeout=10).stdout
    usage = {}
    for line in out.splitlines():
        if line.startswith("#"):
            continue
        cols = line.split()
        if len(cols) < 4 or not cols[1].isdigit():
            continue
        sm = cols[3]
        usage[int(cols[1])] = usage.get(int(cols[1]), 0.0) + (float(sm) if sm.replace(".", "").isdigit() else 0.0)
    return usage


def drm_busy():
    """Total nanoseconds each process has kept a GPU engine busy, from DRM fdinfo. Clients
    are counted once even when a process holds several files for them."""
    seen = set()
    busy = {}
    for pid in os.listdir("/proc"):
        if not pid.isdigit():
            continue
        try:
            fds = os.listdir(f"/proc/{pid}/fdinfo")
        except OSError:
            continue
        for fd in fds:
            try:
                with open(f"/proc/{pid}/fdinfo/{fd}") as f:
                    text = f.read()
            except OSError:
                continue
            client = re.search(r"^drm-client-id:\s*(\d+)", text, re.M)
            if not client or client.group(1) in seen:
                continue
            seen.add(client.group(1))
            ns = sum(int(v) for v in re.findall(r"^drm-engine-[\w-]+:\s*(\d+) ns", text, re.M))
            busy[int(pid)] = busy.get(int(pid), 0) + ns
    return busy


def main():
    interval = float(sys.argv[1]) if len(sys.argv) > 1 else 3.0
    use_nvidia = shutil.which("nvidia-smi") is not None
    previous, previous_at = (None, None) if use_nvidia else (drm_busy(), time.monotonic())
    while True:
        if use_nvidia:
            try:
                usage = nvidia()
            except (OSError, subprocess.SubprocessError):
                usage = {}
        else:
            time.sleep(interval)
            now, now_at = drm_busy(), time.monotonic()
            elapsed = max(now_at - previous_at, 1e-3) * 1e9
            # Busy time can exceed wall time when several engines work at once.
            usage = {pid: min(100.0, 100 * (ns - previous.get(pid, ns)) / elapsed) for pid, ns in now.items()}
            previous, previous_at = now, now_at
        others = sum(v for pid, v in usage.items() if pid != SELF and name(pid) not in COMPOSITORS)
        print(json.dumps({"others": round(min(others, 100.0), 1), "self": usage.get(SELF, 0.0)}), flush=True)
        if use_nvidia:
            # pmon itself takes about a second to sample.
            time.sleep(max(0.0, interval - 1))


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, BrokenPipeError):
        pass
