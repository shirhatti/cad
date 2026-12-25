// Jellyfish Sting Tower — a 1:64 die-cast car track playset module
//
// A giant jellyfish rears over the track. Its twisted stalk of oral arms
// forms a tunnel the car drives through, and a curtain of stinging
// tentacles hangs on an axle across the tunnel mouth: the car shoves the
// tentacles aside as it enters and they swing back and slap it on the way
// through. Two curtains of long tentacles trail from the bell rim down to
// the sea floor either side of the track, and radial canals line the bell.
//
// TRACK COMPATIBILITY: each end of the lane has a recessed pocket that
// takes the end of a standard orange 1:64 track (the common ~41mm-wide
// flexible track). Lay a track end in the pocket so its floor sits flush
// with the lane; the rails on either side keep it centred. Put a launcher
// on the track feeding the tunnel mouth (the -Y end, where the eyes face)
// and run more track out of the far end into any other set.
// MEASURE YOUR TRACK before printing: set `track_width` (outside width,
// across the side walls) and `track_thickness` (floor thickness). If the
// car bumps at the joint, deepen the pocket a little.
//
// TENTACLE AXLE: after printing, hang the gate inside the tunnel mouth and
// thread a ~100mm offcut of 1.75mm filament through the stalk and the
// gate's bar. The stalk holes are a snug fit; the gate's hole is loose so
// it swings freely. Trim flush (or mushroom the ends with a soldering iron).
//
// DATUM: bottom-centre of the base. Z up; the car travels along +Y, so it
//   enters the tunnel at the -Y end, under the jellyfish's eyes.
//
// PRINT ORIENTATION: as modelled. The tower prints upright: the tunnel
// roof is a 45-degree gable and the bell's underside a 45-degree cone, so
// neither needs a bridge. The gate prints flat beside it.

/* [Track Interface] */
// Outside width of your orange track, across its side walls (measure it)
track_width = 41; // [30:0.1:60]
// Floor thickness of the track (pocket depth; err on the deep side)
track_thickness = 2.0; // [0.8:0.1:4]
// Length of track end each pocket accepts
pocket_length = 25; // [12:1:40]
// Side clearance between the track and the lane rails, per side
track_clearance = 0.5; // [0:0.1:2]

/* [Base] */
// Thickness of the base under the lane
base_thickness = 4; // [3:0.5:8]
// Height of the lane rails above the lane floor
rail_height = 5; // [2:0.5:10]
// Thickness of each lane rail
rail_thickness = 4; // [2:0.5:8]

/* [Tunnel] */
// Clear height of the tunnel walls before the roof starts
tunnel_wall_height = 50; // [35:1:70]
// Wall thickness kept around the tunnel at the stalk's base
min_tunnel_wall = 8; // [4:0.5:15]

/* [Stalk] */
// Height of the twisted stalk of oral arms
stalk_height = 90; // [70:1:130]
// Mean radius of the stalk at its base
stalk_radius = 40; // [30:0.5:60]
// Depth of the twisted grooves between the oral arms
arm_depth = 3; // [0:0.5:6]
// Number of oral arms twisted into the stalk
arm_count = 8; // [4:1:12]
// Twist of the arms over the stalk height, in degrees
stalk_twist = 60; // [0:5:180]
// How much the stalk flares toward the bell (1 = straight)
stalk_flare = 1.15; // [1:0.01:1.4]

/* [Bell] */
// Height of the 45-degree cone under the bell rim
bell_skirt_height = 20; // [10:1:30]
// Height of the bell dome above its rim
bell_dome_height = 42; // [20:1:70]
// Number of scallops around the bell rim
bell_scallops = 12; // [6:1:20]
// Depth of the scallops at the rim
bell_scallop_depth = 3; // [0:0.5:6]
// Radius of the glowing spots on the bell
spot_radius = 4; // [0:0.5:8]
// Number of radial canal ridges on the bell (around the back and sides)
canal_count = 8; // [0:1:12]
// Radius of a canal ridge
canal_radius = 1.4; // [0.8:0.1:3]

/* [Face] */
// Radius of each eye
eye_radius = 11; // [4:0.5:14]
// Height of the eyes up the dome, in degrees above the rim
eye_elevation = 20; // [10:1:60]
// Angle of each eye either side of the front, in degrees
eye_spread = 22; // [10:1:45]
// How far the brows tilt down toward the middle, in degrees (angry)
brow_tilt = 25; // [0:1:45]

