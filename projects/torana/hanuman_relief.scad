// Hanuman Bas-Relief
//
// A kneeling, praying Hanuman, the left-hand figure of the torana (he
// faces right, towards the Om). The face and hands are raised in front of
// the body.
//
// Flat-backed and cut to its outline: hang it, stand it, or glue it to the
// torana backing. The top is contoured from hanuman_heightmap.png, which
// make_heightmaps.py generates from the line art in source/ (each area
// between the lines is puffed up like a cushion; the lines become grooves).
// Size and depth are adjustable here without rerunning the generator.
//
// DATUM: figure centred on X and Y, flat back on Z = 0.
// PRINT ORIENTATION: as modelled, flat back on the bed. No supports.

include <hanuman_relief_constants.scad>

/* [Size] */
// Height, crown tip to lowest foot (the width follows)
figure_height = 150; // [80:5:240]
// Flat slab under the relief, the thickness at the outline
base_thickness = 2; // [1:0.2:5]
// Relief depth, as a percentage of the depth it was designed with (scales with the height)
relief_depth = 100; // [25:5:200]

/* [Hidden] */
include <relief_lib.scad>

echo(str("Hanuman relief: ", figure_width, " x ", figure_height, " x ", total_height, " mm"));

if (is_undef(RENDER_RELIEF) ? true : RENDER_RELIEF)
    color("burlywood") heightmap_relief() surface(file = "hanuman_heightmap.png");
