"""Extract a zip into a new empty folder, refusing absolute paths and parent-directory entries.

usage: python -I safe_unzip.py <zip> <dest_dir>
"""
import sys
import zipfile
from pathlib import Path

zpath, dest = Path(sys.argv[1]), Path(sys.argv[2])
dest.mkdir(parents=True, exist_ok=True)
if any(dest.iterdir()):
    sys.exit(f"{dest} is not empty")
root = dest.resolve()
count = 0
kinds = {}
with zipfile.ZipFile(zpath) as z:
    for info in z.infolist():
        name = info.filename.replace("\\", "/")
        target = (dest / name).resolve()
        if name.startswith("/") or ".." in Path(name).parts or root not in target.parents and target != root:
            sys.exit(f"refused entry: {info.filename}")
        if info.is_dir():
            target.mkdir(parents=True, exist_ok=True)
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        with z.open(info) as src, open(target, "wb") as out:
            out.write(src.read())
        count += 1
        ext = target.suffix.lower()
        kinds[ext] = kinds.get(ext, 0) + 1
print(f"{zpath.name}: {count} files -> {dest} {kinds}")
