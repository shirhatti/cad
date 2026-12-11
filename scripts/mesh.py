"""
Mesh checks on rendered STLs: the "type check" between the OpenSCAD source and
the slicer. Pure Python (trimesh), so it runs in seconds per model with no
slicer installed.
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import TYPE_CHECKING

import numpy as np

if TYPE_CHECKING:
    import trimesh

# trimesh (and scipy under it) is imported inside the functions that use it:
# it takes ~0.4 s, and `scad-tools mesh` on cached metrics never needs it.

# Faces whose downward normal is steeper than this from vertical need support
# or bridging; 45 degrees is the usual FDM rule of thumb.
OVERHANG_ANGLE_DEG = 45.0
# Faces within this of the lowest point sit on the bed, not over air.
BED_TOLERANCE_MM = 0.01
# Wall thickness is sampled by casting rays inward from this many faces
# (all of them for smaller meshes), with a fixed seed so results are stable.
THICKNESS_SAMPLES = 4000
# Report the thinnest 1% rather than the single minimum, which is dominated
# by ray noise at sharp edges and sliver triangles.
THICKNESS_PERCENTILE = 1.0
# Rays are cast this many at a time, bounding the candidate (ray, triangle)
# pairs held in memory at once.
THICKNESS_CHUNK = 500
# Each ray is tested against the triangles near successive windows along it,
# [0, 2], [2, 4], [4, 6], [6, 9], ... mm, stopping at its first hit (see
# first_hit_distances). The windows grow by THICKNESS_WINDOW_GROWTH of their
# far end, but by at least THICKNESS_WINDOW_MM.
THICKNESS_WINDOW_MM = 2.0
THICKNESS_WINDOW_GROWTH = 0.5


def bed_size(machine: dict) -> tuple[float, float, float] | None:
    """(width, depth, height) in mm from a flattened machine profile."""
    try:
        points = [tuple(float(v) for v in p.split("x")) for p in machine["printable_area"]]
        height = float(machine["printable_height"])
    except (KeyError, ValueError, AttributeError):
        return None
    xs, ys = zip(*points)
    return (max(xs) - min(xs), max(ys) - min(ys), height)


def fits_bed(extents: tuple[float, float, float], bed: tuple[float, float, float]) -> bool:
    """Whether the bounding box fits, allowing a 90-degree turn on the plate."""
    x, y, z = extents
    w, d, h = bed
    return z <= h and ((x <= w and y <= d) or (y <= w and x <= d))


def _window_hits(
    mesh: trimesh.Trimesh, origins: np.ndarray, dirs: np.ndarray, near: float, far: float
) -> np.ndarray:
    """
    Distance along each ray to its nearest triangle hit beyond tol.planar,
    considering only triangles whose bounding box meets the ray's [near, far]
    window (inf if none). The per-pair ray/triangle arithmetic is trimesh's
    own (ray_triangle.ray_triangle_id), so hits agree with mesh.ray.
    """
    from trimesh import intersections, util
    from trimesh import triangles as triangles_mod
    from trimesh.constants import tol

    starts = origins + dirs * near
    ends = origins + dirs * far
    lo = np.minimum(starts, ends) - 1e-5
    hi = np.maximum(starts, ends) + 1e-5
    ids, counts = mesh.triangles_tree.intersection_v(lo, hi)
    out = np.full(len(origins), np.inf)
    if len(ids) == 0:
        return out
    ray = np.repeat(np.arange(len(origins)), counts.astype(np.int64))
    cand = ids.astype(np.int64)
    tris = mesh.triangles[cand]
    loc, valid = intersections.planes_lines(
        plane_origins=tris[:, 0, :],
        plane_normals=mesh.face_normals[cand],
        line_origins=origins[ray],
        line_directions=dirs[ray],
    )
    if not valid.any():
        return out
    bary = triangles_mod.points_to_barycentric(tris[valid], loc)
    inside = (bary > -tol.zero).all(axis=1) & (bary < 1 + tol.zero).all(axis=1)
    ray, loc = ray[valid][inside], loc[inside]
    forward = util.diagonal_dot(loc - origins[ray], dirs[ray]) > -1e-6
    ray, loc = ray[forward], loc[forward]
    dist = np.linalg.norm(loc - origins[ray], axis=1)
    keep = dist > tol.planar
    np.minimum.at(out, ray[keep], dist[keep])
    return out


def first_hit_distances(mesh: trimesh.Trimesh, origins: np.ndarray, dirs: np.ndarray) -> np.ndarray:
    """
    Distance from each origin along its direction to the nearest triangle hit
    beyond tol.planar, or inf: what trimesh.proximity.longest_ray returns.

    longest_ray tests each ray against every triangle whose bounding box meets
    the ray's whole extent through the mesh. For an oblique ray across a
    finely tessellated relief that is a large share of the mesh, so it spent
    ~40 s per 800k-triangle model. Here each ray is tested only against the
    triangles near successive short windows along it, stopping at the first
    window with a hit. A hit in window k is nearer than anything a later
    window could find, so the result is the same minimum (to float rounding
    in the vectorized arithmetic, ~1e-14 mm).
    """
    origins = np.asarray(origins, dtype=np.float64)
    dirs = np.asarray(dirs, dtype=np.float64)
    result = np.full(len(origins), np.inf)
    todo = np.arange(len(origins))
    # No hit can be farther than the mesh's bounding-box diagonal
    limit = float(np.linalg.norm(mesh.extents)) + 1.0
    near, far = 0.0, THICKNESS_WINDOW_MM
    while len(todo) and near < limit:
        far = min(far, limit)
        found = np.full(len(todo), np.inf)
        for chunk in np.array_split(np.arange(len(todo)), -(-len(todo) // THICKNESS_CHUNK)):
            rays = todo[chunk]
            found[chunk] = _window_hits(mesh, origins[rays], dirs[rays], near, far)
        hit = found <= far
        result[todo[hit]] = found[hit]
        todo = todo[~hit]
        near, far = far, far + max(THICKNESS_WINDOW_MM, far * THICKNESS_WINDOW_GROWTH)
    return result


def min_wall_mm(mesh: trimesh.Trimesh) -> float | None:
    """Thinnest-percentile local wall thickness, by inward ray casting."""
    count = min(THICKNESS_SAMPLES, len(mesh.faces))
    if count == 0:
        return None
    rng = np.random.default_rng(0)
    idx = rng.choice(len(mesh.faces), count, replace=False)
    t = first_hit_distances(mesh, mesh.triangles_center[idx], -mesh.face_normals[idx])
    t = t[np.isfinite(t) & (t > 0)]
    return float(np.percentile(t, THICKNESS_PERCENTILE)) if len(t) else None


def mesh_metrics(stl: Path, bed: tuple[float, float, float] | None = None) -> dict:
    """
    Printability metrics for one STL. Lengths in mm, areas in mm^2, rounded so
    the snapshot only changes when the geometry does.
    """
    from scripts.stl import load_mesh

    mesh = load_mesh(stl)
    extents = [round(float(v), 2) for v in mesh.extents]
    normals_z = mesh.face_normals[:, 2]
    face_min_z = mesh.vertices[mesh.faces][:, :, 2].min(axis=1)
    on_bed = face_min_z <= mesh.bounds[0][2] + BED_TOLERANCE_MM
    down = normals_z < -math.cos(math.radians(OVERHANG_ANGLE_DEG))
    flat_down = normals_z < -0.999

    wall = min_wall_mm(mesh) if mesh.is_watertight else None
    metrics = {
        "triangles": int(len(mesh.faces)),
        "watertight": bool(mesh.is_watertight),
        "bodies": int(mesh.body_count),
        "volume_cm3": round(float(mesh.volume) / 1000, 2) if mesh.is_watertight else None,
        "size_mm": extents,
        "bed_contact_mm2": round(float(mesh.area_faces[flat_down & on_bed].sum()), 1),
        "overhang_mm2": round(float(mesh.area_faces[down & ~on_bed].sum()), 1),
        "min_wall_mm": round(wall, 2) if wall is not None else None,
    }
    if bed is not None:
        metrics["fits_plate"] = fits_bed(tuple(extents), bed)
    return metrics
