// Unit tests for the multi-part Jellyfish Attack set
//
// Checks the screws and inserts (every screw reaches its insert without
// bottoming out), the moving parts (the gate and the slam arm clear the
// car, the lane and the walls), and the free-hanging tentacles (clear of
// the track, the collar and the stalk).
//
// Run with: just test
// Or: openscad --hardwarnings -o /dev/null \
//        projects/jellyfish/jellyfish_attack_test.scad

/* [Hidden] */

include <jellyfish_attack_lib.scad>

// Generous envelope of a 1:64 die-cast car (most are ~30 wide, 25-35 tall).
car_width = 35;
car_height = 38;
car_bumper_low = 3;    // lowest point of a car's front, above the lane
car_bumper_high = 12;  // a low car's bonnet height

echo("=== Jellyfish Attack Tests ===");

// ---- Hardware ----------------------------------------------------------------
for (l = [pivot_screw_len, bell_screw_len, cluster_screw_len, slam_stop_screw_len])
    assert(len(search(l, screw_lengths)) > 0, str("FAIL: no M3x", l, " in the kit"));
assert(insert_hole_d < 5.0 && insert_hole_d > m3_clear_d, "FAIL: insert hole size");
// Pivots: the insert fits in the wall, and the screw tip is a pin in the
// moving part's hole (engaged at least 3 mm, past the side clearance).
assert(insert_depth < pivot_wall - 1, "FAIL: pivot insert longer than its wall");
assert(pivot_stub - part_side_clearance >= 3, "FAIL: pivot pin too short");
assert(pivot_stub - part_side_clearance < gate_width / 2 - 5,
    "FAIL: pivot pins would meet in the gate");
assert(pivot_hole_d > 3.0 + 0.5, "FAIL: moving parts would bind on the screw");
// Bell: the screw passes the stalk top and bites the whole insert, but
// stops short of the end of its hole.
bell_tip = bell_screw_seat_z + bell_screw_len;
assert(bell_tip - stalk_top >= insert_depth - 0.5, "FAIL: bell screw misses the insert");
assert(bell_tip - stalk_top <= insert_depth + insert_screw_room - 0.3,
    "FAIL: bell screw bottoms out in the bell");
assert(bell_screw_seat_z > deck_top + tunnel_apex, "FAIL: bell screw seat below the roof");
// Clusters: through the tab, into the insert, short of the hole's end.
assert(cluster_screw_len - cluster_tab_thickness >= 3, "FAIL: cluster screw too short");
assert(cluster_screw_len <= cluster_tab_thickness + insert_depth + insert_screw_room - 0.3,
    "FAIL: cluster screw bottoms out in the bell");
echo(str("PASS: screws M3x", pivot_screw_len, " (pivots, bell) and M3x",
    cluster_screw_len, " (tentacles) reach their inserts"));

// ---- Track ---------------------------------------------------------------------
assert(lane_width - track_width == 2 * track_clearance, "FAIL: lane clearance out of sync");
assert(track_thickness < deck_top - 1, "FAIL: pocket leaves under 1mm of base");
assert(pocket_start > collar_r(0), "FAIL: tower pocket runs under the collar");
assert(slam_half_length - pocket_length > slam_post_depth / 2,
    "FAIL: station pocket runs under the posts");
echo("PASS: track ends drop into flush pockets on both modules");

// ---- Tower: tunnel and gate ----------------------------------------------------------
assert(lane_width > car_width, "FAIL: lane narrower than a car");
assert(tunnel_wall_height > car_height, "FAIL: tunnel roof lower than a car");
assert(stalk_min_radius - tunnel_width / 2 >= min_tunnel_wall, "FAIL: tunnel walls too thin");
assert(axle_z - gate_bar / 2 - deck_top > car_height, "FAIL: car would jam on the gate bar");
assert(gate_floor_gap > rail_height && gate_floor_gap < car_bumper_high,
    "FAIL: gate tentacles miss low cars or snag the rails");
assert(axle_z + gate_bar / 2 < deck_top + tunnel_wall_height, "FAIL: gate bar up in the roof");
assert(axle_y + gate_reach < wall_front_y, "FAIL: gate hits the back of the tunnel");
assert(-axle_y + gate_bar / 2 < wall_front_y, "FAIL: gate bar sticks out of the mouth");
echo("PASS: car clears the tunnel; the gate catches it and swings free");

// ---- Bell ----------------------------------------------------------------------
assert(bell_radius > stalk_top_max_r + 5, "FAIL: bell does not cover the stalk top");
assert(bell_screw_y + m3_head_cb_d / 2 < stalk_min_radius, "FAIL: bell screws off the stalk");
assert(spot_face_r - insert_depth - insert_screw_room > stalk_top_max_r - 10,
    "FAIL: rim inserts reach too far in"); // they sit in solid bell anyway
assert(spot_face_r < bell_radius - bell_scallop_depth, "FAIL: seats not clear of the scallops");
echo("PASS: bell sits on the stalk; seats and inserts fit the rim");

