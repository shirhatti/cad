// Jellyfish Attack — slam station
//
// Part 4 of the multi-part Jellyfish Attack set: a track module of its own.
// Two posts hold a big slam tentacle on M3 pivot screws. Cock it by lifting
// the arm up the side facing the oncoming car and over the top, until it
// stands just past upright, leaning on the stop screws.
// Its thin trigger tentacle then hangs into the lane. A car that hits the
// trigger tips the arm back over the top, and it slams down through the
// lane behind the car, swinging like a pendulum.
//
// Put it on the track at least ~70 mm before the tower (or anything else
// tall), so the swinging arm clears it.
//
// INSERTS (4x M3x5x5): one into the outer face of each post, at the pivot
// hole, and one into the back of each stop boss, pressed in until flush.
// SCREWS: 2x M3x12 in from outside at the pivots; their tips are the pins
// the arm turns on. 2x M3x16 into the stop bosses from the back; their
// tips are what the cocked arm leans on.
//
// SETTING THE STOPS: screw each stop screw in until its head seats, then
// back it out about 4 turns (2 mm) for the nominal lean. Each turn changes
// the lean by about 1.5 degrees: back out for a steadier arm that needs a
// harder hit, screw in for a hair trigger. Set both screws the same.
//
// WEIGHT: a well at each corner takes a stack of coins (US quarters by
// default) so the slam doesn't shove the station along the track.
//
// PRINT ORIENTATION: as laid out. The station prints upright; the stop
// bosses have 45-degree undersides. The arm prints flat.

include <jellyfish_attack_lib.scad>

/* [Weight] */
// Diameter of the coins the corner wells take (mm)
coin_diameter = 24.26; // [15:0.01:32]
// Thickness of one coin (mm)
coin_thickness = 1.75; // [1:0.05:3.5]
// Coins in each well's stack
coins_per_stack = 6; // [2:1:12]

/* [Layout] */
// Gap between the station and the arm on the plate
plate_gap = 8; // [4:1:20]

/* [Rendering] */
// Curve resolution
$fn = 48; // [24:8:96]

if (is_undef(RENDER_PLATE) ? true : RENDER_PLATE) {
    slam_station_base();
    translate([pivot_x + 2 * well_outer_r + plate_gap + slam_hub_length / 2, 0, 0])
        slam_arm();
}
