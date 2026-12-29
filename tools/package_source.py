#!/usr/bin/env python3
"""Build the complete source archive for a release.

The archive contains every tracked file of this repository and of all
submodules, recursively, at the commits pinned in the index:

  bugslife-recomp-<VERSION>/
    ...                     root repository
    psxrecomp/...           psxrecomp pin and its nested submodules
    recomp-ui/...           recomp-ui pin

GitHub's "Download ZIP" for a branch does not include submodule contents, so
the release source archive is the supported way to get a tree that builds
without Git. Run this from an initialized checkout:

  git submodule update --init --recursive
  python tools/package_source.py

The output is deterministic for a given tree (fixed timestamps, sorted
entries, preserved executable bits).
"""
from __future__ import annotations

import argparse
import hashlib
import os
import subprocess
import sys
import zipfile
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
REPO_ROOT = TOOLS_DIR.parent

FIXED_DATE_TIME = (2026, 12, 29, 0, 0, 0)

# Files the Windows and Linux builds read from the submodule trees. The
# archive is rejected if any of them is missing.
REQUIRED_FILES = (
    "psxrecomp/tools/toolchain_pack.py",
    "psxrecomp/tools/title.py",
    "psxrecomp/tools/prepare_disc.py",
    "psxrecomp/cmake/PsxTitle.cmake",
    "psxrecomp/assets/windows/psxrecomp.manifest",
    "psxrecomp/bios/openbios.bin",
    "psxrecomp/bios/OpenBIOS.toml",
    "psxrecomp/recompiler/seeds/phase2_ghidra_seeds_SCPH5501.json",
    "psxrecomp/external/shared-cores/mips-recomp-core/CMakeLists.txt",
    "psxrecomp/lib/recomp-net/CMakeLists.txt",
    "recomp-ui/recomp_ui.cmake",
    "recomp-ui/assets/common/fonts/LatoLatin-Regular.ttf",
)


def git(repo: Path, *args: str) -> bytes:
    proc = subprocess.run(["git", "-C", str(repo), *args], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if proc.returncode != 0:
        raise RuntimeError(proc.stderr.decode("utf-8", "replace").strip() or "git failed")
    return proc.stdout


def submodule_paths(repo: Path) -> list[str]:
    gm = repo / ".gitmodules"
    if not gm.is_file():
        return []
    out = git(repo, "config", "-f", ".gitmodules", "--get-regexp", r"^submodule\..*\.path$").decode("utf-8", "replace")
    return [line.split(None, 1)[1].strip() for line in out.splitlines() if line.strip()]


def collect(repo: Path, prefix: str, missing_submodules: list[str], items: list[tuple[Path, str, bool]]) -> None:
    """Append (source path, archive name, executable) for every tracked file."""
    entries = git(repo, "ls-files", "-s", "-z").split(b"\0")
    gitlinks: set[str] = set()
    for record in entries:
        if not record:
            continue
        meta, raw_path = record.split(b"\t", 1)
        mode = meta.split(b" ", 1)[0].decode("ascii")
        rel = raw_path.decode("utf-8")
        if mode == "160000":
            gitlinks.add(rel)
            continue
        if mode not in ("100644", "100755"):
            raise RuntimeError(f"unsupported file mode {mode}: {prefix}{rel}")
        src = repo / rel
        if not src.is_file():
            raise RuntimeError(
                f"tracked file missing from worktree: {prefix}{rel}\n"
                "Run: git submodule update --init --recursive"
            )
        items.append((src, f"{prefix}{rel}", mode == "100755"))
    for sub in submodule_paths(repo):
        sub_dir = repo / sub
        if not sub_dir.is_dir() or not (sub_dir / ".git").exists():
            missing_submodules.append(f"{prefix}{sub}")
            continue
        if sub not in gitlinks:
            continue
        collect(sub_dir, f"{prefix}{sub}/", missing_submodules, items)


def main() -> int:
    version = (REPO_ROOT / "VERSION").read_text(encoding="utf-8").strip()
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--out", default="", help="Output zip (default: dist_release/bugslife-recomp-v<VERSION>-src.zip)")
    ap.add_argument("--list", action="store_true", help="Print every archive entry")
    args = ap.parse_args()

    out = Path(args.out).expanduser() if args.out else REPO_ROOT / "dist_release" / f"bugslife-recomp-v{version}-src.zip"
    if not out.is_absolute():
        out = (REPO_ROOT / out).resolve()
    top = f"bugslife-recomp-{version}"

    items: list[tuple[Path, str, bool]] = []
    missing_subs: list[str] = []
    collect(REPO_ROOT, "", missing_subs, items)
    if missing_subs:
        print("Submodule checkouts missing or not initialized:", file=sys.stderr)
        for sub in missing_subs:
            print("  " + sub, file=sys.stderr)
        print("Run: git submodule update --init --recursive", file=sys.stderr)
        return 1

    entries = sorted(((f"{top}/{arc}", src, exe) for src, arc, exe in items), key=lambda e: e[0])
    names = {arc for arc, _, _ in entries}
    missing = [rel for rel in REQUIRED_FILES if f"{top}/{rel}" not in names]
    if missing:
        print("Archive is missing required build files:", file=sys.stderr)
        for rel in missing:
            print("  " + rel, file=sys.stderr)
        return 1

    out.parent.mkdir(parents=True, exist_ok=True)
    tmp = out.with_name(out.name + ".tmp")
    if tmp.exists():
        tmp.unlink()
    with zipfile.ZipFile(tmp, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for arc, src, exe in entries:
            zi = zipfile.ZipInfo(arc, date_time=FIXED_DATE_TIME)
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.create_system = 3
            zi.external_attr = (0o100755 if exe else 0o100644) << 16
            zi.flag_bits |= 0x800
            zf.writestr(zi, src.read_bytes())
    os.replace(tmp, out)

    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    counts = {"root": 0, "psxrecomp": 0, "recomp-ui": 0}
    for arc, _, _ in entries:
        rel = arc[len(top) + 1:]
        key = rel.split("/", 1)[0]
        counts[key if key in counts else "root"] += 1
    print(f"Wrote {out} ({out.stat().st_size} bytes, {len(entries)} files)")
    print(f"  root: {counts['root']}  psxrecomp: {counts['psxrecomp']}  recomp-ui: {counts['recomp-ui']}")
    print(f"  SHA-256: {digest}")
    if args.list:
        for arc, _, _ in entries:
            print(arc)
    return 0


if __name__ == "__main__":
    sys.exit(main())
