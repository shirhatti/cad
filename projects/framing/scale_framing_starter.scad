// Framing Construction Starter (heat-set inserts)
//
// The satisfying parts of house framing, without the scale: beams, joists,
// gussets and screws on a 20mm grid that you can build, tear down and
// rebuild. Members are chunky (beams 10 x 20mm, joists 10 x 30mm) so M3
// heat-set inserts fit comfortably and the parts survive handling.
//
// THE GRID: every member has a single row of insert holes, 10mm from each
// end and then every 20mm, 10mm in from the member's "datum" edge (beams
// are 20 wide, so their row is centred; joists are 30 deep, so their row
// sits 10mm from one long edge and 20mm from the other). Lengths are grid
// multiples, so a member butted against another lands its first hole 20mm
// from the other's row: any member can join any other at any hole.
//
// Holes go all the way through. Print beams with empty holes and melt an
// insert in only where a joint lands, from whichever face the gusset is on.
// One hole takes one insert, so two fasteners can never share a hole.
//
// GUSSETS do the joining: flat plates screwed across a joint into face
// inserts, like truss nail plates. Plates are symmetric through their
// thickness, so flipping one over gives its mirror image.
//
// Set `part` and export each STL. Print `coupon` first: seat an M3 insert in
// each hole (1, 2 and 3 dimples = 4.0, 4.2, 4.4mm), drive a screw, and set
// `hole_d` to the hole that held best.
//
// DATUM: each part lies flat on the bed at Z=0. Members start at X=0 and run
//   along +X, with the datum edge at Y=0. Gussets are centred on their
//   junction hole. The corner bracket's inner corner is on the X axis.
// PRINT ORIENTATION: as modelled. Beams and joists print flat, holes up, so
//   insert holes are round. No supports needed.

/* [Part] */
// Which part to render (wall_preview is a layout check, not a print)
part = "coupon"; // [coupon, beam60, beam80, beam100, beam120, beam140, beam160, beam180, beam200, beam220, joist200, joist220, gusset_straight, gusset_t, gusset_l, gusset_cross, corner_bracket, wall_preview]

/* [Inserts] */
// Insert hole diameter: print the coupon and pick the hole that held best
hole_d = 4.2; // [3.8:0.1:4.8]
// Lead-in chamfer at each end of an insert hole, so the insert starts straight
hole_lead_in = 0.4; // [0:0.1:1]

/* [Members] */
// Member thickness (Z when printing): the insert hole depth
member_thickness = 10; // [8:1:14]
// Chamfer on a member's top edges, for comfortable handling
edge_chamfer = 0.8; // [0:0.2:2]

/* [Gussets] */
// Gusset plate thickness (keep at least 2mm under the M3 screw length minus engagement)
gusset_thickness = 3; // [2:0.5:4]
// Screw clearance hole through gussets and brackets (M3)
screw_clearance = 3.4; // [3.2:0.1:3.8]
// Radius of the gusset's outside corners
gusset_corner_r = 3; // [0:0.5:8]
// Fillet radius in the gusset's inside corners
gusset_fillet_r = 4; // [0:0.5:8]

/* [Corner Bracket] */
// Bracket leg thickness (same as the gussets, so one screw length fits all)
bracket_thickness = 3; // [2:0.5:5]
// Bracket width along the joint (two screws per leg, 20mm apart)
bracket_width = 36; // [30:1:40]
// Thickness of the bracing ribs at each end of the bracket
bracket_rib = 3; // [2:0.5:5]

/* [Rendering] */
$fa = 2;
$fs = 0.4;

/* [Hidden] */
eps = 0.01;
GRID = 20;               // hole pitch: the whole system is built on it
EDGE = GRID / 2;         // first hole from each end, and the row from the datum edge
BEAM_DEPTH = 20;         // beams: 10 x 20
JOIST_DEPTH = 30;        // joists: 10 x 30
BEAM_LENGTHS = [60, 80, 100, 120, 140, 160, 180, 200, 220];
JOIST_LENGTHS = [200, 220];
COUPON_HOLES = [4.0, 4.2, 4.4];
SCREW_HEAD_D = 5.7;      // M3 button head (ISO 7380)
INSERT_LENGTH = 5.7;     // M3 standard heat-set insert
SCREW_LENGTH = 8;        // M3 x 8 button-head screws

// Gusset hole patterns in grid units, origin at the junction hole. Each
// consecutive pair is one straight arm of the plate.
//   straight: splices two members end to end (2 holes each side).
//   t:        a member butting into the side of another (3 + 2 holes).
//   l:        a corner: 2 holes on the running member, 2 up the butting one.
//             Compact on purpose: it leaves free holes beside the corner
//             for the corner bracket.
//   cross:    a node where members meet from four sides (2 per arm + centre).
GUSSET_STRAIGHT = [[[-1.5, 0], [1.5, 0]]];
GUSSET_T = [[[-1, 0], [1, 0]], [[0, 0], [0, 2]]];
GUSSET_L = [[[0, 0], [1, 0]], [[0, 0], [0, 2]]];
GUSSET_CROSS = [[[-2, 0], [2, 0]], [[0, -2], [0, 2]]];

