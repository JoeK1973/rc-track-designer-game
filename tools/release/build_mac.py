"""Builds the universal Mac release (Intel and Apple Silicon), on a Mac:

    python3 tools/release/build_mac.py --godot PATH_TO_GODOT --version 0.62.0 [--out build/mac]

Writes to the output folder:
    RC-Track-Designer-mac.zip   the program, with every track inside it
    game-mac.pck                what an update downloads,
    track-mac-<name>.pck        and each track by itself
    release-mac.json            as release.json (build_release.py), for Macs

.github/workflows/mac-build.yml runs this, after giving project.godot the Mac's
settings and importing. The app is signed "ad hoc" (no Apple account), so a Mac
asks before opening it the first time. Its "exe" is the same as the Windows one.
"""

import argparse
import json
import mmap
import os
import re
import shutil
import subprocess
import sys

import track_packs
from build_release import LICENCES, ROOT, godot, sha256, tracks_id, write_json

APP = "RC Track Designer"
ZIP = "RC-Track-Designer-mac.zip"


def check_shaders(pack):
    with open(pack, "rb") as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as m:
        names = {x.group() for x in re.finditer(rb"shader_cache/\w+/\w+/\w+\.\w+\.cache", m)}
    print("Shaders baked:", len(names))
    if len(names) < 80:
        sys.exit("The shaders weren't baked")


def seal(app, zip_path):
    """Signs the app and zips it as a Mac does."""
    subprocess.run(["codesign", "--force", "--deep", "--sign", "-", app], check=True)
    subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
    subprocess.run(["ditto", "-c", "-k", "--keepParent", app, zip_path], check=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--godot", required=True)
    ap.add_argument("--version", required=True)
    ap.add_argument("--out", default=os.path.join(ROOT, "build", "mac"))
    a = ap.parse_args()
    a.version = a.version.removeprefix("v")  # (a tag's name will do)
    out = os.path.abspath(a.out)
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)

    tid = tracks_id()
    ids = track_packs.tree(ROOT)
    known = track_packs.past(ROOT)
    if not ids or not known:
        sys.exit("The release tags are needed (git fetch --tags): without them, players would download every track again")
    known[tid] = ids
    version_path = os.path.join(ROOT, "version.json")
    packs_path = os.path.join(ROOT, "data", "track_packs.json")
    committed = {}
    for path in (version_path, packs_path):
        with open(path, "rb") as f:
            committed[path] = f.read()
    exe_gen = int(json.loads(committed[version_path])["exe"])
    stage = os.path.join(out, "stage")
    os.makedirs(stage)
    app = os.path.join(stage, APP + ".app")
    try:
        tracks = os.path.join(out, "tracks.pck")
        godot(a.godot, "--export-pack", "Tracks macOS", tracks)
        packs = track_packs.split(tracks, ids, out, ROOT, "mac-")
        write_json(packs_path, {"now": ids, "known": known})
        write_json(version_path, {"version": a.version, "exe": exe_gen, "tracks_id": tid})
        godot(a.godot, "--export-release", "macOS", app, window=True)
    finally:
        for path, data in committed.items():
            with open(path, "wb") as f:
                f.write(data)

    inside = os.path.join(app, "Contents", "Resources")
    game = os.path.join(out, "game-mac.pck")
    shutil.copyfile(os.path.join(inside, APP + ".pck"), game)
    check_shaders(game)
    shutil.move(tracks, os.path.join(inside, "tracks.pck"))
    webrtc = os.path.join(ROOT, "addons", "webrtc_native")
    licences = LICENCES + [("addons/webrtc_native/" + f, "licences/" + f) for f in os.listdir(webrtc) if f.startswith("LICENSE.")]
    for src, dst in licences:
        os.makedirs(os.path.dirname(os.path.join(inside, dst)), exist_ok=True)
        shutil.copyfile(os.path.join(ROOT, src), os.path.join(inside, dst))
    zip_path = os.path.join(out, ZIP)
    seal(app, zip_path)
    shutil.rmtree(stage)

    manifest = {
        "version": a.version,
        "exe": exe_gen,
        "game": {"file": "game-mac.pck", "sha256": sha256(game), "size": os.path.getsize(game)},
        "track_packs": packs,
        "full": ZIP,
        "program": {"file": ZIP, "sha256": sha256(zip_path), "size": os.path.getsize(zip_path)},
    }
    write_json(os.path.join(out, "release-mac.json"), manifest)
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
