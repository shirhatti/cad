// Om Medal
//
// The Om at the centre of the torana, held between Hanuman and Garuda. The
// glyph's pieces can't stand alone, so they sit on a round medal laid out
// like the artwork's: a small Om, a ring of radiating teardrops, and a plain
// rim, on a thin disc so the emboss stands out.
//
// Flat-backed: hang it, stand it, or glue it to the torana backing. The top
// is contoured from om_heightmap.png, which make_heightmaps.py builds from
// the glyph in source/ (om_medal()). Size and depth are adjustable here
// without rerunning the generator.
//
// DATUM: figure centred on X and Y, flat back on Z = 0.
// PRINT ORIENTATION: as modelled, flat back on the bed. No supports.

include <om_relief_constants.scad>

/* [Size] */
// Diameter of the medal
figure_height = 45; // [25:5:120]
// Flat slab under the relief, the thickness at the outline
base_thickness = 2; // [1:0.2:5]
// Relief depth, as a percentage of the depth it was designed with (scales with the height)
relief_depth = 100; // [25:5:200]

/* [Hidden] */
include <relief_lib.scad>

echo(str("Om medal: ", figure_width, " x ", figure_height, " x ", total_height, " mm"));

if (is_undef(RENDER_RELIEF) ? true : RENDER_RELIEF)
    color("gold") heightmap_relief() surface(file = "om_heightmap.png");
