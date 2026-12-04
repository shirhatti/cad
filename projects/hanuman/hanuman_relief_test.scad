// Unit tests for the Hanuman bas-relief
//
// Checks the generated heightmap constants and that the Customizer's
// size and depth ranges stay printable and inside the outline prism.
//
// Run with: just test

/* [Hidden] */

RENDER_RELIEF = false;
include <hanuman_relief.scad>

echo("=== Hanuman Relief Tests ===");

BED = 256;          // Bambu Lab A1 plate, mm
MAX_HEIGHT = 240;   // figure_height slider maximum
MAX_DEPTH = 200;    // relief_depth slider maximum, %
MAX_BASE = 5;       // base_thickness slider maximum

// The generator's output is sane.
assert(HEIGHTMAP_W > 100 && HEIGHTMAP_H > 100, "FAIL: heightmap is suspiciously small");
assert(HEIGHTMAP_FIGURE_H == HEIGHTMAP_H - 2, "FAIL: heightmap should hug the figure with a 1 px border");
assert(HEIGHTMAP_RELIEF_MAX > 2 && HEIGHTMAP_RELIEF_MAX < 20,
    str("FAIL: relief max ", HEIGHTMAP_RELIEF_MAX, " mm is out of range"));
echo("PASS: heightmap constants are sane");

// The defaults give the designed relief.
assert(abs(relief_mm - HEIGHTMAP_RELIEF_MAX) < 1e-6, "FAIL: default relief isn't the designed depth");
echo("PASS: defaults reproduce the designed relief");

// The largest figure fits on the plate.
_max_w = MAX_HEIGHT * (HEIGHTMAP_W - 2) / HEIGHTMAP_FIGURE_H;
assert(_max_w < BED && MAX_HEIGHT < BED, str("FAIL: ", _max_w, " x ", MAX_HEIGHT, " mm overflows the plate"));
echo(str("PASS: largest figure (", _max_w, " x ", MAX_HEIGHT, " mm) fits the plate"));

// The tallest relief stays inside the outline prism's cut.
_max_total = MAX_BASE + HEIGHTMAP_RELIEF_MAX * MAX_DEPTH / 100 * MAX_HEIGHT / HEIGHTMAP_DESIGN_HEIGHT;
assert(_max_total + 1 < CUT * LEVEL / 2, str("FAIL: ", _max_total, " mm relief exceeds the outline prism"));
echo("PASS: deepest relief fits inside the outline prism");

// One heightmap step stays well under a layer at the default size, so the
// 8-bit quantisation doesn't print as terraces.
assert(relief_mm / 254 < 0.05, str("FAIL: height step ", relief_mm / 254, " mm is too coarse"));
echo("PASS: height steps are finer than a layer");

echo("=== All Hanuman relief tests passed ===");