// Corner bracket: wall-leg holes sit EDGE above the floor (a bottom plate's
// row) and floor-leg holes EDGE out from the wall face, so a wall standing
// flush on a joist rim screws into the rim's row.
BRACKET_HOLE_RISE = EDGE;
BRACKET_HOLE_REACH = EDGE;
BRACKET_LEG = GRID;      // leg length from the inner corner
BRACKET_RIB_LEG = 13;    // rib triangle legs

// ============================================================
// Functions (also used by the tests)
// ============================================================

function hole_count(len) = len / GRID;
// Hole positions along a member, measured from its start.
function hole_xs(len) = [for (i = [0 : hole_count(len) - 1]) EDGE + i * GRID];

// Every hole of a gusset pattern, in mm, de-duplicated.
function _pts(arm) = let (
    a = arm[0], b = arm[1],
    n = round(norm(b - a))
) [for (i = [0 : n]) (a + (b - a) * (n == 0 ? 0 : i / n)) * GRID];
function _has(list, p) = len([for (q = list) if (norm(q - p) < eps) 1]) > 0;
function _dedupe(list, acc = [], i = 0) =
    i >= len(list) ? acc
    : _dedupe(list, _has(acc, list[i]) ? acc : concat(acc, [list[i]]), i + 1);
function gusset_holes(pattern) = _dedupe([for (arm = pattern) each _pts(arm)]);

// Bounding box [[xmin, ymin], [xmax, ymax]] of a gusset outline.
function gusset_bounds(pattern) = let (
    h = gusset_holes(pattern),
    xs = [for (p = h) p[0]], ys = [for (p = h) p[1]]
) [[min(xs) - EDGE, min(ys) - EDGE], [max(xs) + EDGE, max(ys) + EDGE]];

// A placed gusset (in a 2D layout plane): [pattern, junction, [sx, sy]].
// sx/sy = -1 mirrors it (flip the plate over).
function placed_holes(g) =
    [for (p = gusset_holes(g[0])) g[1] + [p[0] * g[2][0], p[1] * g[2][1]]];

// A placed member (in a 2D layout plane): [first hole, direction, length,
// depth, datum] where direction and datum are unit vectors; datum points
// from the hole row toward the datum edge.
function member_holes(m) = [for (i = [0 : hole_count(m[2]) - 1]) m[0] + i * GRID * m[1]];

// ============================================================
// Assumptions
// ============================================================

echo(str("Insert hole ", hole_d, "mm; screws M3 x ", SCREW_LENGTH,
    " (", SCREW_LENGTH - gusset_thickness, "mm into the insert through a gusset)"));
assert(hole_d > 3.5 && hole_d < 5, "hole_d should suit an M3 heat-set insert");
assert(member_thickness >= INSERT_LENGTH + 1, "members too thin to bury an insert");
assert(SCREW_LENGTH - gusset_thickness <= INSERT_LENGTH,
    "screw would bottom out past the insert");
assert(SCREW_LENGTH - gusset_thickness >= 3, "too little screw engagement in the insert");
assert(bracket_thickness <= gusset_thickness + 1, "bracket too thick for the same screws");

// ============================================================
// Members
// ============================================================

// Insert hole through a member (or the coupon), with lead-ins at both faces.
module insert_hole(d = hole_d, h = member_thickness) {
    translate([0, 0, -eps]) cylinder(h = h + 2 * eps, d = d);
    if (hole_lead_in > 0) {
        translate([0, 0, h - hole_lead_in])
            cylinder(h = hole_lead_in + eps, d1 = d, d2 = d + 2 * hole_lead_in + 2 * eps);
        translate([0, 0, -eps])
            cylinder(h = hole_lead_in + eps, d1 = d + 2 * hole_lead_in + 2 * eps, d2 = d);
    }
}

// A block len x depth x thickness with its top edges chamfered (the bottom
// stays sharp to sit flat on the bed).
module chamfered_block(len, depth, t = member_thickness, c = edge_chamfer) {
    if (c <= 0) {
        cube([len, depth, t]);
    } else {
        intersection() {
            // Long top edges
            rotate([90, 0, 90])
                linear_extrude(len)
                    polygon([[0, 0], [depth, 0], [depth, t - c], [depth - c, t],
                             [c, t], [0, t - c]]);
            // End top edges
            translate([0, depth, 0]) rotate([90, 0, 0])
                linear_extrude(depth)
                    polygon([[0, 0], [len, 0], [len, t - c], [len - c, t],
                             [c, t], [0, t - c]]);
        }
    }
}

