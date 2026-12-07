// Unit tests for the Garuda bas-relief
//
// Checks the generated heightmap constants and that the Customizer's size
// and depth ranges stay printable and inside the outline prism.
//
// Run with: just test

/* [Hidden] */

RENDER_RELIEF = false;
include <garuda_relief.scad>

RELIEF_NAME = "Garuda";
MAX_HEIGHT = 230;  // figure_height slider maximum
MAX_DEPTH = 200;   // relief_depth slider maximum, %
MAX_BASE = 5;      // base_thickness slider maximum
include <relief_test_lib.scad>
