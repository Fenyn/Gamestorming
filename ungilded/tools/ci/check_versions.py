"""Fails when the places that name a version disagree, or when the Pf2e.Core pin for CI is out of date.

python tools/ci/check_versions.py              both checks
python tools/ci/check_versions.py --versions   only the versions
python tools/ci/check_versions.py --core DIR   both, with Pf2e.Core in DIR

The pin (Pf2eCoreCommit in Directory.Build.props) is out of date when Core's code on origin/main is not the code at the pin.
Fetch Core first. A Core commit that is not pushed is reported too, because CI can't get it.
"""
import os
import re
import subprocess
import sys
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
REPO = PROJECT.parent
OLDEST_DOTNET = 10  # .NET 8 and 9 lost support on 2026-11-10.
DOTNET = {
    PROJECT / "Ungilded.csproj": r"<TargetFramework>net(\d+)\.0<",
    PROJECT / "tests/Ungilded.HostTests/Ungilded.HostTests.csproj": r"<TargetFramework>net(\d+)\.0<",
    PROJECT / "tools/performance/core/CoreBench.csproj": r"<TargetFramework>net(\d+)\.0<",
    REPO / ".github/workflows/ungilded-ci.yml": r"dotnet-version: '(\d+)\.0\.x'",
}
GODOT = {
    PROJECT / "Ungilded.csproj": r"Godot\.NET\.Sdk/([\d.]+)\"",
    PROJECT / "tools/ci/run_spikes.ps1": r"Godot_v([\d.]+)-stable",
    PROJECT / "tools/release/tester_build.py": r"Godot(?:_v| Engine )([\d.]+)",
    PROJECT / "tools/world/screens.ps1": r"Godot_v([\d.]+)-stable",
    PROJECT / "tools/world/footprint.py": r"Godot_v([\d.]+)-stable",
}


def read(path):
    return path.read_text(encoding="utf-8-sig")


def named(places, problems):
    """The versions each file names, by file. A file that names none is a problem, because the pattern no longer fits it."""
    found = {}
    for path, pattern in places.items():
        found[path] = set(re.findall(pattern, read(path)))
        if not found[path]:
            problems.append(f"{path.relative_to(REPO)} names no version that this check can read")
    return found


def differ(what, found, problems):
    if len(set().union(*found.values())) > 1:
        lines = "".join(f"\n    {', '.join(sorted(v))}  {p.relative_to(REPO)}" for p, v in found.items())
        problems.append(f"{what} versions differ:{lines}")


def check_versions(problems):
    dotnet = named(DOTNET, problems)
    differ(".NET", dotnet, problems)
    for path, versions in dotnet.items():
        if any(int(v) < OLDEST_DOTNET for v in versions):
            problems.append(f"{path.relative_to(REPO)} names a .NET version without support. The oldest allowed is {OLDEST_DOTNET}")
    godot = named(GODOT, problems)
    differ("Godot", godot, problems)
    feature = re.search(r'config/features=PackedStringArray\("([\d.]+)"', read(PROJECT / "project.godot"))[1]
    if any(not v.startswith(feature + ".") for vs in godot.values() for v in vs):
        problems.append(f"project.godot is for Godot {feature}, and the scripts name another one")
    game = re.search(r'^config/version="(.+)"', read(PROJECT / "project.godot"), re.M)[1]
    for version in re.findall(r'^application/(?:product|file)_version="(.+)"', read(PROJECT / "export_presets.cfg"), re.M):
        if version != game:
            problems.append(f"export_presets.cfg names version {version}, and the game is {game}. Leave it empty to use the game's")


def git(core, *args):
    return subprocess.run(["git", "-C", str(core), *args], capture_output=True, text=True)


def check_pin(core, problems):
    pin = re.search(r"<Pf2eCoreCommit>(\w+)<", read(PROJECT / "Directory.Build.props"))[1]
    if git(core, "cat-file", "-e", f"{pin}^{{commit}}").returncode:
        problems.append(f"Pf2e.Core in {core} has no commit {pin}, which Directory.Build.props pins")
        return
    if git(core, "merge-base", "--is-ancestor", pin, "origin/main").returncode:
        problems.append(f"the pinned Pf2e.Core commit {pin[:9]} is not on origin/main, so CI can't get it")
    code = ("--", "Pf2e.Core", "Pf2e.Core.Tests")
    if git(core, "diff", "--quiet", pin, "origin/main", *code).returncode:
        count = git(core, "rev-list", "--count", f"{pin}..origin/main", *code).stdout.strip()
        problems.append(f"the pinned Pf2e.Core commit {pin[:9]} is {count} commits behind origin/main. "
                        f"Set Pf2eCoreCommit to {git(core, 'rev-parse', 'origin/main').stdout.strip()}")


def main():
    problems = []
    check_versions(problems)
    if "--versions" not in sys.argv:
        given = sys.argv[sys.argv.index("--core") + 1] if "--core" in sys.argv else None
        check_pin(Path(given or os.environ.get("PF2E_CORE_ROOT") or r"F:\dev\Pf2e.Core"), problems)
    print("\n".join(problems) or "Versions match.")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
