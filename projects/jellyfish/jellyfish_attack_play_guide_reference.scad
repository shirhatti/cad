// Jellyfish Attack — play guide scenes (not printed)
//
// The drawings in jellyfish_attack_play_guide.pdf, a wordless manual.
// make_play_guide.py renders each `scene` twice, once per `mode`: "id" gives
// each kind of part a pure hue, for outlines; "shade" is all white, for
// crease lines and tone.

include <jellyfish_attack_lib.scad>

scene = "layout";
mode = "id";
$fn = 48;

// Part classes -> hue (degrees). The line-art script maps hues back.
HUE = [["ink", 0], ["car", 30], ["track", 60], ["base", 90], ["arm", 120],
       ["coins", 150], ["ghost", 180], ["tower", 210], ["bell", 240],
       ["gate", 270], ["tent", 300], ["metal", 330]];
function hue_of(k) = [for (p = HUE) if (p[0] == k) p[1]][0];
function hsv(h) = let(c = 1, x = 1 - abs((h / 60) % 2 - 1))
    h < 60 ? [c, x, 0] : h < 120 ? [x, c, 0] : h < 180 ? [0, c, x] :
    h < 240 ? [0, x, c] : h < 300 ? [x, 0, c] : [c, 0, x];
module part(k) { color(mode == "id" ? hsv(hue_of(k)) : [1, 1, 1]) children(); }

D = 190;          // station centre to tower centre
lane_z = deck_top;

// ---------- props ----------
module car() {  // origin: centre of the car's footprint on the lane, facing +Y
    part("car") {
        hull() for (x = [-12, 12], y = [-28, 28]) translate([x, y, 7]) sphere(r = 3, $fn = 16);
        hull() for (x = [-12, 12], y = [-28, 28]) translate([x, y, 13]) sphere(r = 3, $fn = 16);
        hull() {
            for (x = [-9, 9], y = [-14, 8]) translate([x, y, 15]) sphere(r = 2, $fn = 12);
            for (x = [-8, 8], y = [-10, 2]) translate([x, y, 24]) sphere(r = 2, $fn = 12);
        }
    }
    part("metal") for (x = [-14, 14], y = [-19, 19])
        translate([x, y, 5.5]) rotate([0, 90, 0]) cylinder(r = 5.5, h = 5, center = true, $fn = 24);
}
module coin_stack(n = coins_per_stack) {
    part("coins") for (i = [0:n - 1])
        translate([0, 0, i * (coin_thickness + 0.15)]) cylinder(d = coin_diameter, h = coin_thickness, $fn = 48);
}
module straight_arrow(len, d = 3, head = 10) {  // along +Z from origin
    part("ink") { cylinder(d = d, h = len - head); translate([0, 0, len - head]) cylinder(d1 = 3 * d, d2 = 0, h = head); }
}
// Arc arrow round the X axis, radius r, from angle a0 to a1 (degrees, in the
// YZ plane measured like rotate([a,0,0]) applied to +Z).
module arc_arrow(r, a0, a1, d = 3.5, head = 12) {
    s = a1 > a0 ? 1 : -1;
    ah = head / (2 * PI * r) * 360;
    ae = a1 - s * ah;
    n = max(2, ceil(abs(ae - a0) / 4));
    function pt(a) = [0, -r * sin(a), r * cos(a)];
    part("ink") {
        for (i = [0:n - 1]) hull() {
            translate(pt(a0 + (ae - a0) * i / n)) sphere(d = d, $fn = 12);
            translate(pt(a0 + (ae - a0) * (i + 1) / n)) sphere(d = d, $fn = 12);
        }
        rotate([ae, 0, 0]) translate([0, 0, r]) rotate([s * 90, 0, 0]) cylinder(d1 = 3 * d, d2 = 0, h = head);
    }
}
module hex_key() {  // short leg along +Y out of the screw head, long leg up +Z
    part("metal") {
        translate([0, -1.5, 0]) rotate([-90, 0, 0]) cylinder(d = 2.3, h = 13.5, $fn = 6);
        translate([0, 12, 0]) cylinder(d = 2.3, h = 36, $fn = 6);
        translate([0, 12, 0]) sphere(d = 2.3, $fn = 12);
    }
}

// ---------- posable assemblies ----------
module arm_at(a, k = "arm") {  // a: 0 upright, -slam_tilt cocked, 180 hanging
    part(k) translate([0, 0, slam_pivot_z]) rotate([a, 0, 0])
        rotate([90, 0, 0]) translate([0, 0, -slam_hub / 2]) slam_arm();
}
module station(a = -slam_tilt, coins = true, screws = true) {
    part("base") slam_station_base();
    arm_at(a);
    if (screws) part("metal") slam_stop_screws();
    if (coins) for (c = well_centres()) translate([c[0], c[1], well_floor]) coin_stack();
}
module tower(g = 0) {
    part("tower") tower_body();
    part("bell") bell_installed();
    part("tent") for (a = cluster_angles) dangly_tentacle_installed(a);
    part("gate") gate_installed(g);
}
module tracks(d = D) {
    part("track") {
        track_piece(-d - slam_half_length - 90, -d - slam_half_length + pocket_length);
        track_piece(-d + slam_half_length - pocket_length, -deck_half_length + pocket_length);
        track_piece(deck_half_length - pocket_length, deck_half_length + 90);
    }
}