// ---- Free-hanging tentacle clusters -------------------------------------------------
// Corners of each installed cluster's envelope: tangential half-width
// (the tentacles spread out to w + 6 wide plus their sway) and radial reach.
cluster_half_w = (cluster_tab_width + 6) / 2 + 3;
cluster_r_in = spot_face_r;
for (a = cluster_angles) {
    c = [cos(a), sin(a)];
    t = [-sin(a), cos(a)];
    corners = [for (sw = [-1, 1], r = [cluster_r_in, cluster_r_in + cluster_tab_thickness])
        r * c + sw * cluster_half_w * t];
    assert(min([for (p = corners) abs(p[0])]) > tunnel_width / 2 + 3,
        str("FAIL: cluster at ", a, " hangs over the lane"));
    assert(min([for (p = corners) abs(p[0]) > pivot_x ? 1 : norm(p) - collar_r(0)]) > 0,
        str("FAIL: cluster at ", a, " hits the mouth collar"));
    assert(min([for (p = corners) norm(p)]) > stalk_top_max_r + 2,
        str("FAIL: cluster at ", a, " hits the stalk"));
    assert(max([for (p = corners) norm(p)]) < base_radius + 4,
        str("FAIL: cluster at ", a, " hangs well past the base"));
}
assert(cluster_tip_gap > rail_height, "FAIL: tentacle tips touch the base");
echo(str("PASS: ", len(cluster_angles), " tentacle clusters hang clear of the track and stalk"));

// ---- Dangly tentacles -------------------------------------------------------------
// Joints: the pin can't pull out sideways through the slot (narrower than
// its waist, so the chain holds its own weight) or out of the ring's
// faces (its flanges overlap the lip), and still swings both ways.
slot_chord = 2 * (joint_waist_r + joint_clearance) * sin(joint_slot);
assert(slot_chord < 2 * joint_waist_r - 0.6,
    str("FAIL: slot ", slot_chord, "mm lets the pin's ", 2 * joint_waist_r, "mm waist out"));
assert(2 * (joint_flange_r + joint_clearance) * sin(joint_slot) < 2 * joint_flange_r - 0.6,
    "FAIL: slot lets the pin's flanges out");
assert(joint_lip - joint_clearance >= 0.6, "FAIL: pin flanges barely overlap the lip");
assert(joint_neck < 2 * joint_waist_r - 2, "FAIL: neck nearly as wide as the waist");
assert(joint_swing >= 15, str("FAIL: joints only swing ", joint_swing, " degrees"));
// Prints loose and without supports: gaps a layer-and-a-half wide across
// the cones, walls thick enough, and the waist taller than a layer.
assert(joint_clearance / sqrt(2) >= 0.3, "FAIL: joint gaps will fuse");
assert(joint_wall >= 1.2 && joint_flange_h >= 0.6, "FAIL: joint walls too thin");
assert(dangly_thickness - 2 * (joint_flange_h + joint_lip) >= 0.8, "FAIL: no waist left");
// Links: a ring clears the end of the link above at any angle, and a link
// is long enough to hold a ring, a gap and the next neck.
assert(joint_end_r - joint_ring_r >= 0.5, "FAIL: rings rub the link above");
assert(dangly_pitch > joint_ring_r + joint_end_r + 1, "FAIL: links too short");
assert(dangly_pitch - joint_end_r - dangly_bead_taper > 0, "FAIL: no link body");
// The tab's screw head sits on the thin part of the tab, above the strip.
assert(cluster_screw_len - cluster_tab_thickness >= 3, "FAIL: tab screw too short");
// Hanging: the tip stays above the base, and swung to the top joint's limit
// as one piece it stays clear of the lane and the collar.
assert(dangly_length <= cluster_length, str("FAIL: dangly tentacles ", dangly_length,
    "mm, longer than the ", cluster_length, "mm drop"));
dangly_side = (dangly_length - joint_end_r) * sin(joint_swing) + joint_ring_r;
for (a = cluster_angles) {
    c = [cos(a), sin(a)];
    t = [-sin(a), cos(a)];
    pts = [for (sw = [-1, 1], r = [spot_face_r, spot_face_r + dangly_thickness])
        r * c + sw * dangly_side * t];
    assert(min([for (p = pts) abs(p[0])]) > tunnel_width / 2 + 3,
        str("FAIL: dangly tentacle at ", a, " swings over the lane"));
    assert(min([for (p = pts) norm(p)]) > stalk_top_max_r + 2,
        str("FAIL: dangly tentacle at ", a, " swings into the stalk"));
}
echo(str("PASS: dangly tentacles: ", dangly_segments, " links, ", dangly_length,
    "mm long, joints swing +/-", joint_swing, " degrees and can't pull apart"));

// ---- Slam station ----------------------------------------------------------------
// The arm and flap fit between the posts.
assert(slam_hub_length < slam_gap, "FAIL: slam arm wider than the gap");
assert(max([for (c = slam_curl) abs(c[0]) + c[2]]) < slam_hub_length / 2,
    "FAIL: tentacle wider than the hub");
