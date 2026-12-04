# Hanuman Bas-Relief

A kneeling, praying Hanuman as a 3D-printable relief with a flat back. It's
cut to the figure's outline and contoured so the line drawing reads as
sculpted: every area between the lines is gently domed, the lines are
grooves, and the face and hands are raised in front of the body.

| Model | Size (default) | Print (default) |
| --- | --- | --- |
| `hanuman_relief.scad` | 138 x 150 x 10.4 mm | ~2h30m, 39 g (PLA, A1 profile) |

## Customizer options

- `figure_height`: 80–240 mm; the width follows (it fits the A1 plate at 240)
- `base_thickness`: the flat slab under the relief, at the outline
- `relief_depth`: % of the designed depth; scales with the figure height too

Print flat side down. No supports: the top is a heightfield, so nothing
overhangs. A 0.4 mm nozzle resolves the grooves at the default size; go
bigger (180 mm+) for crisper beads and crown detail.

## How the contour is made

The model is a heightmap (`hanuman_heightmap.png`) that `hanuman_relief.scad`
reads with `surface()`, scales, and cuts to the outline. The heightmap is
generated from the line art in `source/` by `make_heightmap.py`:

1. **Regions.** The lines split the figure into closed regions. The outline is
   everything that can't be reached from the page edge through white space.
2. **Inflation.** Each region is inflated by solving Poisson's equation
   (∇²u = −1, u = 0 on its boundary) and taking √u. This gives a rounded,
   cushion-like cross-section whose height grows with the region's width;
   a `tanh` knee keeps big areas (the cloth) from towering over small ones.
   This is the technique behind sketch-based modelling tools such as
   Teddy, Lumo and Ink-and-Ray.
3. **Dome.** A coarser inflation of the whole outline domes the figure.
4. **Layers.** Regions inside the hand-placed `LIFT_ZONES` ellipses (face,
   hands) are raised by `LIFT_MM`, blended at their edges.
5. The lines stay low, so they read as carved grooves.

The PNG stores 0 outside the figure and 1–255 for the relief height, with
the scale in `hanuman_relief_constants.scad`. One step is ~0.03 mm at the
default size, well under a layer.

To change the contour (depth balance, which parts are raised), edit the
tuning values at the top of `make_heightmap.py` and rerun it:

```bash
uv run --with pillow python projects/hanuman/make_heightmap.py --debug /tmp/relief
```

`--debug` also writes `lift_overlay.png` (the raised regions tinted over the
drawing) and `shaded.png` (a lit preview of the heightmap). Commit the
regenerated PNG and constants, then run `just snapshot`.
