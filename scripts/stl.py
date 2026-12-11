"""
Fast STL reading through mmap.

trimesh's STL loader takes ~4.7 s on the 194 MB ASCII garuda relief; this
reader takes about half that, giving exactly the same vertices. The file is memory-mapped rather than read: binary STL is viewed in
place with numpy (no parse, no extra copy), and ASCII STL is split and its
number columns converted as whole columns.

ASCII files that don't follow the usual one-keyword-per-token layout fall
back to trimesh, so odd writers still load.
"""

from __future__ import annotations

import mmap
import os
from itertools import compress, cycle, islice
from pathlib import Path
from typing import TYPE_CHECKING

import numpy as np

if TYPE_CHECKING:
    import trimesh

# Binary STL: 80-byte header, uint32 count, then 50-byte records
BINARY_HEADER = 84
BINARY_RECORD = np.dtype([("normal", "<f4", (3,)), ("vertices", "<f4", (3, 3)), ("attr", "<u2")])

# One ASCII facet, as whitespace-separated tokens:
#   facet normal nx ny nz outer loop vertex x y z vertex x y z vertex x y z endloop endfacet
# The normals aren't read: trimesh recomputes them from the vertices anyway.
FACET_TOKENS = 21
VERTEX_COLUMNS = (8, 9, 10, 12, 13, 14, 16, 17, 18)


def _is_binary(mm: mmap.mmap, size: int) -> bool:
    # The size check is the reliable one: some binary writers start their
    # header with "solid", and an ASCII file can't match it by accident.
    if size < BINARY_HEADER:
        return False
    count = int.from_bytes(mm[80:84], "little")
    return size == BINARY_HEADER + count * BINARY_RECORD.itemsize


def _parse_ascii(data: bytes) -> np.ndarray | None:
    """Triangles (n, 3, 3), or None if the layout is unusual."""
    tokens = data.split()
    try:
        start = tokens.index(b"facet")
    except ValueError:
        return np.empty((0, 3, 3))
    end = len(tokens)
    while end > start and tokens[end - 1] != b"endfacet":
        end -= 1
    n, extra = divmod(end - start, FACET_TOKENS)
    # Each facet is exactly 21 tokens from "facet" to "endfacet" with three
    # "vertex" keywords, so the number columns can't drift; a keyword where a
    # number belongs fails float() below.
    if (
        extra
        or tokens[start:end:FACET_TOKENS].count(b"facet") != n
        or tokens[start + FACET_TOKENS - 1 : end : FACET_TOKENS].count(b"endfacet") != n
        or data.count(b"vertex") != 3 * n
    ):
        return None
    # One pass in C over the vertex tokens, in file order, straight into the
    # array: float() on bytes is the fastest exact parse on offer here
    # (np.fromstring and astype(float64) on an S array are both slower).
    mask = [c in VERTEX_COLUMNS for c in range(FACET_TOKENS)]
    numbers = compress(islice(tokens, start, end), cycle(mask))
    try:
        vertices = np.fromiter(map(float, numbers), np.float64, 9 * n)
    except ValueError:
        return None
    return vertices.reshape(-1, 3, 3)


def read_triangles(path: Path) -> np.ndarray:
    """The STL's triangles as float64, shape (n, 3, 3)."""
    with open(path, "rb") as f:
        size = os.fstat(f.fileno()).st_size
        if size == 0:
            return np.empty((0, 3, 3))
        with mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as mm:
            if _is_binary(mm, size):
                records = np.frombuffer(mm, BINARY_RECORD, offset=BINARY_HEADER)
                triangles = records["vertices"].astype(np.float64)
                del records  # release the view before the map closes
                return triangles
            triangles = _parse_ascii(mm[:])
    if triangles is not None:
        return triangles
    import trimesh

    return trimesh.load_mesh(path, process=False).triangles.copy()


def load_mesh(path: Path, process: bool = True) -> trimesh.Trimesh:
    """
    The STL as a trimesh.Trimesh, built the way trimesh.load_mesh builds it
    (one vertex per corner, merged when process=True), so every metric matches.
    """
    import trimesh

    triangles = read_triangles(path)
    return trimesh.Trimesh(
        vertices=triangles.reshape(-1, 3),
        faces=np.arange(len(triangles) * 3, dtype=np.int64).reshape(-1, 3),
        process=process,
    )
