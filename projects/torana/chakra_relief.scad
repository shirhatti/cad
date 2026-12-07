// Chakra Bas-Relief
//
// Sudarshana chakra emblem for the torana's left pillar: a petalled wheel
// in a beaded ring, with flames at the four points set back behind it.
//
// Flat-backed and cut to its outline: hang it, stand it, or glue it to the
// torana backing. The top is contoured from chakra_heightmap.png, which
// make_heightmaps.py generates from the line art in source/ (each area
// between the lines is puffed up like a cushion; the lines become grooves).
// Size and depth are adjustable here without rerunning the generator.
//
// DATUM: figure centred on X and Y, flat back on Z = 0.
// PRINT ORIENTATION: as modelled, flat back on the bed. No supports.

include <chakra_relief_constants.scad>

/* [Size] */
// Height, top flame to bottom flame (the width follows)
figure_height = 60; // [30:5:150]
// Flat slab under the relief, the thickness at the outline
base_thickness = 2; // [1:0.2:5]
// Relief depth, as a percentage of the depth it was designed with (scales with the height)
relief_depth = 100; // [25:5:200]

/* [Hidden] */
include <relief_lib.scad>

echo(str("Chakra relief: ", figure_width, " x ", figure_height, " x ", total_height, " mm"));

if (is_undef(RENDER_RELIEF) ? true : RENDER_RELIEF)
    color("gold") heightmap_relief() surface(file = "chakra_heightmap.png");