// A beam or joist: one row of insert holes EDGE from the datum edge (Y=0).
module member(len, depth) {
    assert(len % GRID == 0, str("member length ", len, " is not a grid multiple"));
    difference() {
        chamfered_block(len, depth);
        for (x = hole_xs(len)) translate([x, EDGE, 0]) insert_hole();
    }
}

module beam(len) member(len, BEAM_DEPTH);
module joist(len) member(len, JOIST_DEPTH);

// ============================================================
// Coupon
// ============================================================

COUPON_DEPTH = 26;
COUPON_DIMPLE_D = 2;
module coupon() {
    n = len(COUPON_HOLES);
    len = n * GRID;
    difference() {
        chamfered_block(len, COUPON_DEPTH);
        for (i = [0 : n - 1]) {
            translate([EDGE + i * GRID, COUPON_DEPTH - EDGE, 0])
                insert_hole(d = COUPON_HOLES[i]);
            // i+1 dimples identify the hole: 1 = smallest
            for (j = [0 : i])
                translate([EDGE + i * GRID + (j - i / 2) * (COUPON_DIMPLE_D + 1),
                           (COUPON_DEPTH - EDGE - COUPON_HOLES[i] / 2) / 2,
                           member_thickness - 0.6])
                    cylinder(h = 1, d = COUPON_DIMPLE_D);
        }
    }
}

// ============================================================
// Gussets
// ============================================================

// Round outside corners by r, then fillet inside corners by f.
module rounded(r, f) {
    offset(r = -f) offset(delta = f)
        offset(r = r) offset(delta = -r)
            children();
}

module gusset_outline(pattern) {
    rounded(gusset_corner_r, gusset_fillet_r)
        union() {
            for (arm = pattern) {
                a = arm[0] * GRID;
                b = arm[1] * GRID;
                lo = [min(a[0], b[0]), min(a[1], b[1])] - [EDGE, EDGE];
                hi = [max(a[0], b[0]), max(a[1], b[1])] + [EDGE, EDGE];
                translate(lo) square(hi - lo);
            }
        }
}

module gusset(pattern) {
    linear_extrude(gusset_thickness)
        difference() {
            gusset_outline(pattern);
            for (p = gusset_holes(pattern)) translate(p) circle(d = screw_clearance);
        }
}

// ============================================================
// Corner bracket
// ============================================================

// 2D teardrop for a horizontal hole: a circle with a 45-degree point toward
// -Y, which becomes +Z once the hole is rotated to run along +Y.
module teardrop(d) {
    hull() {
        circle(d = d);
        translate([0, -d / 2 * sqrt(2)]) square(eps, center = true);
    }
}

// Prints as modelled: floor leg on the bed (along +Y), wall leg standing up
// at Y = 0..bracket_thickness, ribs at both ends. The wall face is the Y=0
// plane and the floor is Z=0. Centred on X; its holes are at X = +/-EDGE.
module corner_bracket() {
    t = bracket_thickness;
    w = bracket_width;
    difference() {
        union() {
            translate([-w / 2, 0, 0]) cube([w, BRACKET_LEG, t]);              // floor leg
            translate([-w / 2, 0, 0]) cube([w, t, BRACKET_LEG]);              // wall leg
            for (x = [-w / 2, w / 2 - bracket_rib])
                translate([x, 0, 0]) rotate([90, 0, 90])
                    linear_extrude(bracket_rib)
                        polygon([[t - eps, t - eps], [BRACKET_RIB_LEG + t, t - eps],
                                 [t - eps, BRACKET_RIB_LEG + t]]);
        }
        for (x = [-EDGE, EDGE]) {
            translate([x, BRACKET_HOLE_REACH, -eps])
                cylinder(h = t + 2 * eps, d = screw_clearance);
            // Horizontal as printed: a teardrop (point up) needs no support.
            translate([x, -eps, BRACKET_HOLE_RISE]) rotate([-90, 0, 0])
                linear_extrude(t + 2 * eps) teardrop(screw_clearance);
        }
    }
}

// ============================================================
// First build layout (wall_preview)
// ============================================================
//
// Floor (laid flat, seen from above; units mm): two joist220 rims along X
// with their datum edges facing in, three joist200 joists between them, L
// gussets at the corners and T gussets at the middle joist, on top.
// Wall (in its own plane: U along the wall, V up from the floor): two beam220
// plates, three beam180 studs at 100mm centres, L gussets at the corners and
// T gussets at the middle stud, on the outside face.
// The wall stands on the front rim, its outside face flush with the floor's
// edge; two corner brackets on the inside face screw into free plate and rim
// holes beside the corner gussets.
//
// The tests check that every fastener lands on a member hole and that no
// two fasteners share one.

