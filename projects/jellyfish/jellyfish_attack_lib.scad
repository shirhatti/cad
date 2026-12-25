// Jellyfish Attack — part modules
//
// The geometry of every part of the multi-part Jellyfish Attack set. The
// printable files lay these out on plates; the assembly reference and the
// tests use them too. Dimensions live in jellyfish_attack_constants.scad.
//
// DATUM: bottom-centre of the tower base (or of the slam station base).
// Z up; the car travels along +Y. Parts made to print flat are modelled in
// their print pose and placed by the *_installed modules.

include <jellyfish_attack_constants.scad>

tentacle_fn = 24;   // spheres in hull chains

// ---- Helpers -----------------------------------------------------------------

// A circle with `n` rounded lobes of amplitude `d` around radius `r`.
module lobed_circle(r, d, n) {
    polygon([for (i = [0:359]) let(rr = r + d * cos(n * i))
        [rr * cos(i), rr * sin(i)]]);
}

// A tapering wavy strip from (x0, 0) down to (x1, -len), `w0` wide at the
// top and `w1` at the tip, waving `amp` either side over `waves` periods.
module wavy_strip_2d(x0, x1, len, w0, w1, amp, waves, phase = 0) {
    n = 24;
    pts = [for (i = [0:n]) let(t = i / n)
        [x0 + (x1 - x0) * t + amp * sin(360 * waves * t + phase),
         -len * t, w0 + (w1 - w0) * t]];
    polygon(concat(
        [for (p = pts) [p[0] - p[2] / 2, p[1]]],
        [for (i = [n:-1:0]) [pts[i][0] + pts[i][2] / 2, pts[i][1]]]));
}

// A horizontal hole along +X from x = 0 to `h`, teardrop-shaped with a
// 45-degree point on top so it prints without supports. Inserts and screws
// seat on the round part.
module hhole(d, h) {
    r = d / 2;
    rotate([90, 0, 90]) linear_extrude(height = h)
        hull() {
            circle(r = r, $fn = 32);
            polygon([[-r * sin(45), r * cos(45)], [0, r * sqrt(2)],
                [r * sin(45), r * cos(45)]]);
        }
}

// Point on the bell dome at elevation `el` (degrees above the band) and
// azimuth `az` measured from the front (-Y) toward +X, in bell coordinates
// (bell underside at z = 0).
function dome_point(el, az, inset = 0) =
    let(r = bell_radius - inset, h = bell_dome_height - inset)
    [r * cos(el) * sin(az), -r * cos(el) * cos(az), bell_band_height + h * sin(el)];

// Outward unit normal of the dome at elevation `el`, azimuth `az`.
function dome_normal(el, az) =
    let(p = dome_point(el, az) - [0, 0, bell_band_height],
        g = [p[0] / pow(bell_radius, 2), p[1] / pow(bell_radius, 2),
            p[2] / pow(bell_dome_height, 2)])
    g / norm(g);

// Footprint (children, deck_top thick) plus a railed lane with a track
// pocket at each end, `half_len` either side of the origin.
module deck_with_lane(half_len) {
    difference() {
        union() {
            children();
            translate([-tunnel_width / 2, -half_len, 0])
                cube([tunnel_width, 2 * half_len, deck_top]);
            for (s = [-1, 1])
                translate([s * (lane_width / 2 + rail_thickness / 2)
                        - rail_thickness / 2, -half_len, deck_top - eps])
                    cube([rail_thickness, 2 * half_len, rail_height + eps]);
        }
        for (s = [-1, 1])
            translate([-lane_width / 2,
                    s > 0 ? half_len - pocket_length : -half_len - eps,
                    deck_top - track_thickness])
                cube([lane_width, pocket_length + eps, track_thickness + eps]);
    }
}

