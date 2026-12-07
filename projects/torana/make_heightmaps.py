"""Turn the torana's line art into bas-relief heightmaps for its *_relief.scad models.

    uv run --with pillow python projects/torana/make_heightmaps.py [NAME ...] [--debug DIR]

For each figure (all by default) writes <name>_heightmap.png and
<name>_relief_constants.scad next to this file. Rerun after changing a
source drawing or its tuning below. The technique is shared and lives in
scripts/relief.py; each ReliefConfig field is documented there.

The Om is different: its glyph is solid strokes in separate pieces, so
om_medal() sets it on a round medal (see there) instead of reading lines.

Zones are ellipses (cx, cy, rx, ry) in source-image pixels. A region
between lines joins a zone when most of it falls inside one of its
ellipses, and is raised (or with a negative height, pushed back) by the
zone's height, blended at its edge.
"""

from pathlib import Path

import numpy as np
from scipy import ndimage as ndi

from scripts.relief import ReliefConfig, Zone, constants_scad, encode, inflate, main, write_debug

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "source"
LIFT_MM = 2.0  # face and hands stand in front of the body
WINGS_MM = -1.5  # Garuda's wings sit behind the body
ORNAMENT_MM = -0.8  # the emblems' flames and scrolls sit behind the wheel and shell

# The figures are tuned at 150 mm tall on a 0.25 mm grid (the defaults).
# The emblems are smaller (60 mm), so they get a finer grid and shallower
# relief; pillow_soft_px is kept at 1.5 mm so the cushions round the same.
EMBLEM_MM = 60.0
EMBLEM_PX_MM = 0.15
EMBLEM = dict(
    design_height_mm=EMBLEM_MM,
    px_mm=EMBLEM_PX_MM,
    dome_mm=2.0,
    pillow_mm=2.0,
    pillow_soft_px=1.5 / EMBLEM_PX_MM,
    lift_blend_mm=0.6,
)

CONFIGS = [
    ReliefConfig(
        name="hanuman",
        source=SOURCE / "hanuman_line_art.jpg",
        out_dir=HERE,
        zones={
            "face": Zone(LIFT_MM, [(522, 335, 62, 58)]),
            # palms, then the near forearm, wrist bracelet and the far wrist's beads
            "hands": Zone(LIFT_MM, [(628, 525, 46, 52), (505, 590, 45, 25), (550, 584, 22, 30), (612, 612, 38, 22)]),
        },
    ),
    ReliefConfig(
        name="garuda",
        source=SOURCE / "garuda_line_art.jpg",
        out_dir=HERE,
        zones={
            "face": Zone(LIFT_MM, [(360, 365, 85, 85)]),
            # praying palms and the cuffs under them, then the near bracelet
            "hands": Zone(LIFT_MM, [(265, 560, 60, 95), (345, 585, 40, 30)]),
            "wings": Zone(WINGS_MM, [(160, 370, 130, 190), (700, 390, 165, 175)]),
        },
    ),
    ReliefConfig(
        name="chakra",
        source=SOURCE / "chakra_line_art.png",
        out_dir=HERE,
        **EMBLEM,
        zones={
            # the four flames: top, bottom, left, right
            "flames": Zone(ORNAMENT_MM, [(448, 100, 75, 65), (448, 775, 75, 70), (95, 440, 80, 125), (800, 440, 80, 125)]),
        },
    ),
    ReliefConfig(
        name="shankha",
        source=SOURCE / "shankha_line_art.png",
        out_dir=HERE,
        **EMBLEM,
        zones={
            # the scrolls either side of the shell
            "scrolls": Zone(ORNAMENT_MM, [(140, 370, 80, 140), (705, 370, 80, 140)]),
        },
    ),
]


# --- Om medal ---------------------------------------------------------------
# The glyph's pieces (bindu, crescent, body) can't stand alone, so they sit
# on a disc, laid out like the torana artwork's: a small Om in the middle,
# a ring of radiating teardrops ("spades", point outward, each with a dot)
# around it, and a plain raised rim. The disc is kept thin with a gently
# domed field; the strokes and teardrops are inflated into rounded cushions.
OM_DIAMETER_MM = 45.0  # the artwork's disc is ~0.3x the figures' height
OM_PX_MM = 0.1
OM_GLYPH_R_MM = 10.0  # the glyph fits inside this radius (~0.43 of the disc's width, as drawn)
OM_RIM_MM = 2.0  # width of the rim band
OM_RIM_EDGE_MM = 1.5  # relief at the medal's outer edge
OM_RIM_CREST_MM = 3.0  # relief at the top of the rim
OM_FIELD_EDGE_MM = 1.2  # field relief at the inside of the rim
OM_FIELD_CENTRE_MM = 1.8  # field relief at the centre (a gentle dome)
OM_SPADES = 24
OM_SPADE_R0_MM = 11.5  # radius of a teardrop's round end
OM_SPADE_LEN_MM = 6.0  # round end to point
OM_SPADE_W_MM = 2.6  # widest
OM_SPADE_DOT_MM = 1.2  # diameter of the dot beyond each point
OM_SPADE_MM = 1.5  # teardrop and dot height above the field
OM_STROKE_MM = 5.0  # Om stroke cushion height (the widest strokes reach ~3.4 mm)
OM_SOFT_MM = 1.0  # tanh knee: thick strokes get flat tops, thin ones stay round


