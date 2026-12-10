#!/usr/bin/env python3
"""Drives the app with Maestro, one flow per section of a steps file, and prints what is on
screen when a flow ends or fails.

    run-steps.py <steps file> <device udid> <out dir>

The steps file has `## name` lines that start a flow (sign-up, login, ...), `#` comments, and
one Maestro command per line in flow syntax (for example `tapOn: "Sign in"`). A line that starts
with `? ` is optional: `optional: true` is added to it, so its failure is noted and ignored.
${VAR} is replaced from the environment. A failing flow does not stop the later ones.

Printing the visible elements after every flow makes a run readable from the CI log alone,
which is how these flows are written and debugged.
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


def make_optional(cmd):
    key, _, val = cmd.partition(":")
    val = val.strip()
    if val.startswith("{"):
        return f"{key}: {{optional: true, {val[1:]}"
    if val:
        return f"{key}: {{text: {val}, optional: true}}"
    return cmd  # bare command (hideKeyboard, back, ...): leave as is


def screen():
    """Condensed view of the screen: one line per element with a label, text, value or id."""
    try:
        raw = subprocess.run(["maestro", "--device", udid, "hierarchy"], capture_output=True, text=True, timeout=180).stdout
        tree = json.loads(raw[raw.index("{"):])
    except Exception as e:  # noqa: BLE001
        return [f"(no hierarchy: {e})"]
    seen, lines = set(), []

    def walk(n):
        a = n.get("attributes", {})
        parts = [a.get(k, "") for k in ("accessibilityText", "text", "hintText", "resource-id", "value")]
        parts = [p for p in parts if p and p.strip()]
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


def run_flow(name, cmds, idx):
    path = os.path.join(out, f"{idx:02d}-{re.sub(r'[^a-z0-9]+', '-', name.lower()).strip('-')}.yaml")
    with open(path, "w") as f:
        f.write(f"appId: {app_id}\n---\n" + "".join(f"- {c}\n" for c in cmds))
    t = time.time()
    for attempt in range(2):
        r = subprocess.run(["maestro", "--device", udid, "test", "--no-ansi", path], capture_output=True, text=True, timeout=1800)
        # Maestro's XCTest driver sometimes fails to start on the slow simulator; that is not a test result.
        if "iOS driver not ready" not in r.stdout + r.stderr:
            break
        print("    (Maestro's iOS driver did not start; trying the flow again)", flush=True)
    secs = time.time() - t
    lines = [l for l in (r.stdout + r.stderr).splitlines() if l.strip()]
    # Maestro prints one line per command with its outcome; keep those, hide the password.
    for l in lines[-120:]:
        if os.environ.get("CI_PASS"):
            l = l.replace(os.environ["CI_PASS"], "***")
        print("    " + l)
    print(f"  -> {'PASS' if r.returncode == 0 else 'FAIL'} in {secs:.0f}s", flush=True)
    subprocess.run(["xcrun", "simctl", "io", udid, "screenshot", path.replace(".yaml", ".png")], capture_output=True)
    print("  screen now:")
    for l in screen()[:80]:
        print("    . " + l)
    return r.returncode == 0


sections, name, cmds = [], None, []
for raw in open(steps_file):
    line = raw.rstrip("\n")
    if not line.strip() or (line.startswith("#") and not line.startswith("## ")):
        continue
    if line.startswith("## "):
        if name:
            sections.append((name, cmds))
        name, cmds = line[3:].strip(), []
        continue
    line = expand(line)
    cmds.append(make_optional(line[2:]) if line.startswith("? ") else line)
if name:
    sections.append((name, cmds))

host = os.environ.get("VAULTDRIVE_HOST", "drive.ranlab.dev")


def reachable():
    r = subprocess.run(["curl", "-s", "-o", "/dev/null", "-w", "%{http_code}", "-m", "10",
                        f"https://{host}/api/core/v4/tests/ping"], capture_output=True, text=True)
    return r.stdout.strip() == "200"


def wait_reachable(limit=900):
    """Packets between the CI runner and the server are sometimes lost for minutes at a time
    (nothing reaches the server). Wait it out with backoff, and log what the runner sees."""
    if reachable():
        return True
    ip = subprocess.run(["curl", "-s", "-m", "10", "https://ifconfig.me"], capture_output=True, text=True).stdout.strip()
    print(f"  !! {host} unreachable from this runner (egress IP {ip or 'unknown'}) at {time.strftime('%H:%M:%S', time.gmtime())} UTC", flush=True)
    v = subprocess.run(["curl", "-sv", "-o", "/dev/null", "-m", "15", f"https://{host}/api/core/v4/tests/ping"],
                       capture_output=True, text=True).stderr
    for l in v.splitlines()[:12]:
        print("     " + l, flush=True)
    t, delay = time.time(), 10
    while time.time() - t < limit:
        time.sleep(delay)
        if reachable():
            print(f"  !! reachable again after {time.time() - t:.0f}s", flush=True)
            return True
        delay = min(delay * 2, 120)
    print(f"  !! still unreachable after {limit}s", flush=True)
    return False


only = os.environ.get("ONLY_FLOWS")
results = []
for i, (name, cmds) in enumerate(sections):
    if only and name not in only.split(","):
        continue
    print(f"\n######## {name}", flush=True)
    wait_reachable()
    ok = run_flow(name, cmds, i)
    # A flow that failed while the server was unreachable says nothing about the app: run it again
    # once the connection is back. Sign-up is not repeated (the account may already exist).
    if not ok and name != "Sign up" and not reachable():
        print("  (the server became unreachable during this flow; running it again)", flush=True)
        if wait_reachable():
            ok = run_flow(name, cmds, i)
    results.append((name, ok))

print("\n======== results")
with open(os.path.join(out, "results.md"), "w") as f:
    f.write("| Flow | Result |\n|---|---|\n")
    for name, ok in results:
        print(f"{'PASS' if ok else 'FAIL'}  {name}")
        f.write(f"| {name} | {'pass' if ok else 'fail'} |\n")
sys.exit(0 if results and all(ok for _, ok in results) else 1)