/* [Trailing Tentacles] */
// Tentacles in each curtain (one curtain either side of the track)
tentacles_per_side = 7; // [2:1:9]
// Half-angle each curtain spreads around the bell, in degrees
tentacle_spread = 38; // [10:1:42]
// Radius of a trailing tentacle where it leaves the bell
tentacle_top_radius = 3; // [2:0.25:6]
// Radius of a trailing tentacle where it meets the sea floor
tentacle_tip_radius = 1.8; // [1.2:0.1:4]
// Sideways sway of each tentacle, in degrees around the bell
tentacle_sway = 3; // [0:1:10]

/* [Stinging Gate] */
// Thickness of the gate's tentacles (print height)
gate_thickness = 2.4; // [1.6:0.2:4]
// Size of the gate's axle bar (square)
gate_bar = 6; // [5:0.5:10]
// Number of stinging tentacles on the gate
gate_tentacles = 7; // [3:1:9]
// Gap between the gate's tentacle tips and the lane floor
gate_floor_gap = 10; // [4:1:20]
// Side clearance between the gate and the tunnel walls, per side
gate_side_clearance = 1; // [0.5:0.25:3]
// Diameter of the axle (1.75mm filament)
axle_diameter = 1.75; // [1.5:0.05:3.2]
// Axle hole in the stalk (snug: printed holes shrink a little)
axle_hole_snug = 2.0; // [1.5:0.05:3.5]
// Axle hole in the gate (loose, so it swings)
axle_hole_free = 2.6; // [1.8:0.05:4]

/* [Render] */
// What to render: the print plate, the assembled tower, or a scene with track
part = "plate"; // [plate, assembly, scene]
// Curve resolution
$fn = 64; // [24:8:128]

/* [Hidden] */
eps = 0.01;
tentacle_fn = 24;      // spheres in the tentacle chains (many of them)
tentacle_steps = 16;   // hull segments per trailing tentacle
canal_low_el = 25;     // canals end here: dome radius inside the scallop valleys
// Trailing tentacles as [azimuth, sway phase, row]. Row 0 hangs straight
// near the rim; row 1 sweeps in toward the stalk. They alternate, with the
// outermost of each curtain in row 0 so it clears the jaws.
tentacles = [for (side = [0, 1], i = [0:tentacles_per_side - 1])
    [side * 180 - tentacle_spread
        + 2 * tentacle_spread * i / max(1, tentacles_per_side - 1),
     i * 97 + side * 45, i % 2]];

// ---- Derived dimensions ----
deck_top = base_thickness;                      // lane floor height
lane_width = track_width + 2 * track_clearance; // between the rails
tunnel_width = lane_width + 2 * rail_thickness; // rails run flush to the walls
tunnel_apex = tunnel_wall_height + tunnel_width / 2; // 45-degree gable
stalk_top = deck_top + stalk_height;
stalk_min_radius = stalk_radius - arm_depth;    // groove bottoms at the base
// Stalk radius scale at height z above the lane floor.
function stalk_scale(z) = 1 + (stalk_flare - 1) * z / stalk_height;

bell_rim_z = stalk_top - eps + bell_skirt_height;
// The cone starts at the groove bottoms of the stalk top, so no part of its
// first layer hangs over a groove.
bell_skirt_r1 = stalk_min_radius * stalk_flare;
bell_radius = bell_skirt_r1 + bell_skirt_height; // 45 degrees out to the rim

base_radius = bell_radius + 4;                  // sea-floor disc
deck_half_length = bell_radius + 8;             // lane runs past the disc
pocket_start = deck_half_length - pocket_length; // inner end of each pocket

// Axle: a little below where the roof starts, a few mm inside the mouth.
axle_z = deck_top + tunnel_wall_height - gate_bar / 2 - 1;
wall_front_y = sqrt(pow(stalk_min_radius * stalk_scale(axle_z - deck_top), 2)
    - pow(tunnel_width / 2, 2));                 // groove bottom at the wall face
axle_y = -(wall_front_y - gate_bar);
gate_width = tunnel_width - 2 * gate_side_clearance;
gate_reach = axle_z - deck_top - gate_floor_gap; // axle centre to tentacle tips
tunnel_back_y = wall_front_y;                    // tunnel exit at the wall face
// The jaws reach the arm crests at the top of the tunnel walls, so no crest
// is sliced into a sliver by the tunnel cut.
jaw_y = sqrt(pow((stalk_radius + arm_depth) * stalk_scale(tunnel_wall_height), 2)
    - pow(tunnel_width / 2, 2));

echo(str("Tower: ", 2 * base_radius, "mm across, ", 2 * deck_half_length,
    "mm long, ", bell_rim_z + bell_dome_height, "mm tall"));
echo(str("Tunnel ", tunnel_width, "mm wide, ", tunnel_wall_height,
    "mm to the roof, ", tunnel_apex, "mm at the peak"));
echo(str("Axle ", axle_z - deck_top, "mm above the lane; gate reaches ",
    gate_reach, "mm, tips ", gate_floor_gap, "mm off the lane"));
