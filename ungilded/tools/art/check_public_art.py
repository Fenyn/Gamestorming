"""Fails when git would publish an art file that finished_art_list.py does not name as ours or openly licensed.

python tools/art/check_public_art.py
"""
import re
import struct
import subprocess
import sys
from pathlib import Path

import finished_art_list as listed

PROJECT = Path(__file__).resolve().parents[2]
NOTES = r"README\.md|\.gitignore"
PRIVATE = re.compile(rb"(?<![A-Za-z])[A-Za-z]:[/\\]{1,2}\w|(?i:/users/|/home/)")


def is_ours(name):
    folder = re.match(r"sprites/(enemies|heroes)/(\w+)/", name)
    if folder:
        return folder[2] in (listed.ENEMIES if folder[1] == "enemies" else listed.HEROES)
    return name.startswith(tuple(u + "/" for u in listed.UNITS)) or bool(re.fullmatch("|".join((*listed.OURS, NOTES)), name))


def text_chunks(data):
    at = 8
    while at + 8 <= len(data):
        size, kind = struct.unpack(">I4s", data[at:at + 8])
        if kind in (b"tEXt", b"iTXt", b"zTXt", b"eXIf"):
            return True
        at += 12 + size
    return False


def main():
    found = subprocess.run(["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "assets"],
                           cwd=PROJECT, capture_output=True, check=True).stdout.decode("utf-8")
    bad = []
    for path in filter(None, found.split("\0")):
        name = re.sub(r"\.(import|uid)$", "", path[len("assets/"):])
        if not is_ours(name) or name.endswith(".bak"):
            bad.append(f"not on the list of our art: {path}")
        elif (PROJECT / path).is_file():
            data = (PROJECT / path).read_bytes()
            if path.endswith(".png") and text_chunks(data):
                bad.append(f"text inside the picture: {path}")
            elif path.endswith((".tres", ".md", ".txt", ".import", ".json")) and PRIVATE.search(data):
                bad.append(f"names a folder on this PC: {path}")
    print("\n".join(bad))
    print(f"{found.count(chr(0))} files, {len(bad)} problems")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
