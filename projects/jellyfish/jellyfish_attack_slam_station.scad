// Jellyfish Attack — slam station
//
// Part 4 of the multi-part Jellyfish Attack set: a track module of its own.
// Two posts hold a big slam tentacle on M3 pivot screws. Cock it by lifting
// the arm up the side facing the oncoming car and over the top, until it
// stands just past upright, leaning on the stops.
// Its thin trigger tentacle then hangs into the lane. A car that hits the
// trigger tips the arm back over the top, and it slams down through the
// lane behind the car, swinging like a pendulum.
//
// Put it on the track at least ~70 mm before the tower (or anything else
// tall), so the swinging arm clears it.
//
// INSERTS (2x M3x5x5): one into the outer face of each post, at the pivot
// hole, pressed in until flush. SCREWS: 2x M3x12 in from outside; their
// tips are the pins the arm turns on.
//
// PRINT ORIENTATION: as laid out. The station prints upright; the stops on
// the posts' inner faces have 45-degree undersides. The arm prints flat.

include <jellyfish_attack_lib.scad>

/* [Layout] */
// Gap between the station and the arm on the plate
plate_gap = 8; // [4:1:20]

/* [Rendering] */
// Curve resolution
$fn = 48; // [24:8:96]

if (is_undef(RENDER_PLATE) ? true : RENDER_PLATE) {
    slam_station_base();
    translate([slam_half_width + plate_gap + slam_hub_length / 2, 0, 0]) slam_arm();
}