// Pivot holes through both pivot walls (inner face at tunnel_width/2, outer
// face at pivot_x) at height z, position y: an insert pressed in from the
// outer face, screw clearance on to the inner face, and an access pocket
// outward to x_out for the screw head and the soldering iron.
module pivot_holes(y, z, x_out) {
    for (m = [0, 1]) mirror([m, 0, 0]) translate([0, y, z]) {
        translate([pivot_x - insert_depth, 0, 0]) hhole(insert_hole_d, insert_depth + eps);
        translate([tunnel_width / 2 - 1, 0, 0]) hhole(m3_clear_d, pivot_wall + 2);
        if (x_out > pivot_x)
            translate([pivot_x - eps, 0, 0]) hhole(pivot_pocket_d, x_out - pivot_x);
    }
}

// ---- Tower ------------------------------------------------------------------

module stalk() {
    translate([0, 0, deck_top - eps])
        linear_extrude(height = stalk_height + eps, twist = stalk_twist,
                scale = stalk_flare, slices = 40)
            lobed_circle(stalk_radius, arm_depth, arm_count);
}

// Mouth collar: a smooth cone round the arm crests, between the pivot walls'
// outer faces. Where the tunnel cuts the twisted arms it would leave feather
// edges; the collar gives the mouth clean, full-thickness edges instead, and
// the walls the gate's pivot inserts sit in.
module collar() {
    intersection() {
        translate([0, 0, deck_top - eps])
            cylinder(r1 = collar_r(0), r2 = collar_r(stalk_height), h = stalk_height + eps);
        translate([-pivot_x, -2 * stalk_top_max_r, 0])
            cube([2 * pivot_x, 4 * stalk_top_max_r, stalk_top + 1]);
    }
}

// The tunnel: straight walls, then a 45-degree gable roof.
module tunnel() {
    translate([0, deck_half_length + 1, deck_top - eps])
        rotate([90, 0, 0])
            linear_extrude(height = 2 * deck_half_length + 2)
                polygon([[-tunnel_width / 2, 0], [tunnel_width / 2, 0],
                    [tunnel_width / 2, tunnel_wall_height], [0, tunnel_apex],
                    [-tunnel_width / 2, tunnel_wall_height]]);
}

// Screws up from the tunnel roof into the bell: clearance hole, and a
// counterbore from inside the tunnel up to the head seat. The seat is a
// 45-degree cone from the head's diameter in to the clearance hole, so it
// prints without a flat ceiling; the head bears on its outer edge.
module bell_screw_holes() {
    cone_h = (m3_head_d - m3_clear_d) / 2;
    for (s = [-1, 1]) translate([0, s * bell_screw_y, 0]) {
        translate([0, 0, bell_screw_seat_z - eps])
            cylinder(d = m3_clear_d, h = stalk_top - bell_screw_seat_z + 1, $fn = 32);
        translate([0, 0, bell_screw_seat_z - eps])
            cylinder(d1 = m3_head_d, d2 = m3_clear_d, h = cone_h + eps, $fn = 32);
        translate([0, 0, deck_top + tunnel_wall_height])
            cylinder(d = m3_head_cb_d,
                h = bell_screw_seat_z - deck_top - tunnel_wall_height, $fn = 32);
    }
}

// Base, lane, twisted stalk and tunnel. Prints upright as modelled.
module tower_body() {
    difference() {
        union() {
            deck_with_lane(deck_half_length) cylinder(r = base_radius, h = deck_top);
            difference() {
                union() {
                    stalk();
                    collar();
                }
                tunnel();
            }
        }
        pivot_holes(axle_y, axle_z, stalk_top_max_r + 5);
        bell_screw_holes();
    }
}

// ---- Bell -----------------------------------------------------------------------

