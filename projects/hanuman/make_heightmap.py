"""Turn the Hanuman line art into a bas-relief heightmap for hanuman_relief.scad.

    uv run --with pillow python projects/hanuman/make_heightmap.py [--debug DIR]

Writes hanuman_heightmap.png (8-bit, read by OpenSCAD's surface()) and
hanuman_relief_constants.scad (its size and height scale) next to this file.
Rerun it after changing the source drawing or the tuning values below.

Technique: inflation, as in sketch-based modelling (Teddy, Lumo,
Ink-and-Ray). The drawing's lines split the figure into closed regions.
Each region is inflated by solving Poisson's equation lap(u) = -1 with
u = 0 on its boundary; sqrt(u) gives a rounded, pillow-like cross-section
whose height grows with the region's width. A coarser inflation of the
whole silhouette domes the figure, the lines stay low and become grooves,
and hand-picked regions (face, hands) are lifted so they stand in front.

PNG encoding: 0 = outside the figure; 1..255 = inside, with relief height
(v - 1) / 254 * RELIEF_MAX_MM above the base slab.
"""

import argparse
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi
from scipy.sparse import csr_matrix
from scipy.sparse.linalg import spsolve

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "source" / "hanuman_line_art.jpg"

PX_MM = 0.25  # heightmap pixel size at the design height
DESIGN_HEIGHT_MM = 150.0  # figure height the tuning below is in mm for
INK = 0.55  # luminance below this is a line
DOME_MM = 5.0  # overall silhouette dome
PILLOW_MM = 3.5  # max height of a region's pillow
PILLOW_SOFT_PX = 6.0  # tanh knee: wider regions saturate instead of towering
LIFT_MM = 2.0  # extra height for the face and hands
LIFT_BLEND_MM = 1.0  # how softly a lifted region ramps up from its neighbours
PAD_PX = 8  # white border around the drawing while segmenting

# Lifted parts, as ellipses (cx, cy, rx, ry) in source-image pixels. A
# region between lines is lifted when most of it falls inside one.
LIFT_ZONES = {
    "face": [(522, 335, 62, 58)],
    # palms, then the near forearm, wrist bracelet and the far wrist's beads
    "hands": [(628, 525, 46, 52), (505, 590, 45, 25), (550, 584, 22, 30), (612, 612, 38, 22)],
}