def om_glyph(size_px: int) -> np.ndarray:
    """The glyph as a size_px square mask, centred, fitting OM_GLYPH_R_MM."""
    from PIL import Image

    im = np.asarray(Image.open(SOURCE / "om_glyph.png").convert("L"), dtype=np.float32) / 255
    ink = im < 0.5
    lbl, _ = ndi.label(ink)
    sizes = np.bincount(lbl.ravel())
    ink = (sizes > 0.01 * sizes[1:].max())[lbl] & (lbl > 0)  # drop specks
    ys, xs = np.nonzero(ink)
    cy, cx = (ys.min() + ys.max()) / 2, (xs.min() + xs.max()) / 2
    reach = np.hypot(ys - cy, xs - cx).max()  # source px from the centre to the farthest ink
    scale = OM_GLYPH_R_MM / OM_PX_MM / reach
    big = Image.fromarray((im * 255).astype(np.uint8)).resize(
        (round(im.shape[1] * scale), round(im.shape[0] * scale)), Image.LANCZOS
    )
    out = np.full((size_px, size_px), 255, np.uint8)
    ox, oy = round(size_px / 2 - cx * scale), round(size_px / 2 - cy * scale)
    src = np.asarray(big)
    y0, x0 = max(0, -oy), max(0, -ox)
    y1, x1 = min(src.shape[0], size_px - oy), min(src.shape[1], size_px - ox)
    out[oy + y0 : oy + y1, ox + x0 : ox + x1] = src[y0:y1, x0:x1]
    glyph = out < 128
    lbl, _ = ndi.label(glyph)
    sizes = np.bincount(lbl.ravel())
    return (sizes > 0.01 * sizes[1:].max())[lbl] & (lbl > 0)


def om_medal(debug: Path | None = None):
    n = round(OM_DIAMETER_MM / OM_PX_MM)  # disc diameter in px
    size = n + 2  # 1 px empty border all round
    c = (size - 1) / 2
    yy, xx = np.mgrid[:size, :size]
    r = np.hypot(yy - c, xx - c) * OM_PX_MM  # mm from the centre
    R = OM_DIAMETER_MM / 2
    disc = r <= R

    r_field = R - OM_RIM_MM
    field = OM_FIELD_EDGE_MM + (OM_FIELD_CENTRE_MM - OM_FIELD_EDGE_MM) * np.sqrt(np.clip(1 - (r / r_field) ** 2, 0, 1))
    # rim: a rounded band, the edge -> crest -> field
    t = np.clip((r - r_field) / OM_RIM_MM, 0, 1)  # 0 at the field, 1 at the edge
    rim = np.where(
        t < 0.5,
        OM_FIELD_EDGE_MM + (OM_RIM_CREST_MM - OM_FIELD_EDGE_MM) * np.sin(np.pi * t),
        OM_RIM_EDGE_MM + (OM_RIM_CREST_MM - OM_RIM_EDGE_MM) * np.sin(np.pi * t),
    )
    base = np.where(r <= r_field, field, rim)

    # teardrops: in each one's own frame, u runs out along its axis, v across
    ang = np.arctan2(yy - c, xx - c)
    step = 2 * np.pi / OM_SPADES
    a = (ang + step / 2) % step - step / 2  # angle off the nearest teardrop's axis
    u = (r * np.cos(a) - OM_SPADE_R0_MM) / OM_SPADE_LEN_MM  # 0 at the round end, 1 at the point
    v = np.abs(r * np.sin(a))
    half_w = OM_SPADE_W_MM / 2 * np.sqrt(np.sin(np.pi * np.clip(u, 0, 1) * 0.999)) * (1 - np.clip(u, 0, 1)) ** 0.7
    half_w = np.where(u < 0.25, OM_SPADE_W_MM / 2 * np.sqrt(np.clip(1 - ((0.25 - u) / 0.25) ** 2, 0, 1)), half_w)
    spade = (u >= 0) & (u <= 1) & (v <= half_w)
    dot_u = OM_SPADE_R0_MM + OM_SPADE_LEN_MM + 0.5 + OM_SPADE_DOT_MM / 2
    spade |= np.hypot(r * np.cos(a) - dot_u, r * np.sin(a)) <= OM_SPADE_DOT_MM / 2
    soft = OM_SOFT_MM / OM_PX_MM
    spades = OM_SPADE_MM * np.tanh(inflate(spade) / (0.5 * soft))

    glyph = om_glyph(size) & disc
    cushion = OM_STROKE_MM * np.tanh(inflate(glyph) / soft)
    relief = ndi.gaussian_filter(base + spades + cushion, 0.6)
    relief[~disc] = 0

    png, rmax = encode(relief, disc)
    from PIL import Image

    Image.fromarray(png).save(HERE / "om_heightmap.png", optimize=True)
    (HERE / "om_relief_constants.scad").write_text(constants_scad("om", png, rmax, OM_DIAMETER_MM))
    print(
        f"{size}x{size} px, disc {OM_DIAMETER_MM:g} mm, {OM_SPADES} spades, relief max {rmax:.2f} mm"
    )
    if debug:
        write_debug(debug, np.where(glyph, 0.0, 1.0), np.s_[:, :], relief, disc, {}, OM_PX_MM)


if __name__ == "__main__":
    main(CONFIGS, __doc__.split("\n")[0], builders={"om": om_medal})