module eyes() {
    for (s = [-1, 1]) {
        c = dome_point(eye_elevation, s * eye_spread, eye_radius * 0.45);
        difference() {
            translate(c) sphere(r = eye_radius);
            // Pupil: a shallow recess where the eye faces straight out.
            translate(c + eye_radius * 1.1 * dome_normal(eye_elevation, s * eye_spread))
                sphere(r = eye_radius * 0.4);
        }
        // Angry brow, hulled with a copy sunk 45 degrees into the dome so
        // its underside is a printable slope.
        b = dome_point(eye_elevation + 15, s * eye_spread, 1.5);
        hull()
            for (t = [-1, 1], sink = [0, 1])
                translate(b + [t * eye_radius * 0.9 * cos(brow_tilt), 4 * sink,
                        t * s * eye_radius * 0.9 * sin(brow_tilt) - 4 * sink])
                    sphere(r = 2.5, $fn = tentacle_fn);
    }
}

// Flat underside with a cut at a tentacle cluster's azimuth (from +X): a flat
// seat for the cluster's tab, with a 45-degree roof so nothing above it
// overhangs.
module spot_face_cut(a) {
    w = cluster_tab_width + 2;
    rotate([0, 0, a]) translate([0, w / 2, 0]) rotate([90, 0, 0])
        linear_extrude(height = w)
            polygon([[spot_face_r, -1], [bell_radius + 5, -1],
                [bell_radius + 5, bell_band_height + bell_radius + 5 - spot_face_r],
                [spot_face_r, bell_band_height]]);
}

// The bell, in its print pose: flat underside on the bed at z = 0.
module bell() {
    difference() {
        union() {
            intersection() {
                rotate_extrude()
                    polygon(concat(
                        [[0, 0], [bell_radius, 0]],
                        [for (a = [0:3:90]) [bell_radius * cos(a),
                            bell_band_height + bell_dome_height * sin(a)]]));
                // Turned so no scallop vertex (every 1 degree) lands on a dome
                // facet seam (every 360/$fn): coincident vertices leave
                // zero-area slivers in the mesh.
                translate([0, 0, -1]) rotate([0, 0, 7.3])
                    linear_extrude(height = bell_band_height + bell_dome_height + 2)
                        lobed_circle(bell_radius - bell_scallop_depth / 2,
                            bell_scallop_depth / 2, bell_scallops);
            }
            // Radial canals round the back and sides, clear of the face.
            for (k = [0:canal_count - 1])
                let(az = 60 + 240 * (k + 0.5) / canal_count)
                    for (el = [canal_low_el:7:71])
                        hull() {
                            translate(dome_point(el, az, canal_radius * 0.4))
                                sphere(r = canal_radius, $fn = 12);
                            translate(dome_point(el + 7, az, canal_radius * 0.4))
                                sphere(r = canal_radius, $fn = 12);
                        }
            // Glowing spots: a ring high on the dome, skipping the face.
            for (az = [45:45:315])
                translate(dome_point(62, az, spot_radius * 0.4)) sphere(r = spot_radius);
            eyes();
        }
        // Seats and radial inserts for the tentacle clusters.
        for (a = cluster_angles) {
            spot_face_cut(a);
            rotate([0, 0, a])
                translate([spot_face_r - insert_depth - insert_screw_room, 0,
                        bell_band_height / 2])
                    hhole(insert_hole_d, insert_depth + insert_screw_room + eps);
        }
        // Inserts in the underside for the screws up from the tunnel roof,
        // each hole capped with a 45-degree cone instead of a flat ceiling.
        for (s = [-1, 1])
            translate([0, s * bell_screw_y, -eps]) {
                cylinder(d = insert_hole_d, h = insert_depth + insert_screw_room, $fn = 32);
                translate([0, 0, insert_depth + insert_screw_room - eps])
                    cylinder(d1 = insert_hole_d, d2 = 0, h = insert_hole_d / 2, $fn = 32);
            }
    }
}

module bell_installed() {
    translate([0, 0, stalk_top]) bell();
}

// ---- Free-hanging tentacle cluster ---------------------------------------------

