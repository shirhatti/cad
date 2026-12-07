// Heightmap Bas-Relief Library
//
// Shared by the torana's *_relief.scad models. Each model includes its
// generated <name>_relief_constants.scad (HEIGHTMAP_*), declares its
// Customizer options (figure_height, base_thickness, relief_depth), then
// includes this file and calls:
//
//     heightmap_relief() surface(file = "<name>_heightmap.png");
//
// The surface() stays in the model with a literal file name so scad-tools
// sees the PNG as a cache dependency.
//
// Heightmap encoding (see scripts/relief.py): 0 = outside the figure;
// 1..255 = inside, with relief height (v - 1) / 254 * HEIGHTMAP_RELIEF_MAX
// above the slab at the design size.
//
// DATUM: figure centred on X and Y, flat back on Z = 0.

LEVEL = 100 / 255;  // surface() height per pixel-value step
CUT = 1000;         // z stretch that turns the heightmap into an outline prism
eps = 0.01;

// mm per heightmap pixel. The outline is cut halfway between pixel centres,
// so the figure spans HEIGHTMAP_FIGURE_H pixels.
px = figure_height / HEIGHTMAP_FIGURE_H;
figure_width = (HEIGHTMAP_W - 2) * px;
// Tallest relief point above the slab, mm
relief_mm = HEIGHTMAP_RELIEF_MAX * relief_depth / 100 * figure_height / HEIGHTMAP_DESIGN_HEIGHT;
total_height = base_thickness + relief_mm;
k = relief_mm / (254 * LEVEL);  // z scale: pixel value 1 -> 0 mm, 255 -> relief_mm

assert(total_height < CUT * LEVEL / 2, "relief too tall for the outline prism");

// children(0): the heightmap's surface(), in pixels: x 0..W-1, y 0..H-1,
// z = value * LEVEL. Pixels with a value above 0 are the figure; stretching
// the heightmap tall and cutting it halfway up the first step leaves a
// prism of the outline, z 0..h.
module outline_prism(h) {
    z0 = CUT * LEVEL / 2;
    translate([0, 0, -z0]) intersection() {
        scale([1, 1, CUT]) children(0);
        translate([-1, -1, z0]) cube([HEIGHTMAP_W + 1, HEIGHTMAP_H + 1, h]);
    }
}

// The slab plus the contoured top, uncut.
module relief_body() {
    translate([-1, -1, -eps]) cube([HEIGHTMAP_W + 1, HEIGHTMAP_H + 1, base_thickness + 2 * eps]);
    translate([0, 0, base_thickness - LEVEL * k]) scale([1, 1, k]) children(0);
}

// The finished relief, in mm. render(): the preview renderer can't draw the
// stretched outline prism (a 400 mm tall intersection), so build the real
// mesh even in previews.
module heightmap_relief() {
    render() scale([px, px, 1])
        translate([-(HEIGHTMAP_W - 1) / 2, -(HEIGHTMAP_H - 1) / 2, 0])
            intersection() {
                outline_prism(total_height + 1) children(0);
                relief_body() children(0);
            }
}
