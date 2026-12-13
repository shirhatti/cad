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
for (l = [pivot_screw_len, bell_screw_len, cluster_screw_len])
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
// Cocked, the arm leans past vertical onto the stops, which overlap its
// shoulders but stay clear of the hub and the flap.
assert(slam_tilt > 3 && slam_tilt < 20, "FAIL: cocked lean out of range");
assert(slam_gap / 2 - slam_stop_reach < slam_hub_length / 2 - 1,
    "FAIL: stops miss the shoulders");
assert(slam_gap / 2 - slam_stop_reach > slam_flap_width / 2 + 2, "FAIL: stops hit the flap");
assert(slam_stop_from > slam_hub * 0.75 && slam_stop_to <= slam_shoulder,
    "FAIL: stops off the shoulders");
// Where the stops taper down past the hub's corners, they must stay within
// the hub's side clearance, or the turning hub would rub them.
hub_corner_r = slam_hub / 2 * sqrt(2);
stop_at_hub = slam_stop_reach * (hub_corner_r - slam_stop_base)
    / (slam_stop_from - slam_stop_base);
assert(stop_at_hub < part_side_clearance, "FAIL: stops rub the turning hub");
assert(atan((slam_stop_from - slam_stop_base) / slam_stop_reach) > 75,
    "FAIL: stop undersides shallow enough to need supports");
// Posts: pivot inserts sit above the gussets.
assert(deck_top + 2.5 * slam_gusset < slam_pivot_z - pivot_pocket_d, "FAIL: gusset over the pivot");
echo(str("PASS: slam arm (reach ", arm_far, "mm) clears the car and lane; stops hold it cocked"));

echo("=== All Jellyfish Attack Tests Passed ===");
