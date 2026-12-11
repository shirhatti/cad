"""
Local content-addressed cache for renders, mesh metrics, and slices.

Every expensive step is keyed by a hash of exactly what it depends on (the
model and its includes, the STL bytes, the flattened slicer profiles, the tool
versions), so a result computed once never needs computing again on this
machine: re-running `render`/`mesh`/`slice` after editing one model redoes
only that model, and undoing an edit (or switching back to a branch) is a
cache hit. In CI, GHCR (scripts/scad_tools.py's ORAS cache) is a second tier
behind this one.

Layout: <root>/<kind>/<key>/<files>. Entries are written to a temp directory
and renamed into place, so readers never see a half-written entry. Files are
copied out rather than hard-linked: OpenSCAD and OrcaSlicer overwrite their
outputs in place, which would corrupt a linked cache entry.

The cache trims itself to SCAD_TOOLS_CACHE_MAX_MB (default 4096) by evicting
the least recently used entries. SCAD_TOOLS_CACHE sets the root (default
$XDG_CACHE_HOME/scad-tools or ~/.cache/scad-tools); SKIP_CACHE=1 disables it.
It's off in CI (CI=true) unless SCAD_TOOLS_CACHE is set: a fresh runner sees
each model once, so it would only add copies (GHCR is CI's cache).
"""

import os
import shutil
import tempfile
import threading
from pathlib import Path

DEFAULT_MAX_MB = 4096
_trim_lock = threading.Lock()


def cache_root() -> Path | None:
    """Cache root directory, or None when caching is disabled."""
    if os.environ.get("SKIP_CACHE") == "1":
        return None
    if root := os.environ.get("SCAD_TOOLS_CACHE"):
        return Path(root)
    if os.environ.get("CI") == "true":
        return None
    xdg = os.environ.get("XDG_CACHE_HOME")
    return (Path(xdg) if xdg else Path.home() / ".cache") / "scad-tools"


def max_bytes() -> int:
    try:
        return int(float(os.environ.get("SCAD_TOOLS_CACHE_MAX_MB", DEFAULT_MAX_MB)) * 1024 * 1024)
    except ValueError:
        return DEFAULT_MAX_MB * 1024 * 1024


def _entry(kind: str, key: str) -> Path | None:
    root = cache_root()
    return root / kind / key if root else None


def get(kind: str, key: str, names: list[str]) -> Path | None:
    """The entry directory if it holds every one of `names`, else None."""
    entry = _entry(kind, key)
    if entry is None or not all((entry / n).is_file() for n in names):
        return None
    try:
        os.utime(entry)  # LRU: mark as recently used
    except OSError:
        pass
    return entry


def _stamp_path(dest: Path) -> Path:
    return dest.with_name(f".{dest.name}.key")


def _stamp_value(kind: str, key: str, dest: Path) -> str:
    st = dest.stat()
    return f"{kind}/{key} {st.st_size} {st.st_mtime_ns}"


def stamp(kind: str, key: str, outputs: dict[str, Path]) -> None:
    """
    Record that each output holds kind/key's file, so a later restore of the
    same key can skip the copy (700 MB of ASCII STL for this repo) while the
    file is untouched: a stamp is only trusted while size and mtime match.
    """
    for dest in outputs.values():
        try:
            _stamp_path(dest).write_text(_stamp_value(kind, key, dest))
        except OSError:
            pass


def _up_to_date(kind: str, key: str, dest: Path) -> bool:
    try:
        return _stamp_path(dest).read_text() == _stamp_value(kind, key, dest)
    except OSError:
        return False


def restore(kind: str, key: str, outputs: dict[str, Path], stamp_outputs: bool = True) -> bool:
    """
    Copy cached files {name: destination} out of an entry; False on a miss.
    stamp_outputs=False leaves no stamp files beside the outputs, for a
    directory that is published as-is (the gallery site).
    """
    entry = get(kind, key, list(outputs))
    if entry is None:
        return False
    try:
        for name, dest in outputs.items():
            if stamp_outputs and _up_to_date(kind, key, dest):
                continue
            dest.parent.mkdir(parents=True, exist_ok=True)
            tmp = dest.with_name(f".{dest.name}.{os.getpid()}.{threading.get_ident()}.tmp")
            shutil.copyfile(entry / name, tmp)
            os.replace(tmp, dest)  # never expose a half-copied output
    except OSError:
        return False
    if stamp_outputs:
        stamp(kind, key, outputs)
    return True


def put(kind: str, key: str, files: dict[str, Path], stamp_outputs: bool = True) -> bool:
    """
    Store {name: source path} under kind/key, merging with any files the entry
    already holds (e.g. a preview added after its STL). Best effort: a failure
    to write the cache never fails the build.
    """
    entry = _entry(kind, key)
    if entry is None:
        return False
    try:
        entry.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=entry.parent, prefix=".tmp-") as tmp:
            staged = Path(tmp) / "entry"
            if entry.is_dir():
                shutil.copytree(entry, staged)
            else:
                staged.mkdir()
            for name, src in files.items():
                shutil.copyfile(src, staged / name)
            # Swap in atomically; if another writer won the race, keep theirs
            # merged with ours by retrying the rename once after removing it.
            try:
                os.replace(staged, entry)
            except OSError:
                shutil.rmtree(entry, ignore_errors=True)
                os.replace(staged, entry)
    except OSError:
        return False
    if stamp_outputs:
        stamp(kind, key, files)  # the sources are usually the outputs just produced
    trim()
    return True


def _entries(root: Path) -> list[tuple[float, int, Path]]:
    out = []
    for kind in root.iterdir() if root.is_dir() else []:
        if not kind.is_dir():
            continue
        for entry in kind.iterdir():
            if entry.name.startswith(".") or not entry.is_dir():
                continue
            try:
                size = sum(f.stat().st_size for f in entry.iterdir())
                out.append((entry.stat().st_mtime, size, entry))
            except OSError:
                continue
    return out


def usage() -> tuple[int, int]:
    """(entries, bytes) currently cached."""
    root = cache_root()
    if root is None:
        return 0, 0
    entries = _entries(root)
    return len(entries), sum(size for _, size, _ in entries)


def trim(limit: int | None = None) -> int:
    """Evict least recently used entries until under the size limit; returns bytes freed."""
    root = cache_root()
    if root is None:
        return 0
    limit = max_bytes() if limit is None else limit
    with _trim_lock:
        entries = sorted(_entries(root))
        total = sum(size for _, size, _ in entries)
        freed = 0
        for _, size, entry in entries:
            if total - freed <= limit:
                break
            shutil.rmtree(entry, ignore_errors=True)
            freed += size
    return freed


def clear() -> int:
    """Delete the whole cache; returns bytes freed."""
    root = cache_root()
    if root is None or not root.exists():
        return 0
    _, total = usage()
    shutil.rmtree(root, ignore_errors=True)
    return total

