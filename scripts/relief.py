"""Turn line art into a bas-relief heightmap for an OpenSCAD surface() model.

A relief project (e.g. projects/torana/) has a small make_heightmaps.py
that holds each figure's tuning in a ReliefConfig and calls main(). For each
it writes <name>_heightmap.png (8-bit, read by surface()) and
<name>_relief_constants.scad (its size and height scale) into the project.

Technique: inflation, as in sketch-based modelling (Teddy, Lumo,
Ink-and-Ray). The drawing's lines split the figure into closed regions.
Each region is inflated by solving Poisson's equation lap(u) = -1 with
u = 0 on its boundary; sqrt(u) gives a rounded, pillow-like cross-section
whose height grows with the region's width. A coarser inflation of the
whole silhouette domes the figure, the lines stay low and become grooves,
and hand-picked regions (face, hands) are lifted so they stand in front.

PNG encoding: 0 = outside the figure; 1..255 = inside, with relief height
(v - 1) / 254 * HEIGHTMAP_RELIEF_MAX above the base slab.

Pillow is only needed to read the drawing and write the PNG, so it's
imported there; run the generators with `uv run --with pillow`.
"""

from __future__ import annotations

import argparse
from collections.abc import Callable
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from scipy import ndimage as ndi
from scipy.sparse import csr_matrix
from scipy.sparse.linalg import spsolve

Ellipse = tuple[float, float, float, float]  # cx, cy, rx, ry in source-image pixels


@dataclass
class Zone:
    """Regions between lines that fall mostly inside these ellipses are
    raised (or, with a negative height, pushed back) by height_mm."""

    height_mm: float
    ellipses: list[Ellipse]


@dataclass
class ReliefConfig:
    name: str  # file prefix: <name>_heightmap.png, <name>_relief_constants.scad
    source: Path  # the line art
    out_dir: Path  # where the PNG and constants go
    px_mm: float = 0.25  # heightmap pixel size at the design height
    design_height_mm: float = 150.0  # figure height the tuning is in mm for
    ink: float = 0.55  # luminance below this is a line
    dome_mm: float = 5.0  # overall silhouette dome
    pillow_mm: float = 3.5  # max height of a region's pillow
    pillow_soft_px: float = 6.0  # tanh knee: wider regions saturate instead of towering
    lift_blend_mm: float = 1.0  # how softly a lifted region ramps up from its neighbours
    pad_px: int = 8  # white border around the drawing while segmenting
    zones: dict[str, Zone] = field(default_factory=dict)


