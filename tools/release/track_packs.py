"""Cuts tracks.pck into one pack per track, so that the game's updater
(scripts/track_packs.gd) downloads only the tracks that are new or changed.

Used by build_release.py. A track is a folder in tracks/ (or a loose file there),
and its id is its git hash: the same id means the same track, whichever release
it came with.
"""

import hashlib
import json
import os
import re
import struct
import subprocess

# Godot's pack format, as Godot 4.8 writes it (core/io/file_access_pack.h). Look
# at it again when Godot is updated: split() stops if it's not what it expects.
FORMAT = 4
HEAD = 112
ALIGN = 16
UIDS = ".godot/uid_cache.bin"
# In every pack Godot writes: the game's own pack has them too. The icon is
# project.godot's config/icon, there whatever the preset leaves out.
SHARED = re.compile(r"^(project\.binary|\.godot/(uid_cache\.bin|global_script_class_cache\.cfg)|update\.tscn\.remap|assets/ui/icon\.png|\.godot/exported/.*-update\.scn)$")


def _read(path):
    """The pack's open file, its first bytes and {name: (place, size, md5)}."""
    f = open(path, "rb")
    head = f.read(HEAD)
    magic, fmt, _a, _b, _c, flags, base, listing = struct.unpack_from("<4s5IQQ", head)
    if magic != b"GDPC" or fmt != FORMAT or flags != 2 or base != HEAD:
        raise SystemExit("tracks.pck isn't in the format track_packs.py knows")
    f.seek(listing)
    files = {}
    for _ in range(struct.unpack("<I", f.read(4))[0]):
        name = f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode("utf-8")
        place, size, md5, flags = struct.unpack("<QQ16sI", f.read(36))
        if flags:
            raise SystemExit("tracks.pck: %s is encrypted or a patch" % name)
        files[name.removeprefix("res://")] = (base + place, size, md5)
    return f, head, files


def _uids(data, prefix):
    """Godot's list of resource ids, with only the ones for files under prefix."""
    count, at, keep = struct.unpack_from("<I", data)[0], 4, []
    for _ in range(count):
        size = struct.unpack_from("<I", data, at + 8)[0]
        entry = data[at:at + 12 + size]
        if entry[12:].decode("utf-8").startswith("res://" + prefix):
            keep.append(entry)
        at += len(entry)
    if at != len(data):
        raise SystemExit("uid_cache.bin isn't in the format track_packs.py knows")
    return struct.pack("<I", len(keep)) + b"".join(keep)


def _write(path, head, files):
    """files: [(name, function giving its bytes)]. The list of files goes last, so a
    pack that's been cut short can't be opened at all."""
    listing = []
    with open(path, "wb") as out:
        out.write(head)
        for name, get in files:
            data = get()
            listing.append((name.encode("utf-8"), out.tell() - HEAD, len(data), hashlib.md5(data).digest()))
            out.write(data)
            out.write(b"\0" * (-out.tell() % ALIGN))
        at = out.tell()
        out.write(struct.pack("<I", len(listing)))
        for name, place, size, md5 in listing:
            name += b"\0" * (-len(name) % 4)
            out.write(struct.pack("<I", len(name)) + name + struct.pack("<QQ16sI", place, size, md5, 0))
        out.seek(32)
        out.write(struct.pack("<Q", at))


def tree(root, ref="HEAD"):
    """{track: id} in a commit; {} if it has no tracks/."""
    run = subprocess.run(["git", "ls-tree", ref + ":tracks"], cwd=root, capture_output=True, text=True)
    return {line.split("\t")[1]: line.split()[2] for line in run.stdout.splitlines()} if run.returncode == 0 else {}


def past(root):
    """{id of tracks/: {track: id}} for every release there's been: what's in the
    tracks.pck that players already have."""
    out = {}
    for tag in subprocess.check_output(["git", "tag", "--list", "v*"], cwd=root, text=True).split():
        run = subprocess.run(["git", "rev-parse", "-q", "--verify", tag + ":tracks"], cwd=root, capture_output=True, text=True)
        if run.returncode == 0 and run.stdout.strip() not in out:
            out[run.stdout.strip()] = tree(root, tag)
    return out


def file_name(track, kind=""):
    return "track-%s%s.pck" % (kind, track.removesuffix(".json"))


def split(pack, ids, out, root, kind=""):
    """kind: "mac-" for a Mac's. Writes each track's pack to out. Returns {track: {id, name, file, sha256, size}}."""
    f, head, files = _read(pack)

    def data(name):
        place, size, md5 = files[name]
        f.seek(place)
        got = f.read(size)
        if hashlib.md5(got).digest() != md5:
            raise SystemExit("tracks.pck is damaged: " + name)
        return got

    # A picture or model is in .godot/, and its .import file beside the original says where.
    mine = {}
    for name in files:
        if name.startswith("tracks/"):
            track = name.split("/")[1]
            track = track.removesuffix(".import").removesuffix(".remap")
            mine.setdefault(track, []).append(name)
            if name.endswith((".import", ".remap")):
                for made in re.findall(rb'"res://(\.godot/[^"]+)"', data(name)):
                    made = made.decode("utf-8")
                    if made in files and made not in mine[track]:
                        mine[track].append(made)
    left = set(files) - {n for names in mine.values() for n in names}
    strays = sorted(n for n in left if not SHARED.match(n))
    if strays or set(mine) != set(ids):
        raise SystemExit("Can't tell which track these belong to: %s" % (strays or sorted(set(mine) ^ set(ids))))

    made = {}
    for track, names in sorted(mine.items()):
        path = os.path.join(out, file_name(track, kind))
        uids = _uids(data(UIDS), "tracks/%s/" % track)
        _write(path, head, [(UIDS, lambda: uids)] + [(n, lambda n=n: data(n)) for n in sorted(names)])
        title = track
        info = os.path.join(root, "tracks", track, "track.json")
        if os.path.exists(info):
            with open(info, encoding="utf-8") as t:
                title = json.load(t).get("name", track).split(":")[0]
        with open(path, "rb") as p:
            sha = hashlib.file_digest(p, "sha256").hexdigest()
        made[track] = {"id": ids[track], "name": title, "file": file_name(track, kind), "sha256": sha, "size": os.path.getsize(path)}
    f.close()
    return made
