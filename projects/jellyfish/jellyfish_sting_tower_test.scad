// Unit tests for the Jellyfish Sting Tower
//
// Checks that a 1:64 car fits through the tunnel, that the stinging gate
// actually catches it and can swing clear, and that track ends seat flush.
//
// Run with: just test
// Or: openscad --hardwarnings -o /dev/null \
//        projects/jellyfish/jellyfish_sting_tower_test.scad

/* [Hidden] */

// Include the design without rendering it, to read its derived dimensions.
RENDER_TOWER = false;
include <jellyfish_sting_tower.scad>

// Generous envelope of a 1:64 die-cast car (most are ~30 wide, 25-35 tall).
car_width = 35;
car_height = 38;

echo("=== Jellyfish Sting Tower Tests ===");

// ---- Track ends seat in the pockets, flush with the lane ------------------
assert(lane_width > track_width, "FAIL: track is wider than the lane");
assert(lane_width - track_width == 2 * track_clearance,
    "FAIL: lane clearance out of sync");
assert(track_thickness < deck_top - 1, "FAIL: pocket leaves under 1mm of base");
assert(pocket_start > stalk_radius + arm_depth,
    "FAIL: pocket runs under the stalk");
echo("PASS: track ends drop into flush pockets between the rails");

// ---- A car clears the tunnel and the rails --------------------------------
assert(lane_width > car_width, "FAIL: lane narrower than a car");
assert(tunnel_wall_height > car_height, "FAIL: tunnel roof lower than a car");
assert(stalk_min_radius - tunnel_width / 2 >= min_tunnel_wall,
    "FAIL: tunnel walls too thin");
assert(stalk_top - (deck_top + tunnel_apex) >= 8, "FAIL: roof too thin");
echo("PASS: a 1:64 car fits through the tunnel");

// ---- The gate catches the car but not on its rigid bar --------------------
gate_bar_bottom = axle_z - gate_bar / 2 - deck_top;   // above the lane
assert(gate_bar_bottom > car_height, "FAIL: car would jam on the gate bar");
assert(gate_floor_gap < 15, "FAIL: tentacle tips hang above low cars");
assert(gate_floor_gap > rail_height, "FAIL: tentacles would snag the rails");
echo("PASS: tentacles sweep the car; the axle bar clears it");

// ---- The gate swings freely inside the tunnel ------------------------------
assert(axle_z + gate_bar / 2 < deck_top + tunnel_wall_height,
    "FAIL: gate bar is up in the narrowing roof");
assert(gate_width < tunnel_width, "FAIL: gate rubs the tunnel walls");
assert(-axle_y - gate_bar / 2 > 0 && -axle_y + gate_bar / 2 < wall_front_y,
    "FAIL: gate bar sticks out of the tunnel mouth");
// Swung back level, the tentacle tips must stay inside the tunnel.
assert(axle_y + gate_reach < tunnel_back_y, "FAIL: tentacles hit the back of the tunnel");
echo("PASS: gate swings back without hitting the tunnel");

// ---- Axle -----------------------------------------------------------------
assert(axle_hole_snug > axle_diameter, "FAIL: axle will not enter the stalk");
assert(axle_hole_free - axle_diameter >= 0.5, "FAIL: gate will bind on the axle");
echo("PASS: axle snug in the stalk, free in the gate");

// ---- Trailing tentacles stay clear of the track, jaws and stalk -----------
samples = [for (tent = tentacles, i = [0:20]) let(t = i / 20,
        p = tentacle_point(tent, t),
        r = tentacle_tip_radius + (tentacle_top_radius - tentacle_tip_radius) * t)
    [p, r]];
// Lane and rails (and the track ends lying in it).
assert(min([for (q = samples) abs(q[0][0]) - q[1]]) > tunnel_width / 2,
    "FAIL: a tentacle hangs over the lane");
// Jaw blocks either side of the tunnel.
assert(len([for (q = samples)
    if (abs(q[0][0]) - q[1] < tunnel_width / 2 + min_tunnel_wall
        && abs(q[0][1]) - q[1] < jaw_y
        && q[0][2] < deck_top + tunnel_wall_height) 1]) == 0,
    "FAIL: a tentacle runs into the jaws");
// Stalk (outer crest radius at that height); the top joins the bell, so
// stop below the stalk top.
assert(len([for (q = samples) if (q[0][2] < stalk_top
    && norm([q[0][0], q[0][1]]) - q[1]
        < (stalk_radius + arm_depth) * stalk_scale(q[0][2] - deck_top)) 1]) == 0,
    "FAIL: a tentacle runs into the stalk");
// Feet land on the base.
assert(max([for (tent = tentacles) norm([tentacle_point(tent, 0)[0],
    tentacle_point(tent, 0)[1]]) + tentacle_tip_radius]) < base_radius,
    "FAIL: a tentacle foot hangs off the base");
echo(str("PASS: ", len(tentacles), " trailing tentacles clear the lane, jaws and stalk"));

// ---- Bell overhangs stay printable -----------------------------------------
assert(bell_radius - bell_skirt_r1 <= bell_skirt_height + eps,
    "FAIL: bell skirt steeper than 45 degrees");
echo("PASS: bell skirt is a 45-degree cone");

echo("=== All Jellyfish Sting Tower Tests Passed ===");
