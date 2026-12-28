"""Builds a release of RC Track Designer: the files the in-game updater
(scripts/boot.gd) downloads, and the zip for a fresh install.

    python tools/release/build_release.py --godot PATH_TO_GODOT --version 0.2.0 [--out build/release]

Writes to the output folder:
    track-<name>.pck    each track by itself, which is what an update downloads
                        (cut from the export preset "Tracks" by track_packs.py)
    game.pck            everything else (export preset "Windows Desktop")
    release.json        version, "exe" generation, sizes and SHA-256 of them all
    manifest.json       what versions before 0.9.1 read. They can't replace the
                        program itself, so once "exe" is past 1 it leads them to
                        0.9.1's game data (bridge.pck), which can: --bridge is a
                        folder with that release's manifest.json and game.pck
    RC-Track-Sim-windows.zip   exe + game.pck + tracks.pck (all of them in one)
                        + WebRTC DLL + licences

version.json is written with the version and the tracks' id (the git hash of
tracks/) for the build, and data/track_packs.json with each track's id, now and
in every release so far (from the git tags, which must be here). Then both are
put back as they were. The "exe" generation comes
from the committed version.json: bump it there when a release needs a fresh
download (new Godot version, a changed GDExtension, project settings).

The game's shaders are built here and shipped (the "shader_baker" option of the
Windows preset), so a player's first start has fewer to build. Building them can crash
Godot's Windows builds: addons/shader_crash_fix deals with the rest. Baking
needs a running renderer, so the game is exported with a window: on a machine
without a screen, run this under xvfb-run with a software Vulkan driver.

GitHub Actions runs this (.github/workflows/release.yml); it also runs locally.
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import zipfile

import track_packs

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
EXE_NAME = "RC Track Sim.exe"
DLL = "addons/webrtc_native/lib/libwebrtc_native.windows.template_release.x86_64.dll"
CRASH_FIX = "shader_crash_fix.windows.x86_64.dll"  # addons/shader_crash_fix
LICENCES = [
    ("LICENSE", "LICENSE"),
    ("THIRD_PARTY_NOTICES.md", "THIRD_PARTY_NOTICES.md"),
    ("assets/fonts/OFL-Rajdhani.txt", "licences/OFL-Rajdhani.txt"),
    ("assets/textures/wood_floor/LICENSE.txt", "licences/LICENSE.wood_floor.txt"),
]


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def godot(exe, *args, window=False):
    how = ["--audio-driver", "Dummy", "--xr-mode", "off"] if window else ["--headless"]
    cmd = [exe, *how, "--path", ROOT, *args]
    print("+", " ".join(cmd), flush=True)
    result = subprocess.run(cmd)
    if result.returncode != 0:
        sys.exit("Godot failed: %d" % result.returncode)


def check_shaders(pack):
    """Godot only warns when it couldn't bake the shaders: make that an error."""
    with open(pack, "rb") as f:
        data = f.read()
    count = len(set(re.findall(rb"shader_cache/(\w+/\w+/\w+)\.vulkan\.cache", data)))
    print("Shaders baked:", count)
    if count < 80 or b"shader_cache/SceneForwardClusteredShaderRD/" not in data:
        sys.exit("The shaders weren't baked (is there a Vulkan driver and a screen?)")


def tracks_id():
    try:
        return subprocess.check_output(["git", "rev-parse", "HEAD:tracks"], cwd=ROOT, text=True).strip()
    except Exception:
        return ""


def write_json(path, data):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2)