// Print pose: flat, tab at the top (y from 0 to the band height), tentacles
// hanging toward -Y, inner face (against the bell) on the bed.
module tentacle_cluster(seed = 0) {
    w = cluster_tab_width;
    lengths = [0.86, 1, 0.93];
    difference() {
        union() {
            translate([-w / 2, 0, 0])
                cube([w, bell_band_height, cluster_tab_thickness]);
            linear_extrude(height = cluster_thickness)
                for (i = [0:cluster_tentacles - 1])
                    let(f = cluster_tentacles > 1 ? i / (cluster_tentacles - 1) - 0.5 : 0)
                        wavy_strip_2d(f * (w - 4) * 0.8, f * (w + 6),
                            cluster_length * lengths[i % 3] + 1, 4, 2, 1.6,
                            2.5, seed * 70 + i * 120);
        }
        translate([0, bell_band_height / 2, -1])
            cylinder(d = m3_clear_d, h = cluster_tab_thickness + 2, $fn = 32);
    }
}

// A cluster screwed to its seat on the bell band at azimuth `a` (from +X).
module tentacle_cluster_installed(a, seed = 0) {
    rotate([0, 0, a]) translate([spot_face_r, 0, stalk_top])
        rotate([90, 0, 90]) tentacle_cluster(seed);
}

// ---- Dangly tentacle --------------------------------------------------------------

// Pin profile (r, z) for rotate_extrude, grown outward by c: flanges at
// the top and bottom, a waist between, joined by 45-degree cones. Grown
// outward, the cones leave a gap of c / sqrt(2) across them.
function joint_profile(c = 0) =
    let(h = dangly_thickness, f = joint_flange_h, l = joint_lip,
        rw = joint_waist_r + c, rf = joint_flange_r + c)
    [[0, -1], [rf, -1], [rf, f], [rw, f + l],
        [rw, h - f - l], [rf, h - f], [rf, h + 1], [0, h + 1]];

module joint_pin() {
    intersection() {
        rotate_extrude($fn = 48) polygon(joint_profile(0));
        translate([-10, -10, 0]) cube([20, 20, dangly_thickness]);
    }
    // Neck up to the segment above.
    translate([-joint_neck / 2, 0, 0])
        cube([joint_neck, joint_end_r + 1, dangly_thickness]);
}

// Socket cut for a ring at the origin: the pin's shape grown by the
// clearance, and the slot (up, toward +Y) the neck swings in.
module joint_socket() {
    rotate_extrude($fn = 48) polygon(joint_profile(joint_clearance));
    translate([0, 0, -1]) linear_extrude(height = dangly_thickness + 2)
        polygon([[0, 0], for (a = [-joint_slot:5:joint_slot])
            (joint_ring_r + 1) / cos(5) * [sin(a), cos(a)]]);
}

// One link: a ring at the origin (its socket takes the pin of the link
// above) tapering down to the neck and pin of the next joint, or to a tip.
module dangly_link(last = false) {
    h = dangly_thickness;
    nxt = [0, -dangly_pitch, 0];
    difference() {
        union() {
            linear_extrude(height = h)
                if (last)
                    hull() {
                        circle(r = joint_ring_r);
                        translate([0, -dangly_tip]) circle(r = 1);
                    }
                else
                    difference() {
                        hull() {
                            circle(r = joint_ring_r);
                            translate([0, -(dangly_pitch - joint_end_r - dangly_bead_taper)])
                                circle(r = dangly_bead_taper);
                        }
                        translate(nxt) circle(r = joint_end_r);
                    }
            if (!last) translate(nxt) joint_pin();
        }
        joint_socket();
    }
}

// Print pose: like a cluster: tab at the top (y from 0 to the band height),
// the chain hanging toward -Y, the tab's inner face on the bed.
module dangly_tentacle() {
    w = cluster_tab_width;
    j0 = [0, -joint_end_r, 0];
    difference() {
        union() {
            translate([-w / 2, 0, 0])
                cube([w, bell_band_height, cluster_tab_thickness]);
            // A thicker strip along the bottom of the tab, under the screw head.
            translate([-w / 2, 0, 0])
                cube([w, bell_band_height / 2 - m3_head_d / 2 - 0.3, dangly_thickness]);
            translate(j0) joint_pin();
        }
        translate([0, bell_band_height / 2, -1])
            cylinder(d = m3_clear_d, h = cluster_tab_thickness + 2, $fn = 32);
    }
    for (k = [0:dangly_segments - 1])
        translate(j0 + [0, -k * dangly_pitch, 0]) dangly_link(k == dangly_segments - 1);
}