module station_tracks() part("track") {
    track_piece(-slam_half_length - 80, -slam_half_length + pocket_length);
    track_piece(slam_half_length - pocket_length, slam_half_length + 80);
}
module tower_tracks() part("track") {
    track_piece(-deck_half_length - 80, -deck_half_length + pocket_length);
    track_piece(deck_half_length - pocket_length, deck_half_length + 40);
}
// Ring arrow round the Y axis (for turning a screw), radius r, from a0 to a1.
module ring_arrow(r, a0, a1, d = 1.6, head = 5) {
    s = a1 > a0 ? 1 : -1;
    ah = head / (2 * PI * r) * 360;
    ae = a1 - s * ah;
    n = max(2, ceil(abs(ae - a0) / 6));
    function pt(a) = [r * cos(a), r * sin(a), 0];
    rotate([-90, 0, 0]) part("ink") {
        for (i = [0:n - 1]) hull() {
            translate(pt(a0 + (ae - a0) * i / n)) sphere(d = d, $fn = 10);
            translate(pt(a0 + (ae - a0) * (i + 1) / n)) sphere(d = d, $fn = 10);
        }
        translate(pt(ae)) rotate([0, 0, ae + s * 90]) rotate([0, 90, 0]) cylinder(d1 = 3 * d, d2 = 0, h = head);
    }
}

// ---------- scenes ----------
if (scene == "layout") {           // cover: the whole set on the track
    tower();
    translate([0, -D, 0]) station();
    tracks();
}
if (scene == "spacing_ok" || scene == "spacing_bad") {  // side views
    d = scene == "spacing_ok" ? D : deck_half_length + slam_half_length - 10;
    tower();
    translate([0, -d, 0]) { station(a = 180, coins = false); arm_at(-75, "ghost"); arm_at(75, "ghost"); }
    tracks(d);
}
if (scene == "coins") {            // coins in the wells
    station(a = 180, coins = false);
    for (c = well_centres()) translate([c[0], c[1], well_height + 22]) {
        coin_stack();
        translate([0, 0, -4]) rotate([180, 0, 0]) straight_arrow(14, 2.5, 8);
    }
}
if (scene == "cock") {             // lift the arm over the top onto the stops
    station();
    arm_at(180, "ghost");
    translate([pivot_x + 8, 0, slam_pivot_z]) arc_arrow(slam_reach + 14, 150, 8);
}
if (scene == "trigger") {          // car rolls in and hits the trigger
    station_tracks();
    station();
    translate([0, -62, lane_z]) car();
    translate([0, -150, lane_z + 14]) rotate([-90, 0, 0]) straight_arrow(42, 3.5, 12);
}
if (scene == "slam") {             // arm slams down behind the car
    station_tracks();
    station(a = 128); arm_at(-slam_tilt, "ghost");
    translate([pivot_x + 8, 0, slam_pivot_z]) arc_arrow(slam_reach + 14, 20, 118);
    translate([0, 72, lane_z]) car();
    translate([0, 112, lane_z + 14]) rotate([-90, 0, 0]) straight_arrow(36, 3.5, 12);
}
if (scene == "tunnel") {           // car runs into the tunnel, the gate swings up
    tower_tracks();
    tower(g = 62);
    translate([0, axle_y + 4, lane_z]) car();
    translate([0, -deck_half_length - 70, lane_z + 14]) rotate([-90, 0, 0]) straight_arrow(42, 3.5, 12);
}
if (scene == "tune_in" || scene == "tune_out") {
    part("base") slam_station_base();
    arm_at(-slam_tilt);
    part("metal") slam_stop_screws();
    sp = [slam_stop_x, slam_stop_back + slam_backout(slam_tilt) + 1.65, slam_pivot_z + slam_stop_z];
    translate(sp) { hex_key();
        translate([0, 5, 0]) if (scene == "tune_in") ring_arrow(10, 470, 200, 2, 6); else ring_arrow(10, 200, 470, 2, 6); }
}
if (scene == "car_icon") car();
if (scene == "lean_in" || scene == "lean_out") {   // side views of the lean
    t = scene == "lean_in" ? 3 : 14;
    part("base") slam_station_base();
    arm_at(-t);
    part("metal") slam_stop_screws(slam_backout(t));
}