assert(stalk_min_radius - tunnel_width / 2 >= min_tunnel_wall,
    "stalk too thin around the tunnel: raise stalk_radius");
assert(stalk_top - (deck_top + tunnel_apex) >= 8,
    "tunnel roof too close to the stalk top: raise stalk_height");
assert(pocket_start > stalk_radius + arm_depth,   // stalk base, at deck level
    "track pockets run into the stalk");
assert(axle_hole_snug > axle_diameter && axle_hole_free > axle_hole_snug,
    "axle holes must be snug in the stalk and free in the gate");

// ---- Shapes ----

// A circle with `n` rounded lobes of amplitude `d` around radius `r`.
module lobed_circle(r, d, n) {
    polygon([for (i = [0:359]) let(rr = r + d * cos(n * i))
        [rr * cos(i), rr * sin(i)]]);
}

// Point on the bell dome (ellipsoid) at elevation `el` and azimuth `az`,
// measured from the front (-Y).
function dome_point(el, az, inset = 0) =
    let(r = bell_radius - inset, h = bell_dome_height - inset)
    [r * cos(el) * sin(az), -r * cos(el) * cos(az), bell_rim_z + h * sin(el)];

// Outward unit normal of the bell dome at elevation `el`, azimuth `az`.
function dome_normal(el, az) =
    let(p = dome_point(el, az) - [0, 0, bell_rim_z],
        g = [p[0] / pow(bell_radius, 2), p[1] / pow(bell_radius, 2),
            p[2] / pow(bell_dome_height, 2)])
    g / norm(g);

// ---- Parts ----

module base() {
    difference() {
        union() {
            cylinder(r = base_radius, h = deck_top);
            translate([-tunnel_width / 2, -deck_half_length, 0])
                cube([tunnel_width, 2 * deck_half_length, deck_top]);
            // Lane rails.
            for (s = [-1, 1])
                translate([s * (lane_width / 2 + rail_thickness / 2)
                        - rail_thickness / 2, -deck_half_length, deck_top - eps])
                    cube([rail_thickness, 2 * deck_half_length, rail_height + eps]);
        }
        // Track pockets at both ends.
        for (s = [-1, 1])
            translate([-lane_width / 2, s > 0 ? pocket_start : -deck_half_length - eps,
                    deck_top - track_thickness])
                cube([lane_width, pocket_length + eps, track_thickness + eps]);
    }
}

module stalk() {
    translate([0, 0, deck_top - eps])
        linear_extrude(height = stalk_height + eps, twist = stalk_twist,
                scale = stalk_flare, slices = 40)
            lobed_circle(stalk_radius, arm_depth, arm_count);
}

module bell() {
    intersection() {
        // One profile: the 45-degree skirt, then a quarter-ellipse dome.
        rotate_extrude()
            polygon(concat(
                [[0, stalk_top - eps], [bell_skirt_r1, stalk_top - eps]],
                [for (a = [0:3:90])
                    [bell_radius * cos(a), bell_rim_z + bell_dome_height * sin(a)]]));
        // Scalloped rim.
        translate([0, 0, stalk_top - 1])
            linear_extrude(height = bell_skirt_height + bell_dome_height + 2)
                lobed_circle(bell_radius - bell_scallop_depth / 2,
                    bell_scallop_depth / 2, bell_scallops);
    }
    // Radial canals: ridges down the dome round the back and sides, clear of
    // the face. They stop where the dome is still inside the deepest
    // scallop, so no ridge end hangs out past a scallop's cut face.
    if (canal_count > 0)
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
    if (spot_radius > 0)
        for (az = [45:45:315])
            translate(dome_point(62, az, spot_radius * 0.4)) sphere(r = spot_radius);
}

module eyes() {
    for (s = [-1, 1]) {
        c = dome_point(eye_elevation, s * eye_spread, eye_radius * 0.45);
        difference() {
            translate(c) sphere(r = eye_radius);
            // Pupil: a shallow recess where the eye faces straight out of
            // the dome, kept well inside the eye's silhouette.
            translate(c + eye_radius * 1.1 * dome_normal(eye_elevation, s * eye_spread))
                sphere(r = eye_radius * 0.4);
        }
        // Angry brow: a ridge above the eye, sloping down toward the middle.
        b = dome_point(eye_elevation + 15, s * eye_spread, 1.5);
        // Hulled with a copy sunk 45 degrees back into the dome, so its
        // underside is a printable slope rather than an overhang.
        hull()
            for (t = [-1, 1], sink = [0, 1])
                translate(b + [t * eye_radius * 0.9 * cos(brow_tilt), 4 * sink,
                        t * s * eye_radius * 0.9 * sin(brow_tilt) - 4 * sink])
                    sphere(r = 2.5, $fn = tentacle_fn);
    }
}

