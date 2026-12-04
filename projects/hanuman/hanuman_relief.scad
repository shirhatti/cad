// Hanuman Bas-Relief
//
// A kneeling, praying Hanuman as a flat-backed relief: hang it on a wall,
// stand it on a shelf, or glue it to a plaque. The figure is cut to its
// outline; the top is contoured so the drawing reads as 3D, with the face
// and hands raised in front of the body.
//
// The contour comes from hanuman_heightmap.png, generated from the line art
// in source/ by make_heightmap.py (region inflation: each area between the
// lines is puffed up like a cushion, the lines become grooves). This file
// only scales it and cuts it to shape, so size and depth are adjustable here
// without rerunning the generator.
//
// DATUM: figure centred on X and Y, flat back on Z = 0.
// PRINT ORIENTATION: as modelled, flat back on the bed. No supports.

include <hanuman_relief_constants.scad>

/* [Size] */
// Height of the figure, crown tip to lowest foot (the width follows)
figure_height = 150; // [80:5:240]
// Flat slab under the relief, the thickness at the outline
base_thickness = 2; // [1:0.2:5]
// Relief depth, as a percentage of the depth it was designed with (scales with the figure height)
relief_depth = 100; // [25:5:200]

/* [Hidden] */
LEVEL = 100 / 255;  // surface() height per pixel-value step
CUT = 1000;         // z stretch that turns the heightmap into an outline prism
eps = 0.01;

// mm per heightmap pixel. The outline is cut halfway between pixel centres,
// so the figure spans HEIGHTMAP_FIGURE_H pixels.
px = figure_height / HEIGHTMAP_FIGURE_H;
// Tallest relief point above the slab, mm
relief_mm = HEIGHTMAP_RELIEF_MAX * relief_depth / 100 * figure_height / HEIGHTMAP_DESIGN_HEIGHT;
total_height = base_thickness + relief_mm;
k = relief_mm / (254 * LEVEL);     // z scale: pixel value 1 -> 0 mm, 255 -> relief_mm

assert(total_height < CUT * LEVEL / 2, "relief too tall for the outline prism");
echo(str("Hanuman relief: ", (HEIGHTMAP_W - 2) * px, " x ", figure_height,
         " x ", total_height, " mm"));

// In heightmap pixels: x 0..W-1, y 0..H-1, z = value * LEVEL (bottom at -1).
// A literal file name, so scad-tools sees the PNG as a cache dependency.
module heightmap() surface(file = "hanuman_heightmap.png");

// Pixels with a value above 0 are the figure. Stretching the heightmap
// tall and cutting it halfway up the first step leaves a prism of the
// outline, z 0..h.
module outline_prism(h) {
    z0 = CUT * LEVEL / 2;
    translate([0, 0, -z0]) intersection() {
        scale([1, 1, CUT]) heightmap();
        translate([-1, -1, z0]) cube([HEIGHTMAP_W + 1, HEIGHTMAP_H + 1, h]);
    }
}

// The slab plus the contoured top, uncut.
module relief_body() {
    translate([-1, -1, -eps]) cube([HEIGHTMAP_W + 1, HEIGHTMAP_H + 1, base_thickness + 2 * eps]);
    translate([0, 0, base_thickness - LEVEL * k]) scale([1, 1, k]) heightmap();
}

// render(): the preview renderer can't draw the stretched outline prism
// (a 400 mm tall intersection), so build the real mesh even in previews.
module hanuman_relief() {
    render() scale([px, px, 1])
        translate([-(HEIGHTMAP_W - 1) / 2, -(HEIGHTMAP_H - 1) / 2, 0])
            intersection() {
                outline_prism(total_height + 1);
                relief_body();
            }
}

if (is_undef(RENDER_RELIEF) ? true : RENDER_RELIEF)
    color("burlywood") hanuman_relief();