FLOOR_MEMBERS = [
    [[10, 20], [1, 0], 220, JOIST_DEPTH, [0, 1]],     // front rim
    [[10, 240], [1, 0], 220, JOIST_DEPTH, [0, -1]],   // back rim
    [[10, 40], [0, 1], 200, JOIST_DEPTH, [-1, 0]],    // joists
    [[110, 40], [0, 1], 200, JOIST_DEPTH, [-1, 0]],
    [[210, 40], [0, 1], 200, JOIST_DEPTH, [1, 0]],
];
FLOOR_GUSSETS = [
    [GUSSET_L, [10, 20], [1, 1]],
    [GUSSET_L, [210, 20], [-1, 1]],
    [GUSSET_L, [10, 240], [1, -1]],
    [GUSSET_L, [210, 240], [-1, -1]],
    [GUSSET_T, [110, 20], [1, 1]],
    [GUSSET_T, [110, 240], [1, -1]],
];
WALL_MEMBERS = [
    [[10, 10], [1, 0], 220, BEAM_DEPTH, [0, -1]],     // bottom plate
    [[10, 210], [1, 0], 220, BEAM_DEPTH, [0, 1]],     // top plate
    [[10, 30], [0, 1], 180, BEAM_DEPTH, [-1, 0]],     // studs
    [[110, 30], [0, 1], 180, BEAM_DEPTH, [-1, 0]],
    [[210, 30], [0, 1], 180, BEAM_DEPTH, [-1, 0]],
];
WALL_GUSSETS = [
    [GUSSET_L, [10, 10], [1, 1]],
    [GUSSET_L, [210, 10], [-1, 1]],
    [GUSSET_L, [10, 210], [1, -1]],
    [GUSSET_L, [210, 210], [-1, -1]],
    [GUSSET_T, [110, 10], [1, 1]],
    [GUSSET_T, [110, 210], [1, -1]],
];
// Bracket centres along X (wall U); holes at +/-EDGE.
BRACKET_XS = [60, 160];
// The wall's outside face (Y) on the floor, and the floor's top (Z).
WALL_Y = 0;
FLOOR_TOP = member_thickness;

// 2D layout -> 3D placement of a member lying in that plane.
module place_member(m) {
    p = m[0]; d = m[1]; len = m[2]; depth = m[3]; q = m[4];
    // Body frame: X along d from the member's start, Y from the datum edge.
    start = p - EDGE * d + EDGE * q;
    yv = -q;
    multmatrix([[d[0], yv[0], 0, start[0]],
                [d[1], yv[1], 0, start[1]],
                [0, 0, 1, 0],
                [0, 0, 0, 1]])
        // Mirrored frames (det < 0) are fine: the member is symmetric in Z.
        member(len, depth);
}

module place_gusset(g) {
    translate(g[1]) scale([g[2][0], g[2][1], 1]) gusset(g[0]);
}

// Wall plane (U, V) -> world: U = X, V = Z above the floor, wall from
// Y = WALL_Y (outside face) to WALL_Y + member_thickness (inside face).
module to_wall() {
    translate([0, WALL_Y + member_thickness, FLOOR_TOP]) rotate([90, 0, 0]) children();
}

module wall_preview() {
    color("BurlyWood") for (m = FLOOR_MEMBERS) place_member(m);
    color("Silver") translate([0, 0, FLOOR_TOP])
        for (g = FLOOR_GUSSETS) place_gusset(g);
    color("Tan") to_wall() for (m = WALL_MEMBERS) place_member(m);
    // Outside face gussets: the wall's Z=member_thickness side faces -Y.
    color("Silver") to_wall() translate([0, 0, member_thickness])
        for (g = WALL_GUSSETS) place_gusset(g);
    color("SteelBlue")
        for (x = BRACKET_XS)
            translate([x, WALL_Y + member_thickness, FLOOR_TOP]) corner_bracket();
}

// ============================================================
// Part selection
// ============================================================

module framing_part(name) {
    if (name == "coupon") coupon();
    else if (name == "joist200") joist(200);
    else if (name == "joist220") joist(220);
    else if (name == "gusset_straight") gusset(GUSSET_STRAIGHT);
    else if (name == "gusset_t") gusset(GUSSET_T);
    else if (name == "gusset_l") gusset(GUSSET_L);
    else if (name == "gusset_cross") gusset(GUSSET_CROSS);
    else if (name == "corner_bracket") corner_bracket();
    else if (name == "wall_preview") wall_preview();
    else {
        lengths = [for (l = BEAM_LENGTHS) if (str("beam", l) == name) l];
        assert(len(lengths) == 1, str("unknown part: ", name));
        beam(lengths[0]);
    }
}

// Guard: skip rendering when included by another file (e.g. tests).
if (is_undef(RENDER_FRAMING) ? true : RENDER_FRAMING) {
    framing_part(part);
}