// Every point of the arm stays within slam_reach of the pivot, so it clears
// the lane when it hangs (and on every swing through the bottom).
arm_far = max(concat([for (c = slam_curl) norm([c[0], c[1]]) + c[2]],
    [norm([slam_hub_length / 2, slam_shoulder])]));
assert(arm_far <= slam_reach, str("FAIL: slam arm reaches ", arm_far, " > ", slam_reach));
assert(slam_pivot_z - arm_far - deck_top > rail_height, "FAIL: hanging arm hits the rails");
// The hub clears the car; the cocked flap hangs down into bumper height.
assert(slam_pivot_z - slam_hub / 2 - deck_top > car_height, "FAIL: car hits the slam hub");
flap_low = slam_pivot_z - (slam_reach - 4 + slam_flap_width / 2) * cos(slam_tilt) - deck_top;
assert(flap_low < car_bumper_high && flap_low > car_bumper_low - 3,
    str("FAIL: cocked flap bottom ", flap_low, "mm above the lane"));
// Cocked, the arm leans past vertical onto the stop screws' tips. Seated,
// they hold it just past upright; backed out, up to the steepest lean,
// with the nominal lean in between.
stop_backout = slam_backout(slam_tilt);
stop_backout_max = slam_backout(slam_stop_max_lean);
assert(slam_tilt > 3 && slam_tilt < slam_stop_max_lean, "FAIL: cocked lean out of range");
assert(slam_lean(0) > 0 && slam_lean(0) < slam_tilt,
    str("FAIL: seated stops give a lean of ", slam_lean(0)));
assert(abs(slam_lean(stop_backout) - slam_tilt) < 0.01, "FAIL: lean and back-out disagree");
// The screw bites the whole insert at every setting, and the tip still
// stands out of the boss at the steepest.
assert(slam_stop_tip(stop_backout_max) < slam_stop_back - insert_depth,
    "FAIL: stop screw backs out of its insert");
assert(slam_stop_tip(stop_backout_max) < slam_stop_face - 0.5,
    "FAIL: stop screw tip inside its boss at the steepest lean");
assert(slam_stop_boss_len > insert_depth + 2, "FAIL: stop boss too short for its insert");
// The tip lands on the shoulder's corner, not past its end or its side.
contact_along = slam_stop_z * cos(slam_stop_max_lean)
    + slam_stop_tip(stop_backout_max) * sin(slam_stop_max_lean) + 1.5;
assert(contact_along < slam_shoulder, "FAIL: stop tip runs off the end of the shoulder");
assert(slam_stop_x - 1.5 < slam_hub_length / 2 - 1.5, "FAIL: stop tip misses the shoulder");
// At the steepest lean the shoulder's corner is still in front of the boss.
corner_y = slam_arm_thickness / 2 * cos(slam_stop_max_lean)
    + slam_shoulder * sin(slam_stop_max_lean);
assert(corner_y < slam_stop_face - 0.5, "FAIL: arm hits the stop bosses before the screws");
// The bosses clear the turning hub, the flap and the tentacle's curl.
boss_low = slam_stop_z - slam_stop_half - (slam_gap / 2 - slam_stop_inner);
assert(norm([slam_stop_face, boss_low]) > slam_hub / 2 * sqrt(2) + 2,
    "FAIL: stop bosses rub the turning hub");
assert(slam_stop_inner > slam_flap_width / 2 + 2, "FAIL: stop bosses hit the flap");
boss_far = norm([slam_stop_back, slam_stop_z + slam_stop_half]);
for (c = slam_curl)
    if (abs(c[0]) + c[2] > slam_stop_inner)
        assert(norm([c[0], c[1]]) - c[2] > boss_far + 2,
            str("FAIL: tentacle curl ", c, " sweeps through the stop bosses"));
assert(slam_stop_inner > car_width / 2 + 1 || slam_pivot_z + boss_low > car_height,
    "FAIL: car hits the stop bosses");
// Coin wells: a whole stack fits, outboard of the posts, clear of the lane.
assert(well_height - well_floor >= coins_per_stack * coin_thickness, "FAIL: coin stack too tall");
for (c = well_centres())
    assert(abs(c[0]) - well_outer_r >= pivot_x - eps && abs(c[1]) - well_outer_r >= slam_stop_back - eps,
        "FAIL: coin well overlaps a post or gusset");
echo(str("PASS: stop screws set the lean from ", slam_lean(0), " to ", slam_stop_max_lean,
    " degrees; nominal ", slam_tilt, " = backed out ", stop_backout, "mm (",
    stop_backout / 0.5, " turns)"));
// Posts: pivot inserts sit above the gussets.
assert(deck_top + 2.5 * slam_gusset < slam_pivot_z - pivot_pocket_d, "FAIL: gusset over the pivot");
echo(str("PASS: slam arm (reach ", arm_far, "mm) clears the car and lane"));

echo("=== All Jellyfish Attack Tests Passed ===");
