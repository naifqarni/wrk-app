#!/usr/bin/env python3
"""Drives the app with Maestro one command at a time and prints what is on screen after each one.

    run-steps.py <steps file> <device udid> <out dir>

The steps file has one Maestro command per line in flow syntax (for example `tapOn: "Sign in"`),
`## name` lines that start a flow (sign-up, login, ...), and `#` comments. A line that starts
with `? ` is optional: its failure is noted and ignored. When a required step fails, the rest of
that flow is skipped and the next flow starts. ${VAR} is replaced from the environment.

Printing the visible labels after every step makes a run readable from the CI log alone, which
is how these flows are written and debugged.
"""
import json
import os
import re
import subprocess
import sys
import time

steps_file, udid, out = sys.argv[1:4]
app_id = os.environ.get("APP_ID", "ch.protonmail.drive")
os.makedirs(out, exist_ok=True)


def expand(s):
    return re.sub(r"\$\{(\w+)\}", lambda m: os.environ.get(m.group(1), ""), s)


def labels():
    """Condensed view of the screen: one line per element that has a label, text or id."""
    try:
        raw = subprocess.run(["maestro", "--device", udid, "hierarchy"], capture_output=True, text=True, timeout=120).stdout
        tree = json.loads(raw[raw.index("{"):])
    except Exception as e:  # noqa: BLE001
        return [f"(no hierarchy: {e})"]
    seen, lines = set(), []

    def walk(n):
        a = n.get("attributes", {})
        parts = [a.get(k, "") for k in ("accessibilityText", "text", "hintText", "resource-id", "value")]
        parts = [p for p in parts if p]
        if parts:
            line = " | ".join(dict.fromkeys(parts))
            if a.get("enabled") == "false":
                line += " (disabled)"
            if line not in seen:
                seen.add(line)
                lines.append(line + "  @" + a.get("bounds", ""))
        for c in n.get("children", []):
            walk(c)

    walk(tree)
    return lines


def run(cmd, name):
    flow = f"appId: {app_id}\n---\n- {expand(cmd)}\n"
    path = os.path.join(out, "step.yaml")
    with open(path, "w") as f:
        f.write(flow)
    r = subprocess.run(["maestro", "--device", udid, "test", path], capture_output=True, text=True, timeout=600)
    ok = r.returncode == 0
    if not ok:
        tail = (r.stdout + r.stderr).strip().splitlines()[-6:]
        print("      " + "\n      ".join(tail))
    return ok


results, flow, flow_ok, n = [], None, True, 0
for raw in open(steps_file):
    line = raw.rstrip("\n")
    if not line.strip() or (line.startswith("#") and not line.startswith("## ")):
        continue
    if line.startswith("## "):
        if flow:
            results.append((flow, flow_ok))
        flow, flow_ok = line[3:].strip(), True
        print(f"\n######## {flow}", flush=True)
        continue
    if not flow_ok:
        continue
    optional = line.startswith("? ")
    cmd = line[2:] if optional else line
    n += 1
    t = time.time()
    ok = run(cmd, flow)
    print(f"[{'ok' if ok else ('skip' if optional else 'FAIL')}] {n:03d} {cmd}  ({time.time() - t:.0f}s)", flush=True)
    subprocess.run(["xcrun", "simctl", "io", udid, "screenshot", os.path.join(out, f"{n:03d}.png")], capture_output=True)
    if not ok or os.environ.get("DUMP_EVERY_STEP") == "1" or cmd.startswith(("tapOn", "launchApp", "back", "scroll")):
        for l in labels()[:80]:
            print("      . " + l)
    if not ok and not optional:
        flow_ok = False
if flow:
    results.append((flow, flow_ok))

print("\n======== results")
with open(os.path.join(out, "results.md"), "w") as f:
    f.write("| Flow | Result |\n|---|---|\n")
    for name, ok in results:
        print(f"{'PASS' if ok else 'FAIL'}  {name}")
        f.write(f"| {name} | {'pass' if ok else 'fail'} |\n")
sys.exit(0 if results and all(ok for _, ok in results) else 1)
