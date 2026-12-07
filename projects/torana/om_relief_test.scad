// Unit tests for the Om bas-relief
//
// Checks the generated heightmap constants and that the Customizer's size
// and depth ranges stay printable and inside the outline prism.
//
// Run with: just test

/* [Hidden] */

RENDER_RELIEF = false;
include <om_relief.scad>

RELIEF_NAME = "Om";
MAX_HEIGHT = 120;  // figure_height slider maximum
MAX_DEPTH = 200;   // relief_depth slider maximum, %
MAX_BASE = 5;      // base_thickness slider maximum
include <relief_test_lib.scad>
