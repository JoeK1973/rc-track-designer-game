"""Checks that every picture, model and font was imported, before a build. Godot
can fail to import a file and carry on, and the game would then go out without it
(a track with no surface, say).

    python3 tools/release/check_import.py

Run it straight after `godot --headless --path . --import`.
"""

import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def import_files():
    for folder, folders, names in os.walk(ROOT):
        # Godot doesn't look in hidden folders, or in ones with a .gdignore.
        folders[:] = sorted(f for f in folders if not f.startswith(".") and not os.path.exists(os.path.join(folder, f, ".gdignore")))
        for name in sorted(names):
            if name.endswith(".import"):
                yield os.path.join(folder, name)


def problem(path):
    """What's wrong with one file's import, or "" if nothing is."""
    with open(path, encoding="utf-8") as f:
        text = f.read()
    if re.search(r'^importer="(keep|skip)"', text, re.M):
        return ""
    if re.search(r"^valid=false", text, re.M):
        return "Godot couldn't import it"
    made = re.search(r"^dest_files=\[(.*)\]", text, re.M)
    made = re.findall(r'"res://([^"]+)"', made.group(1)) if made else []
    if not made:
        return "it has no imported files"
    for name in made:
        full = os.path.join(ROOT, name)
        if not os.path.exists(full) or os.path.getsize(full) == 0:
            return "missing " + name
    return ""


def main():
    count, bad = 0, 0
    for path in import_files():
        if not os.path.exists(path.removesuffix(".import")):
            continue  # (left over from a file that's gone)
        count += 1
        what = problem(path)
        if what:
            bad += 1
            print("NOT IMPORTED: %s: %s" % (os.path.relpath(path, ROOT).removesuffix(".import"), what))
    print("%d files imported, %d not" % (count - bad, bad))
    sys.exit(1 if bad or not count else 0)


if __name__ == "__main__":
    main()
