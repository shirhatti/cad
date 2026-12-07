# Torana Bas-Reliefs

The figures and emblems of a temple arch (torana): Hanuman and Garuda
kneeling either side of a central Om, with the chakra and shankha on the
pillars below. Each is a separate 3D-printable relief with a flat back, cut
to its outline and contoured so the line drawing reads as sculpted: every
area between the lines is gently domed, the lines are grooves, and chosen
parts are raised or set back.

| Model | Size (default) | Print (default) |
| --- | --- | --- |
| `hanuman_relief.scad` | 138 x 150 x 10.4 mm | ~2h30m, 39 g |
| `garuda_relief.scad` | 158 x 150 x 11.4 mm | ~2h50m, 43 g |
| `chakra_relief.scad` | 64 x 60 x 5.5 mm | ~30m, 6 g |
| `shankha_relief.scad` | 53 x 60 x 5.9 mm | ~26m, 5 g |
| `om_relief.scad` | 45 mm dia. x 7.2 mm | ~27m, 5 g |

Print times are for PLA on the Bambu Lab A1 profile.

**Layout.** Hanuman faces right, so he goes on the left; Garuda faces left,
on the right; the Om medal sits between their hands. The default sizes keep
the reference artwork's proportions: the Om disc about 0.3x the figures'
height, the emblems about 0.4x. If you scale the set, scale every piece by
the same factor.

## Customizer options

Each model has the same three:

- `figure_height`: the piece's height; the width follows. Figures 80–240 mm
  (Garuda 230, so his wings fit the A1 plate), emblems 30–150 mm; for the
  Om it is the diameter, 25–120 mm.
- `base_thickness`: the flat slab under the relief, at the outline
- `relief_depth`: % of the designed depth; scales with the height too

Print flat side down. No supports: the top is a heightfield, so nothing
overhangs. Garuda's wing tips and the emblems' flame and scroll tips are the
thinnest parts; add a brim if they lift.

## Files

- `source/`: the line art, one drawing per piece (the Om's is its solid glyph)
- `make_heightmaps.py`: each piece's tuning; generates the heightmaps
- `<name>_heightmap.png`, `<name>_relief_constants.scad`: generated, committed
- `<name>_relief.scad`: the printable model (size and depth options)
- `relief_lib.scad`: what the models share (scale, cut to the outline)
- `<name>_relief_test.scad`, `relief_test_lib.scad`: unit tests

## How the contour is made

Each model is a heightmap PNG that `relief_lib.scad` reads with `surface()`,
scales, and cuts to the outline. `make_heightmaps.py` generates the
heightmaps from the line art, using the technique in `scripts/relief.py`:

1. **Regions.** The lines split the figure into closed regions. The outline is
   everything that can't be reached from the page edge through white space.
2. **Inflation.** Each region is inflated by solving Poisson's equation
   (∇²u = −1, u = 0 on its boundary) and taking √u. This gives a rounded,
   cushion-like cross-section whose height grows with the region's width;
   a `tanh` knee keeps big areas (the cloth) from towering over small ones.
   This is the technique behind sketch-based modelling tools such as
   Teddy, Lumo and Ink-and-Ray.
3. **Dome.** A coarser inflation of the whole outline domes the figure.
4. **Zones.** Regions inside hand-placed ellipses are raised or set back,
   blended at their edges:
   - Hanuman and Garuda: face and hands raised 2 mm; Garuda's wings set
     back 1.5 mm, so the body stands in front of them.
   - Chakra: the four flames set back 0.8 mm behind the wheel.
   - Shankha: the side scrolls set back 0.8 mm behind the shell.
5. The lines stay low, so they read as carved grooves.

The Om is different: its glyph is solid strokes in three separate pieces
(bindu, crescent, body), so `om_medal()` sets them on a disc instead of
reading lines. Laid out like the artwork's disc: a small Om (about 0.43 of
the width), a ring of 24 radiating teardrops with a dot past each point,
and a plain rim, on a thin, gently domed field. The strokes and teardrops
are inflated into cushions: the Om stands about 3.4 mm proud of the field,
the teardrops 1.5 mm.

The figures are tuned at 150 mm tall on a 0.25 mm grid; the emblems at
60 mm on a 0.15 mm grid with shallower relief, so their beads stay crisp.
The PNG stores 0 outside the figure and 1–255 for the relief height, with
the scale in the matching `_relief_constants.scad`. One step is a few
hundredths of a mm, well under a layer.

To change a contour (depth balance, zones), edit its `ReliefConfig` in
`make_heightmaps.py` and rerun it, for one piece or all of them:

```bash
uv run --with pillow python projects/torana/make_heightmaps.py garuda --debug /tmp/relief
```

`--debug` writes, per piece, `lift_overlay.png` (each zone tinted over the
drawing) and `shaded.png` (a lit preview of the heightmap). Commit the
regenerated PNGs and constants, then run `just snapshot`.
