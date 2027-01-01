#!/usr/bin/env python3
"""Runs the game's tests and says which passed. GitHub runs it on every pull request (.github/workflows/tests.yml).

  python3 tools/run_tests.py                 all that can be run without anybody there
  python3 tools/run_tests.py setups tester   just those
  python3 tools/run_tests.py --jobs 3        three at a time (Linux only: each needs its own saved files)

Godot is the one in GODOT, or "godot", or the usual place on a Mac. Open the project in it once first, or run it with --import.

A test passes if it ends with no error, says FAIL nowhere, and has no SCRIPT ERROR: after one of those the rest of that function never ran,
so the test can say that all's well when it isn't. One that fails is run once more by itself before it counts.
"""
import argparse
import concurrent.futures
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
MAC_GODOT = "/Applications/Godot.app/Contents/MacOS/Godot"
LONGEST = 900  # seconds

# Never run from here, and why.
BY_HAND = {
    "designer_cloud": "uses the live database",
    "room_firestore": "uses the live database",
    "rtc_browser": "needs a web browser",
    "render_sound": "makes a sound file to listen to",
}
# These need the WebRTC add-on, which comes for Windows and Mac only.
NOT_ON_LINUX = ["outdoor_rooms", "rtc_loopback", "session_browser"]
# How many checks fail already. Take a test out of here once it's put right: fewer than this is reported too.
KNOWN = {"designer_input": 2, "layouts": 3}


def find_godot():
    for path in (os.environ.get("GODOT"), shutil.which("godot"), MAC_GODOT):
        if path and pathlib.Path(path).exists():
            return path
    sys.exit("Can't find Godot: set GODOT to where it is.")


def run(godot, name, logs):
    script = ROOT / "tools" / f"{name}_test.gd"
    text = script.read_text(encoding="utf-8")
    own = []
    if "--desktop" in text.split("extends", 1)[0]:  # (its notes say that it runs the game itself)
        own += ["--desktop", "--no-update"]
    env = dict(os.environ)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as place:
        if "--liveries-dir" in text:
            own.append(f"--liveries-dir={place}/{name}_test_liveries")
        if sys.platform.startswith("linux"):
            env["XDG_DATA_HOME"] = place
        command = [godot, "--headless", "--xr-mode", "off", "--fixed-fps", "60", "--path", str(ROOT), "--script", f"res://tools/{name}_test.gd"]
        if own:
            command += ["--"] + own
        began = time.time()
        try:
            done = subprocess.run(command, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=LONGEST)
            out, code = done.stdout.decode("utf-8", "replace"), done.returncode
        except subprocess.TimeoutExpired as late:
            out, code = (late.stdout or b"").decode("utf-8", "replace"), None
    (logs / f"{name}.log").write_text(out, encoding="utf-8")
    failed = re.findall(r"^\s*FAIL\b(?!ED).*$", out, re.M)
    broke = re.findall(r"^SCRIPT ERROR:.*(?:\n\s+at:.*)?", out, re.M)
    known = KNOWN.get(name, 0)
    wrong = [] if len(failed) <= known else failed
    wrong += sorted(set(broke))
    if code is None:
        wrong.append(f"still going after {LONGEST // 60} minutes")
    elif code != 0 and not failed:
        wrong.append(f"ended with {code}")
    note = f"{len(failed)} known failures" if known and len(failed) == known else ""
    if len(failed) < known:
        note = f"only {len(failed)} of {known} known failures now: change KNOWN in run_tests.py"
    return name, wrong, note, time.time() - began


def main():
    say = argparse.ArgumentParser(description="Runs the game's tests.")
    say.add_argument("names", nargs="*", help="which (setups for tools/setups_test.gd): all of them if none are given")
    say.add_argument("--jobs", type=int, default=1, help="how many at a time")
    say.add_argument("--logs", default=None, help="where to keep what each one said")
    asked = say.parse_args()
    godot = find_godot()
    every = sorted(p.name[: -len("_test.gd")] for p in (ROOT / "tools").glob("*_test.gd"))
    names = [n.removesuffix("_test") for n in asked.names]
    for name in names:
        if name not in every:
            sys.exit(f"There's no tools/{name}_test.gd")
        if name in BY_HAND:
            sys.exit(f"{name} isn't run from here: it {BY_HAND[name]}")
    if not names:
        names = [n for n in every if n not in BY_HAND and not (sys.platform.startswith("linux") and n in NOT_ON_LINUX)]
        left = [n for n in every if n not in names]
        print("Not run: " + ", ".join(left), flush=True)
    jobs = asked.jobs if sys.platform.startswith("linux") else 1
    logs = pathlib.Path(asked.logs or tempfile.mkdtemp(prefix="tests_"))
    logs.mkdir(parents=True, exist_ok=True)
    # A name of its own keeps the tests away from the player's saved files.
    override = ROOT / "override.cfg"
    if override.exists():
        sys.exit("There's an override.cfg here already: move it out of the way first.")
    override.write_text('[application]\n\nconfig/name="RC Track Sim dev"\n', encoding="utf-8")
    bad = []
    try:
        with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
            for name, wrong, note, took in pool.map(lambda n: run(godot, n, logs), names):
                print(f"{'FAIL' if wrong else 'ok  '}  {name}  {took:.0f}s{'  (' + note + ')' if note else ''}", flush=True)
                for line in wrong[:12]:
                    print("        " + line.strip().replace("\n", "\n        "), flush=True)
                if wrong:
                    bad.append(name)
        # One that failed gets another go by itself: a few measure how long things take, and a busy computer puts them out.
        for name in list(bad) if len(names) > 1 else []:
            _, wrong, _, took = run(godot, name, logs)
            print(f"{'FAIL' if wrong else 'ok  '}  {name} again, by itself  {took:.0f}s", flush=True)
            if not wrong:
                bad.remove(name)
    finally:
        override.unlink()
    print(f"\n{len(names) - len(bad)} of {len(names)} passed. What each one said is in {logs}")
    if bad:
        sys.exit("Failed: " + ", ".join(bad))


if __name__ == "__main__":
    main()