def load(path: Path):
    """Greyscale in [0, 1]: cropped to the ink, resampled so the ink spans
    DESIGN_HEIGHT_MM at PX_MM, then padded with white. Also returns the
    mapping (x0, y0, scale, pad) back to source pixels."""
    im = np.asarray(Image.open(path).convert("L"), dtype=np.float32) / 255
    ys, xs = np.nonzero(im < 0.5)
    y0, x0 = ys.min(), xs.min()
    im = im[y0 : ys.max() + 1, x0 : xs.max() + 1]
    scale = DESIGN_HEIGHT_MM / PX_MM / im.shape[0]
    size = (round(im.shape[1] * scale), round(im.shape[0] * scale))
    out = Image.fromarray((im * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    out = np.pad(np.asarray(out, dtype=np.float32) / 255, PAD_PX, constant_values=1.0)
    return out, (x0, y0, scale, PAD_PX)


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
    """Everything not reachable from the border through white space."""
    closed = ndi.binary_dilation(lines, iterations=2)
    lbl, _ = ndi.label(~closed)
    border = np.unique(np.r_[lbl[0], lbl[-1], lbl[:, 0], lbl[:, -1]])
    outside = np.isin(lbl, border[border > 0])
    sil = ndi.binary_fill_holes(~ndi.binary_dilation(outside, iterations=2))
    sil = ndi.binary_opening(sil, iterations=2)
    lbl, _ = ndi.label(sil)
    return lbl == np.argmax(np.bincount(lbl.ravel())[1:]) + 1


def lift_mask(regions: np.ndarray, crop) -> dict[str, np.ndarray]:
    """Per lift zone, the regions that fall mostly inside its ellipses."""
    x0, y0, scale, pad = crop
    lbl, n = ndi.label(regions)
    yy, xx = np.mgrid[: regions.shape[0], : regions.shape[1]]
    sx, sy = (xx - pad) / scale + x0, (yy - pad) / scale + y0  # source-image coordinates
    sizes = np.bincount(lbl.ravel(), minlength=n + 1)
    out = {}
    for name, ellipses in LIFT_ZONES.items():
        zone = np.zeros(regions.shape, bool)
        for cx, cy, rx, ry in ellipses:
            zone |= ((sx - cx) / rx) ** 2 + ((sy - cy) / ry) ** 2 <= 1
        inside = np.bincount(lbl[zone], minlength=n + 1)
        keep = inside > 0.6 * np.maximum(sizes, 1)
        keep[0] = False
        sel = keep[lbl]
        # take in the lines between selected regions so the lift is one piece
        out[name] = ndi.binary_closing(sel, iterations=3)
    return out


def build(debug: Path | None = None):
    im, crop = load(SOURCE)
    lines = ndi.binary_closing(im < INK, iterations=1)  # bridge pinholes
    sil = silhouette(lines)
    regions = sil & ~lines

    f = 4  # the dome is smooth: solve it on a coarse grid
    dome = ndi.zoom(inflate(sil[::f, ::f]), f, order=1)
    dome = np.pad(dome, [(0, max(0, a - b)) for a, b in zip(sil.shape, dome.shape)])
    dome = dome[: sil.shape[0], : sil.shape[1]]
    dome /= dome.max()

    pillow = np.tanh(inflate(regions) / PILLOW_SOFT_PX)

    lifts = lift_mask(regions, crop)
    lifted = np.zeros(sil.shape, bool)
    for m in lifts.values():
        lifted |= m
    lift = ndi.gaussian_filter(lifted.astype(float), LIFT_BLEND_MM / PX_MM / 2)
    lift = np.clip(lift * 2, 0, 1)  # full height inside, soft only at the edge

    relief = DOME_MM * dome + PILLOW_MM * pillow + LIFT_MM * lift
    relief = ndi.gaussian_filter(relief, 0.6)
    relief[~sil] = 0

    # crop to the figure, keeping a 1 px border of "outside" all round
    ys, xs = np.nonzero(sil)
    box = np.s_[ys.min() - 1 : ys.max() + 2, xs.min() - 1 : xs.max() + 2]
    sil, relief = sil[box], relief[box]

    rmax = float(relief[sil].max())
    png = np.zeros(sil.shape, np.uint8)
    png[sil] = 1 + np.round(relief[sil] / rmax * 254).astype(np.uint8)
    Image.fromarray(png).save(HERE / "hanuman_heightmap.png", optimize=True)

    h, w = png.shape
    (HERE / "hanuman_relief_constants.scad").write_text(
        "// Generated by make_heightmap.py; do not edit. Rerun it instead.\n"
        "// Size of hanuman_heightmap.png and the scale of its pixel values.\n"
        f"HEIGHTMAP_W = {w};  // px\n"
        f"HEIGHTMAP_H = {h};  // px\n"
        f"HEIGHTMAP_FIGURE_H = {h - 2};  // px, rows the figure spans (a 1 px empty border all round)\n"
        f"HEIGHTMAP_RELIEF_MAX = {rmax:.3f};  // mm above the base at value 255, at the design size\n"
        f"HEIGHTMAP_DESIGN_HEIGHT = {DESIGN_HEIGHT_MM:g};  // mm, figure height the relief was tuned at\n"
    )
    print(f"{w}x{h} px, figure {(w - 2) * PX_MM:.1f} x {(h - 2) * PX_MM:.1f} mm, relief max {rmax:.2f} mm")

    if debug:
        debug.mkdir(parents=True, exist_ok=True)
        rgb = np.dstack([im[box]] * 3)
        for colour, m in zip(([1, 0.3, 0.3], [0.3, 0.5, 1]), lifts.values()):
            m = m[box]
            rgb[m] = 0.5 * rgb[m] + 0.5 * np.array(colour)
        Image.fromarray((rgb * 255).astype(np.uint8)).save(debug / "lift_overlay.png")
        gy, gx = np.gradient(relief, PX_MM)
        nrm = np.dstack([-gx, gy, np.ones_like(relief)])
        nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
        light = np.array([-0.5, 0.6, 0.65])
        shade = np.clip(nrm @ (light / np.linalg.norm(light)), 0, 1)
        out = np.dstack([0.78 * shade + 0.12, 0.62 * shade + 0.1, 0.4 * shade + 0.08])
        out[~sil] = 0.95
        Image.fromarray((out * 255).astype(np.uint8)).save(debug / "shaded.png")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--debug", type=Path, help="write a lift overlay and shaded preview here")
    build(ap.parse_args().debug)