// One trailing tentacle: a hull chain from the sea floor up under the rim.
// `tent` is [azimuth, sway phase, row]; the sway grows toward the tip.
function tentacle_foot_r(row) = bell_radius - (row == 0 ? 8 : 16);
function tentacle_point(tent, t) =
    let(r0 = tentacle_foot_r(tent[2]),
        r = r0 + (bell_radius - 5 - r0) * t,
        a = tent[0] + tentacle_sway * (1 - 0.5 * t) * sin(540 * t + tent[1]),
        z = deck_top + tentacle_tip_radius * 0.5 + t * (bell_rim_z - 4 - deck_top))
    [r * cos(a), r * sin(a), z];

module trailing_tentacle(tent) {
    for (i = [0:tentacle_steps - 1]) {
        t0 = i / tentacle_steps;
        t1 = (i + 1) / tentacle_steps;
        hull() {
            translate(tentacle_point(tent, t0)) sphere(
                r = tentacle_tip_radius + (tentacle_top_radius - tentacle_tip_radius) * t0,
                $fn = tentacle_fn);
            translate(tentacle_point(tent, t1)) sphere(
                r = tentacle_tip_radius + (tentacle_top_radius - tentacle_tip_radius) * t1,
                $fn = tentacle_fn);
        }
    }
}

// Solid jaws lining the tunnel walls. Where the twisted stalk meets the
// tunnel cut at a glancing angle it would leave feather edges; these give
// the mouth square, full-thickness ends instead.
module jaws() {
    for (s = [-1, 1])
        translate([s > 0 ? tunnel_width / 2 - eps : -tunnel_width / 2 - min_tunnel_wall + eps,
                -jaw_y, deck_top - eps])
            cube([min_tunnel_wall, 2 * jaw_y, tunnel_wall_height + eps]);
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

module tower() {
    difference() {
        union() {
            base();
            difference() {
                union() {
                    stalk();
                    jaws();
                }
                tunnel();
            }
            bell();
            eyes();
            for (tent = tentacles) trailing_tentacle(tent);
        }
        // Axle hole straight across the tunnel mouth.
        translate([0, axle_y, axle_z])
            rotate([0, 90, 0])
                cylinder(d = axle_hole_snug, h = 2 * base_radius, center = true, $fn = 24);
    }
}

// The stinging gate, as printed: flat, axle along X at the origin,
// tentacles hanging toward -Y.
module gate_tentacle_2d(x0) {
    w0 = gate_width / gate_tentacles * 0.7;  // width at the bar
    n = 12;
    pts = [for (i = [0:n]) let(t = i / n,
            w = w0 * (1 - 0.6 * t),
            x = x0 + 2 * sin(360 * t * 1.25))
        [x, -t * gate_reach, w]];
    polygon(concat(
        [for (p = pts) [p[0] - p[2] / 2, p[1]]],
        [for (i = [n:-1:0]) [pts[i][0] + pts[i][2] / 2, pts[i][1]]]));
}

module gate() {
    difference() {
        union() {
            translate([-gate_width / 2, -gate_bar / 2, 0])
                cube([gate_width, gate_bar, gate_bar]);
            linear_extrude(height = gate_thickness)
                for (i = [0:gate_tentacles - 1])
                    gate_tentacle_2d(-gate_width / 2
                        + gate_width * (i + 0.5) / gate_tentacles);
        }
        translate([0, 0, gate_bar / 2])
            rotate([0, 90, 0])
                cylinder(d = axle_hole_free, h = gate_width + 2, center = true, $fn = 24);
    }
}

// The gate hung in place: bar on the axle, tentacles down, flat face
// toward the oncoming car.
module gate_installed() {
    translate([0, axle_y, axle_z])
        rotate([90, 0, 0])
            translate([0, 0, -gate_bar / 2]) gate();
}

// Reference only: orange track ends lying in the pockets.
module track_stubs(len = 120) {
    for (s = [-1, 1])
        translate([-track_width / 2,
                s > 0 ? pocket_start : -deck_half_length - len + pocket_length,
                deck_top - track_thickness])
            difference() {
                cube([track_width, len, track_thickness + 4]);
                translate([2, -1, track_thickness]) cube([track_width - 4, len + 2, 5]);
            }
}

if (is_undef(RENDER_TOWER) ? true : RENDER_TOWER) {
    if (part == "plate") {
        tower();
        // Gate beside the tower, tentacles pointing away from it.
        translate([base_radius + gate_bar + 6, 0, 0])
            rotate([0, 0, 90]) gate();
    } else {
        color("deepskyblue") tower();
        color("magenta") gate_installed();
        if (part == "scene")
            color("darkorange") track_stubs();
    }
}