module dangly_tentacle_installed(a) {
    rotate([0, 0, a]) translate([spot_face_r, 0, stalk_top])
        rotate([90, 0, 90]) dangly_tentacle();
}

// ---- Stinging gate ----------------------------------------------------------------

// Print pose: flat, pivot axis along X at the origin, tentacles toward -Y.
module gate() {
    difference() {
        union() {
            translate([-gate_width / 2, -gate_bar / 2, 0])
                cube([gate_width, gate_bar, gate_bar]);
            linear_extrude(height = gate_thickness)
                for (i = [0:gate_tentacles - 1])
                    let(x0 = -gate_width / 2 + gate_width * (i + 0.5) / gate_tentacles)
                        wavy_strip_2d(x0, x0, gate_reach,
                            gate_width / gate_tentacles * 0.7,
                            gate_width / gate_tentacles * 0.28, 2, 1.25);
        }
        translate([-gate_width / 2 - 1, 0, gate_bar / 2]) hhole(pivot_hole_d, gate_width + 2);
    }
}

// The gate hung on its pivot screws in the tunnel mouth, its flat face (the
// one on the bed) toward the oncoming car and the bar's step inside the tunnel.
// `swing` is how many degrees a passing car has pushed it into the tunnel.
module gate_installed(swing = 0) {
    translate([0, axle_y, axle_z])
        rotate([swing, 0, 0]) rotate([0, 0, 180]) rotate([90, 0, 0]) translate([0, 0, -gate_bar / 2]) gate();
}

// ---- Slam station ------------------------------------------------------------------

// Bosses on the posts that hold the stop screws behind the cocked arm.
// Each overhangs the gap with a 45-degree underside; a column up the back
// of the post carries it.
module slam_stop_bosses() {
    for (m = [0, 1]) mirror([m, 0, 0]) translate([0, 0, slam_pivot_z]) {
        hull() {
            translate([slam_stop_inner, slam_stop_face, slam_stop_z - slam_stop_half])
                cube([slam_gap / 2 - slam_stop_inner + eps, slam_stop_boss_len,
                    2 * slam_stop_half]);
            translate([slam_gap / 2 - eps, slam_stop_face,
                    slam_stop_z - slam_stop_half - (slam_gap / 2 - slam_stop_inner)])
                cube([eps, slam_stop_boss_len, eps]);
        }
        translate([slam_gap / 2, slam_post_depth / 2 - eps, deck_top - slam_pivot_z - eps])
            cube([pivot_wall, slam_stop_back - slam_post_depth / 2 + eps,
                slam_stop_z + slam_stop_half - deck_top + slam_pivot_z + eps]);
    }
}

// Insert (pressed in from the back) and screw clearance through each boss.
module slam_stop_holes() {
    for (m = [0, 1]) mirror([m, 0, 0])
        translate([slam_stop_x, 0, slam_pivot_z + slam_stop_z]) rotate([0, 0, 90]) {
            translate([slam_stop_back - insert_depth, 0, 0])
                hhole(insert_hole_d, insert_depth + eps);
            translate([slam_stop_face - 1, 0, 0])
                hhole(m3_clear_d, slam_stop_boss_len + 2);
        }
}

// The stop screws, backed out b mm from seated (for reference renders).
module slam_stop_screws(b = slam_backout(slam_tilt)) {
    for (m = [0, 1]) mirror([m, 0, 0])
        translate([slam_stop_x, slam_stop_back + b, slam_pivot_z + slam_stop_z])
            rotate([90, 0, 0]) {
                cylinder(d = 3, h = slam_stop_screw_len);
                translate([0, 0, -m3_head_h]) cylinder(d = m3_head_d, h = m3_head_h);
            }
}