def bridge(folder, out):
    """The manifest for versions before 0.9.1; copies its game data to bridge.pck."""
    with open(os.path.join(folder, "manifest.json"), encoding="utf-8") as f:
        old = json.load(f)
    pack = os.path.join(folder, "game.pck")
    if int(old["exe"]) != 1 or sha256(pack) != old["game"]["sha256"]:
        sys.exit("--bridge: not a release for the first program")
    shutil.copyfile(pack, os.path.join(out, "bridge.pck"))
    # No tracks: theirs do until the new program brings its own.
    return {"version": old["version"], "exe": 1, "game": {**old["game"], "file": "bridge.pck"}}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--bridge", help="folder with 0.9.1's manifest.json and game.pck (needed once exe is past 1)")
    ap.add_argument("--out", default=os.path.join(ROOT, "build", "release"))
    a = ap.parse_args()
    out = os.path.abspath(a.out)
    if os.path.isdir(out):
        shutil.rmtree(out)
    os.makedirs(out)

    version_path = os.path.join(ROOT, "version.json")
    with open(version_path, "rb") as f:
        committed = f.read()
    exe_gen = int(json.loads(committed).get("exe", 1))
    if exe_gen > 1 and not a.bridge:
        sys.exit("--bridge is needed: without it, versions before 0.9.1 can't update")
    tid = tracks_id()
    ids = track_packs.tree(ROOT)
    known = track_packs.past(ROOT)
    if not ids or not known:
        sys.exit("The release tags are needed (git fetch --tags): without them, players would download every track again")
    known[tid] = ids
    packs_path = os.path.join(ROOT, "data", "track_packs.json")
    with open(packs_path, "rb") as f:
        packs_committed = f.read()

    try:
        tracks = os.path.join(out, "tracks.pck")
        godot(a.godot, "--export-pack", "Tracks", tracks)
        packs = track_packs.split(tracks, ids, out, ROOT)
        with open(packs_path, "w", encoding="utf-8", newline="\n") as f:
            json.dump({"now": ids, "known": known}, f)
        with open(version_path, "w", encoding="utf-8", newline="\n") as f:
            json.dump({"version": a.version, "exe": exe_gen, "tracks_id": tid}, f)
            f.write("\n")
        stage = os.path.join(out, "RC-Track-Sim")
        os.makedirs(stage)
        godot(a.godot, "--export-release", "Windows Desktop", os.path.join(stage, EXE_NAME), window=True)
    finally:
        with open(version_path, "wb") as f:
            f.write(committed)
        with open(packs_path, "wb") as f:
            f.write(packs_committed)

    game = os.path.join(out, "game.pck")
    shutil.copyfile(os.path.join(stage, EXE_NAME[:-4] + ".pck"), game)
    check_shaders(game)
    shutil.move(tracks, os.path.join(stage, "tracks.pck"))
    dll = os.path.join(stage, os.path.basename(DLL))
    if not os.path.exists(dll):
        shutil.copyfile(os.path.join(ROOT, DLL), dll)
    if not os.path.exists(os.path.join(stage, CRASH_FIX)):
        sys.exit(CRASH_FIX + " is missing from the build")
    for src, dst in LICENCES:
        os.makedirs(os.path.dirname(os.path.join(stage, dst)) or stage, exist_ok=True)
        shutil.copyfile(os.path.join(ROOT, src), os.path.join(stage, dst))
    for f in os.listdir(os.path.join(ROOT, "addons", "webrtc_native")):
        if f.startswith("LICENSE."):
            shutil.copyfile(os.path.join(ROOT, "addons", "webrtc_native", f), os.path.join(stage, "licences", f))

    manifest = {
        "version": a.version,
        "exe": exe_gen,
        "game": {"file": "game.pck", "sha256": sha256(game), "size": os.path.getsize(game)},
        # Not "tracks": before 0.55.0 that was one pack with them all, and boot.gd
        # would download it. Without it, it gets the game, which gets the tracks.
        "track_packs": packs,
        "full": "RC-Track-Sim-windows.zip",
    }
    zip_path = os.path.join(out, manifest["full"])
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as z:
        for base, _dirs, files in os.walk(stage):
            for name in files:
                full = os.path.join(base, name)
                z.write(full, os.path.relpath(full, out))
    shutil.rmtree(stage)
    manifest["program"] = {"file": manifest["full"], "sha256": sha256(zip_path), "size": os.path.getsize(zip_path)}
    write_json(os.path.join(out, "release.json"), manifest)
    write_json(os.path.join(out, "manifest.json"), bridge(a.bridge, out) if exe_gen > 1 else manifest)
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
