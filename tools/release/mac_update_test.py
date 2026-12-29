"""Tries the Mac copy's updates, on a Mac: an installed copy meets a pretend
release on this computer, first one with new game data and a changed track, then
one with a whole new program, and last a damaged one, which must change nothing.

    python3 tools/release/mac_update_test.py --build build/mac --logs shots

It clears the copy's own settings folder, so it's for GitHub's Mac, not a player's.
"""

import argparse
import functools
import http.server
import json
import os
import shutil
import subprocess
import sys
import threading
import time

import track_packs
from build_mac import APP, ZIP, seal
from build_release import sha256

USER = os.path.expanduser("~/Library/Application Support/Godot/app_userdata/" + APP)
failures = 0


def check(what, ok):
    global failures
    failures += not ok
    print(("ok    " if ok else "FAIL  ") + what, flush=True)


def altered(pack, to, changes):
    """The pack again, with some of its files changed."""
    f, head, files = track_packs._read(pack)

    def data(name):
        f.seek(files[name][0])
        return f.read(files[name][1])

    track_packs._write(to, head, [(n, lambda n=n: changes.get(n) or data(n)) for n in files])
    f.close()


def inside(pack, name):
    f, _head, files = track_packs._read(pack)
    f.seek(files[name][0])
    got = json.loads(f.read(files[name][1]))
    f.close()
    return got


def info(path, file):
    return {"file": file, "sha256": sha256(path), "size": os.path.getsize(path)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", required=True)
    ap.add_argument("--logs", required=True)
    a = ap.parse_args()
    build, logs = os.path.abspath(a.build), os.path.abspath(a.logs)
    work = os.path.join(os.path.dirname(build), "update-test")
    shutil.rmtree(work, ignore_errors=True)
    web = os.path.join(work, "web")
    os.makedirs(web)
    subprocess.run(["ditto", "-x", "-k", os.path.join(build, ZIP), work], check=True)
    app = os.path.join(work, APP + ".app")
    folder = os.path.join(app, "Contents", "MacOS")
    exe = os.path.join(folder, os.listdir(folder)[0])
    shutil.rmtree(USER, ignore_errors=True)
    os.makedirs(USER)

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(http.server.SimpleHTTPRequestHandler, directory=web))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    url = "http://127.0.0.1:%d/" % server.server_port

    def run(name, seconds=300):
        path = os.path.join(logs, "update-%s.log" % name)
        with open(path, "w") as log:
            try:
                code = subprocess.run([exe, "--", "--desktop", "--quit-in=5", "--update-url=" + url], stdout=log, stderr=log, timeout=seconds).returncode
            except subprocess.TimeoutExpired:
                code = "still running"
        with open(path, errors="replace") as log:
            text = log.read()
        print("--- %s: %s" % (name, code))
        print("\n".join(x for x in text.splitlines() if x.startswith(("RC Track", "Track", "Program", "Version"))), flush=True)
        return code, text

    with open(os.path.join(build, "release-mac.json")) as f:
        real = json.load(f)
    game = os.path.join(build, "game-mac.pck")
    version = inside(game, "version.json")
    packs = inside(game, "data/track_packs.json")

    def publish(release):
        with open(os.path.join(web, "release-mac.json"), "w") as f:
            json.dump(release, f)

    # The same version: nothing to do.
    publish(real)
    code, text = run("same")
    check("the same version changes nothing", code == 0 and "RC Track Designer version " + real["version"] in text and not os.path.exists(USER + "/updates/game.pck"))

    # New game data, and one track changed.
    track = min(real["track_packs"], key=lambda t: real["track_packs"][t]["size"] if not t.endswith(".json") else 1 << 40)
    new = {"version": "900.0.0", "exe": version["exe"], "tracks_id": "pretend"}
    now = dict(packs["now"], **{track: "changed"})
    altered(game, os.path.join(web, "game-mac.pck"), {
        "version.json": json.dumps(new).encode(),
        "data/track_packs.json": json.dumps({"now": now, "known": packs["known"]}).encode()})
    pack = track_packs.file_name(track, "mac-")
    shutil.copyfile(os.path.join(build, pack), os.path.join(web, pack))
    data = dict(real, version="900.0.0", game=info(os.path.join(web, "game-mac.pck"), "game-mac.pck"),
                track_packs=dict(real["track_packs"], **{track: dict(real["track_packs"][track], id="changed")}))
    publish(dict(data, game=dict(data["game"], sha256="0" * 64)))
    code, text = run("damaged-data")
    check("damaged data isn't used", code == 0 and "RC Track Designer version " + real["version"] in text)
    publish(data)
    code, text = run("data")
    check("new game data is used", code == 0 and "RC Track Designer version 900.0.0" in text)
    check("only the changed track (%s) came" % track, "Track downloaded: " + track in text and text.count("Track downloaded") == 1 and "Track packs: 1 loaded" in text)
    code, text = run("data-again")
    check("and nothing's downloaded twice", code == 0 and "version 900.0.0" in text and "Track downloaded" not in text and "Track packs: 1 loaded" in text)

    # A whole new program.
    stage = os.path.join(work, "stage")
    os.makedirs(stage)
    fresh = os.path.join(stage, APP + ".app")
    subprocess.run(["ditto", app, fresh], check=True)
    newer = {"version": "901.0.0", "exe": version["exe"] + 1, "tracks_id": version["tracks_id"]}
    altered(game, os.path.join(fresh, "Contents", "Resources", APP + ".pck"), {"version.json": json.dumps(newer).encode()})
    seal(fresh, os.path.join(web, ZIP))
    shutil.rmtree(stage)
    program = dict(real, version="901.0.0", exe=newer["exe"], program=info(os.path.join(web, ZIP), ZIP))
    publish(dict(program, program=dict(program["program"], sha256="0" * 64)))
    code, text = run("damaged-program")
    check("a damaged program isn't installed", code == 0 and "Program update stopped" in text and "version 900.0.0" in text)
    publish(program)
    code, text = run("program", 600)
    check("the old one closes", code == 0 and "Program update: 901.0.0" in text and "stopped" not in text)
    # `open` started the new one, which closes by itself after 5 seconds.
    time.sleep(3)
    started = subprocess.run(["pgrep", "-f", app], capture_output=True, text=True).stdout.split()
    check("and the new one is started", bool(started))
    end = time.time() + 180
    while time.time() < end and subprocess.run(["pgrep", "-f", app], capture_output=True).returncode == 0:
        time.sleep(1)
    check("which closes too", time.time() < end)
    got = inside(os.path.join(app, "Contents", "Resources", APP + ".pck"), "version.json")
    check("the program in its place is the new one", got["version"] == "901.0.0")
    check("still properly signed", subprocess.run(["codesign", "--verify", "--deep", "--strict", app]).returncode == 0)
    code, text = run("program-again")
    check("it starts, and doesn't update again", code == 0 and "RC Track Designer version 901.0.0" in text and "Program update" not in text)
    check("nothing's left behind", not [f for f in os.listdir(work) if f.endswith((".old", ".new"))] and not os.path.exists(USER + "/program"))
    server.shutdown()
    shutil.rmtree(work)
    print("%d failures" % failures)
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