// Coin wells at the four corners, outboard of the posts and gussets.
function well_centres() = [for (sx = [-1, 1], sy = [-1, 1])
    [sx * (pivot_x + well_outer_r), sy * (slam_stop_back + well_outer_r)]];

module slam_station_base() {
    difference() {
        union() {
            deck_with_lane(slam_half_length)
                union() {
                translate([-slam_half_width, -slam_half_length, 0])
                    cube([2 * slam_half_width, 2 * slam_half_length, deck_top]);
                for (c = well_centres())
                    translate(c) cylinder(r = well_outer_r, h = well_height);
            }
            for (m = [0, 1]) mirror([m, 0, 0]) {
                translate([slam_gap / 2, -slam_post_depth / 2, deck_top - eps])
                    cube([pivot_wall, slam_post_depth, slam_post_top - deck_top + eps]);
                // Gussets on the outer face, below the pivot.
                for (y = [-slam_post_depth / 2 + 3, slam_post_depth / 2, slam_stop_back])
                    translate([0, y, 0])
                        rotate([90, 0, 0]) linear_extrude(height = 3)
                            polygon([[pivot_x - eps, deck_top - eps],
                                [pivot_x + slam_gusset, deck_top - eps],
                                [pivot_x - eps, deck_top + 2.5 * slam_gusset]]);
            }
            slam_stop_bosses();
        }
        pivot_holes(0, slam_pivot_z, 0);
        slam_stop_holes();
        for (c = well_centres())
            translate([c[0], c[1], well_floor]) cylinder(r = well_r, h = well_height);
    }
}

// The slam arm, print pose: flat, pivot axis along X at the origin, the
// heavy arm toward +Y and the light trigger flap toward -Y.
module slam_arm() {
    difference() {
        union() {
            // Hub bar and full-width shoulder.
            translate([-slam_hub_length / 2, -slam_hub / 2, 0])
                cube([slam_hub_length, slam_hub / 2 + slam_shoulder, slam_arm_thickness]);
            // The tentacle, curling at the tip.
            for (i = [0:len(slam_curl) - 2])
                hull()
                    for (c = [slam_curl[i], slam_curl[i + 1]])
                        translate([c[0], c[1], 0])
                            cylinder(r = c[2], h = slam_arm_thickness);
            // Trigger flap: a thin stinging tentacle hanging into the lane.
            linear_extrude(height = slam_flap_thickness)
                wavy_strip_2d(0, 0, slam_reach - 4, 10, slam_flap_width, 2, 1);
            translate([0, -(slam_reach - 4), 0])
                cylinder(r = slam_flap_width / 2, h = slam_flap_thickness);
        }
        translate([-slam_hub_length / 2 - 1, 0, slam_hub / 2])
            hhole(pivot_hole_d, slam_hub_length + 2);
        // Suckers: dimples down the tentacle.
        for (i = [1:len(slam_curl) - 1])
            let(c = slam_curl[i])
                translate([c[0], c[1], slam_arm_thickness + 0.6])
                    sphere(r = min(2.2, c[2] * 0.35), $fn = 16);
    }
}

// The arm on its pivot screws: "cocked" (upright, leaning past vertical
// onto the stops) or "hanging" (after the slam).
module slam_arm_installed(pose = "cocked") {
    translate([0, 0, slam_pivot_z])
        rotate([pose == "cocked" ? -slam_tilt : 180, 0, 0])
            rotate([90, 0, 0]) translate([0, 0, -slam_hub / 2]) slam_arm();
}

// ---- Reference only ------------------------------------------------------------------

// Orange track lying in a lane's pockets: `from_y` to `to_y`.
module track_piece(from_y, to_y) {
    translate([-track_width / 2, from_y, deck_top - track_thickness])
        difference() {
            cube([track_width, to_y - from_y, track_thickness + 4]);
            translate([2, -1, track_thickness]) cube([track_width - 4, to_y - from_y + 2, 5]);
        }
}