def load(path: Path, cfg: ReliefConfig):
    """Greyscale in [0, 1]: cropped to the ink, resampled so the ink spans
    design_height_mm at px_mm, then padded with white. Also returns the
    mapping (x0, y0, scale, pad) back to source pixels."""
    from PIL import Image

    im = np.asarray(Image.open(path).convert("L"), dtype=np.float32) / 255
    ys, xs = np.nonzero(im < 0.5)
    y0, x0 = ys.min(), xs.min()
    im = im[y0 : ys.max() + 1, x0 : xs.max() + 1]
    scale = cfg.design_height_mm / cfg.px_mm / im.shape[0]
    size = (round(im.shape[1] * scale), round(im.shape[0] * scale))
    out = Image.fromarray((im * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    out = np.pad(np.asarray(out, dtype=np.float32) / 255, cfg.pad_px, constant_values=1.0)
    return out, (x0, y0, scale, cfg.pad_px)


def inflate(mask: np.ndarray) -> np.ndarray:
    """sqrt of the solution of lap(u) = -1 in mask, u = 0 outside it."""
    h, w = mask.shape
    idx = -np.ones(mask.shape, int)
    n = int(mask.sum())
    idx[mask] = np.arange(n)
    yy, xx = np.nonzero(mask)
    rows, cols, vals = [np.arange(n)], [np.arange(n)], [np.full(n, 4.0)]
    for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
        y2, x2 = yy + dy, xx + dx
        ok = (y2 >= 0) & (y2 < h) & (x2 >= 0) & (x2 < w)
        j = np.full(n, -1)
        j[ok] = idx[y2[ok], x2[ok]]
        ok = j >= 0
        rows.append(np.arange(n)[ok])
        cols.append(j[ok])
        vals.append(-np.ones(ok.sum()))
    a = csr_matrix((np.concatenate(vals), (np.concatenate(rows), np.concatenate(cols))), (n, n))
    u = np.zeros(mask.shape)
    u[mask] = spsolve(a.tocsc(), np.ones(n))
    return np.sqrt(np.maximum(u, 0))


def silhouette(lines: np.ndarray) -> np.ndarray:
    """Everything not reachable from the border through white space (the
    largest such piece, so stray specks are dropped)."""
    closed = ndi.binary_dilation(lines, iterations=2)
    lbl, _ = ndi.label(~closed)
    border = np.unique(np.r_[lbl[0], lbl[-1], lbl[:, 0], lbl[:, -1]])
    outside = np.isin(lbl, border[border > 0])
    sil = ndi.binary_fill_holes(~ndi.binary_dilation(outside, iterations=2))
    sil = ndi.binary_opening(sil, iterations=2)
    lbl, _ = ndi.label(sil)
    return lbl == np.argmax(np.bincount(lbl.ravel())[1:]) + 1


def zone_masks(regions: np.ndarray, crop, zones: dict[str, Zone]) -> dict[str, np.ndarray]:
    """Per zone, the regions that fall mostly inside its ellipses."""
    x0, y0, scale, pad = crop
    lbl, n = ndi.label(regions)
    yy, xx = np.mgrid[: regions.shape[0], : regions.shape[1]]
    sx, sy = (xx - pad) / scale + x0, (yy - pad) / scale + y0  # source-image coordinates
    sizes = np.bincount(lbl.ravel(), minlength=n + 1)
    out = {}
    for name, z in zones.items():
        area = np.zeros(regions.shape, bool)
        for cx, cy, rx, ry in z.ellipses:
            area |= ((sx - cx) / rx) ** 2 + ((sy - cy) / ry) ** 2 <= 1
        inside = np.bincount(lbl[area], minlength=n + 1)
        keep = inside > 0.6 * np.maximum(sizes, 1)
        keep[0] = False
        # take in the lines between selected regions so the lift is one piece
        out[name] = ndi.binary_closing(keep[lbl], iterations=3)
    return out


def zone_lift(masks: dict[str, np.ndarray], zones: dict[str, Zone], blend_px: float) -> np.ndarray:
    """Height field (mm) of the zones: full height inside, ramped at the
    edge. Zones of equal height are merged first, so where they touch
    there's no seam."""
    lift = np.zeros(next(iter(masks.values())).shape) if masks else 0.0
    for h in sorted({z.height_mm for z in zones.values()}):
        m = np.zeros_like(lift, dtype=bool)
        for name, z in zones.items():
            if z.height_mm == h:
                m |= masks[name]
        ramp = ndi.gaussian_filter(m.astype(float), blend_px / 2)
        lift = lift + h * np.clip(ramp * 2, 0, 1)
    return lift


def heightmap(im: np.ndarray, crop, cfg: ReliefConfig):
    """Relief height (mm) and silhouette for a padded greyscale drawing,
    cropped to the figure with a 1 px empty border. Also the zone masks
    (same crop) for the debug overlay."""
    lines = ndi.binary_closing(im < cfg.ink, iterations=1)  # bridge pinholes
    sil = silhouette(lines)
    regions = sil & ~lines

    f = 4  # the dome is smooth: solve it on a coarse grid
    dome = ndi.zoom(inflate(sil[::f, ::f]), f, order=1)
    dome = np.pad(dome, [(0, max(0, a - b)) for a, b in zip(sil.shape, dome.shape)])
    dome = dome[: sil.shape[0], : sil.shape[1]]
    dome /= dome.max()

    pillow = np.tanh(inflate(regions) / cfg.pillow_soft_px)

    masks = zone_masks(regions, crop, cfg.zones)
    lift = zone_lift(masks, cfg.zones, cfg.lift_blend_mm / cfg.px_mm)

    relief = cfg.dome_mm * dome + cfg.pillow_mm * pillow + lift
    relief = ndi.gaussian_filter(relief, 0.6)
    relief = np.maximum(relief, 0)  # a pushed-back zone never digs below the slab
    relief[~sil] = 0

    ys, xs = np.nonzero(sil)
    box = np.s_[ys.min() - 1 : ys.max() + 2, xs.min() - 1 : xs.max() + 2]
    return relief[box], sil[box], {k: m[box] for k, m in masks.items()}, box


def encode(relief: np.ndarray, sil: np.ndarray) -> tuple[np.ndarray, float]:
    """8-bit heightmap: 0 outside, 1..255 inside. Returns it and the relief
    height (mm) that 255 stands for."""
    rmax = float(relief[sil].max())
    png = np.zeros(sil.shape, np.uint8)
    png[sil] = 1 + np.round(relief[sil] / rmax * 254).astype(np.uint8)
    return png, rmax


def constants_scad(name: str, png: np.ndarray, rmax: float, design_height_mm: float) -> str:
    h, w = png.shape
    return (
        "// Generated by make_heightmaps.py; do not edit. Rerun it instead.\n"
        f"// Size of {name}_heightmap.png and the scale of its pixel values.\n"
        f"HEIGHTMAP_W = {w};  // px\n"
        f"HEIGHTMAP_H = {h};  // px\n"
        f"HEIGHTMAP_FIGURE_H = {h - 2};  // px, rows the figure spans (a 1 px empty border all round)\n"
        f"HEIGHTMAP_RELIEF_MAX = {rmax:.3f};  // mm above the base at value 255, at the design size\n"
        f"HEIGHTMAP_DESIGN_HEIGHT = {design_height_mm:g};  // mm, figure height the relief was tuned at\n"
    )


OVERLAY_COLOURS = ([1, 0.3, 0.3], [0.3, 0.5, 1], [0.3, 0.85, 0.3], [0.9, 0.7, 0.1], [0.8, 0.3, 0.9])


def write_debug(debug: Path, im, box, relief, sil, masks, px_mm: float):
    from PIL import Image

    debug.mkdir(parents=True, exist_ok=True)
    rgb = np.dstack([im[box]] * 3)
    for i, m in enumerate(masks.values()):
        rgb[m] = 0.5 * rgb[m] + 0.5 * np.array(OVERLAY_COLOURS[i % len(OVERLAY_COLOURS)])
    Image.fromarray((rgb * 255).astype(np.uint8)).save(debug / "lift_overlay.png")
    gy, gx = np.gradient(relief, px_mm)
    nrm = np.dstack([-gx, gy, np.ones_like(relief)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    light = np.array([-0.5, 0.6, 0.65])
    shade = np.clip(nrm @ (light / np.linalg.norm(light)), 0, 1)
    out = np.dstack([0.78 * shade + 0.12, 0.62 * shade + 0.1, 0.4 * shade + 0.08])
    out[~sil] = 0.95
    Image.fromarray((out * 255).astype(np.uint8)).save(debug / "shaded.png")


def build(cfg: ReliefConfig, debug: Path | None = None):
    from PIL import Image

    im, crop = load(cfg.source, cfg)
    relief, sil, masks, box = heightmap(im, crop, cfg)
    png, rmax = encode(relief, sil)
    Image.fromarray(png).save(cfg.out_dir / f"{cfg.name}_heightmap.png", optimize=True)
    (cfg.out_dir / f"{cfg.name}_relief_constants.scad").write_text(
        constants_scad(cfg.name, png, rmax, cfg.design_height_mm)
    )
    h, w = png.shape
    print(f"{w}x{h} px, figure {(w - 2) * cfg.px_mm:.1f} x {(h - 2) * cfg.px_mm:.1f} mm, relief max {rmax:.2f} mm")
    if debug:
        write_debug(debug, im, box, relief, sil, masks, cfg.px_mm)


def main(
    configs: list[ReliefConfig],
    description: str,
    argv: list[str] | None = None,
    builders: dict[str, Callable[[Path | None], None]] | None = None,
):
    """CLI: build the named reliefs (all of them by default, in order).

    builders adds reliefs that aren't made from line art: name -> a function
    taking the debug directory (or None). They run after the configs, so
    they can read what the configs wrote."""
    jobs: dict[str, Callable[[Path | None], None]] = {c.name: (lambda d, c=c: build(c, d)) for c in configs}
    jobs.update(builders or {})
    ap = argparse.ArgumentParser(description=description)
    ap.add_argument("names", nargs="*", help=f"reliefs to build: {', '.join(jobs)} (default: all)")
    ap.add_argument("--debug", type=Path, help="write a zone overlay and shaded preview per relief under here")
    args = ap.parse_args(argv)
    unknown = set(args.names) - set(jobs)
    if unknown:
        ap.error(f"unknown relief(s): {', '.join(sorted(unknown))}")
    for name in [n for n in jobs if n in args.names] if args.names else jobs:
        print(f"{name}: ", end="")
        jobs[name](args.debug / name if args.debug else None)
