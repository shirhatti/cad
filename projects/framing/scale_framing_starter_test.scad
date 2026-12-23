// Unit tests for the Framing Construction Starter
//
// Checks the 20mm grid, the insert and screw stack-up, and that the first
// build in wall_preview really goes together: every fastener lands on a
// member hole, no hole takes two fasteners, and no two plates overlap.
//
// Run with: just test

/* [Hidden] */

RENDER_FRAMING = false;
include <scale_framing_starter.scad>

echo("=== Framing Starter Tests ===");

// ---- Grid ------------------------------------------------------------------
for (l = concat(BEAM_LENGTHS, JOIST_LENGTHS)) {
    xs = hole_xs(l);
    assert(l % GRID == 0, str("FAIL: length ", l, " is not a grid multiple"));
    assert(xs[0] == EDGE && xs[len(xs) - 1] == l - EDGE,
        str("FAIL: holes on a ", l, "mm member are not EDGE from each end"));
    assert(len(xs) == l / GRID, str("FAIL: wrong hole count on a ", l, "mm member"));
}
echo("PASS: every member has holes EDGE from each end, every GRID");

// A member butted against another's datum edge puts its first hole on the
// grid: EDGE from the other's row to its edge + EDGE to the first hole.
assert(EDGE + EDGE == GRID, "FAIL: butt joints fall off the grid");
assert(BEAM_DEPTH == 2 * EDGE, "FAIL: beam hole row is not centred");
assert(JOIST_DEPTH > BEAM_DEPTH, "FAIL: joists should be deeper than beams");
echo("PASS: butt joints land on the grid");

// ---- Inserts and screws ----------------------------------------------------
for (d = concat(COUPON_HOLES, [hole_d])) {
    assert((BEAM_DEPTH - d) / 2 - hole_lead_in >= 6,
        str("FAIL: too little plastic around a ", d, "mm hole"));
    assert(EDGE - d / 2 - hole_lead_in >= 6, "FAIL: hole too close to a member end");
}
assert(GRID - max(COUPON_HOLES) - 2 * hole_lead_in >= 12, "FAIL: holes too close together");
echo("PASS: solid plastic around every insert hole");

assert(SCREW_LENGTH - gusset_thickness <= INSERT_LENGTH, "FAIL: screw bottoms out (gusset)");
assert(SCREW_LENGTH - bracket_thickness <= INSERT_LENGTH, "FAIL: screw bottoms out (bracket)");
assert(SCREW_LENGTH - max(gusset_thickness, bracket_thickness) >= 3,
    "FAIL: too little thread engagement");
assert(screw_clearance > 3 && screw_clearance < SCREW_HEAD_D - 1,
    "FAIL: clearance hole doesn't suit an M3 button head");
echo("PASS: M3 x 8 screws engage the insert without bottoming");

// ---- Gussets ---------------------------------------------------------------
for (p = [GUSSET_STRAIGHT, GUSSET_T, GUSSET_L, GUSSET_CROSS]) {
    b = gusset_bounds(p);
    for (h = gusset_holes(p)) {
        assert(h[0] - b[0][0] >= EDGE && b[1][0] - h[0] >= EDGE, "FAIL: hole near gusset edge");
        // Every hole is on the grid relative to the junction.
        assert(h[0] % GRID == 0 || abs(h[0] % GRID) == EDGE, "FAIL: gusset hole off grid");
    }
}
// Straight gusset: holes either side of the butt joint are 2 x EDGE apart.
_sh = gusset_holes(GUSSET_STRAIGHT);
assert(len(_sh) == 4 && _sh[1][0] == -EDGE && _sh[2][0] == EDGE,
    "FAIL: straight gusset doesn't straddle a butt joint");
// Arms are as wide as a beam, so plates sit flush with the member edges.
_lb = gusset_bounds([[[0, 0], [1, 0]]]);
assert(_lb[1][1] - _lb[0][1] == BEAM_DEPTH, "FAIL: gusset arms aren't beam width");
assert(len(gusset_holes(GUSSET_T)) == 5, "FAIL: T gusset hole count");
assert(len(gusset_holes(GUSSET_L)) == 4, "FAIL: L gusset hole count");
assert(len(gusset_holes(GUSSET_CROSS)) == 9, "FAIL: cross gusset hole count");
echo("PASS: gusset holes on the grid with an EDGE margin");

// ---- Corner bracket --------------------------------------------------------
_head = SCREW_HEAD_D / 2 + 0.5;
assert(BRACKET_HOLE_REACH - _head >= bracket_thickness,
    "FAIL: floor-leg screw head hits the wall leg");
assert(BRACKET_HOLE_RISE - _head >= bracket_thickness,
    "FAIL: wall-leg screw head hits the floor leg");
assert(EDGE + _head <= bracket_width / 2 - bracket_rib, "FAIL: screw head hits a rib");
assert(BRACKET_HOLE_RISE == EDGE, "FAIL: wall-leg holes miss a bottom plate's row");
assert(BRACKET_LEG - BRACKET_HOLE_REACH >= _head, "FAIL: floor-leg hole too near the edge");
echo("PASS: corner bracket screws clear the legs and ribs");

// ---- Plate fit -------------------------------------------------------------
_longest = max(concat(BEAM_LENGTHS, JOIST_LENGTHS));
assert(_longest <= 256 - 2 * 10, str("FAIL: ", _longest, "mm member won't fit the A1 plate"));
echo("PASS: the longest member fits the build plate");

// ---- First build (wall_preview) --------------------------------------------
function all_holes(members) = [for (m = members) each member_holes(m)];
function count_at(list, p) = len([for (q = list) if (norm(q - p) < eps) 1]);

// Footprint [[xmin, ymin], [xmax, ymax]] of a placed gusset.
function placed_bounds(g) = let (
    b = gusset_bounds(g[0]),
    xs = [b[0][0] * g[2][0], b[1][0] * g[2][0]],
    ys = [b[0][1] * g[2][1], b[1][1] * g[2][1]]
) [g[1] + [min(xs), min(ys)], g[1] + [max(xs), max(ys)]];
function overlaps(a, b) =
    a[0][0] < b[1][0] - eps && b[0][0] < a[1][0] - eps &&
    a[0][1] < b[1][1] - eps && b[0][1] < a[1][1] - eps;

// Bracket fasteners, in the floor plane and in the wall plane.
_bracket_floor = [for (x = BRACKET_XS, dx = [-EDGE, EDGE])
    [x + dx, WALL_Y + member_thickness + BRACKET_HOLE_REACH]];
_bracket_wall = [for (x = BRACKET_XS, dx = [-EDGE, EDGE]) [x + dx, BRACKET_HOLE_RISE]];
_bracket_feet = [for (x = BRACKET_XS)
    [[x - bracket_width / 2, WALL_Y + member_thickness],
     [x + bracket_width / 2, WALL_Y + member_thickness + BRACKET_LEG]]];

module check_frame(name, members, gussets, extra_fasteners, extra_plates) {
    holes = all_holes(members);
    fasteners = concat([for (g = gussets) each placed_holes(g)], extra_fasteners);
    for (f = fasteners) {
        assert(count_at(holes, f) == 1, str("FAIL: ", name, " fastener at ", f, " misses a hole"));
        assert(count_at(fasteners, f) == 1, str("FAIL: ", name, " hole ", f, " has two fasteners"));
    }
    plates = concat([for (g = gussets) placed_bounds(g)], extra_plates);
    for (i = [0 : len(plates) - 1], j = [0 : len(plates) - 1])
        if (i < j) assert(!overlaps(plates[i], plates[j]),
            str("FAIL: ", name, " plates ", i, " and ", j, " overlap"));
    echo(str("PASS: ", name, ": ", len(fasteners), " fasteners, each on its own hole"));
}

check_frame("floor", FLOOR_MEMBERS, FLOOR_GUSSETS, _bracket_floor, _bracket_feet);
// Wall gussets are on the outside face, brackets on the inside, so only
// the gussets can collide with each other; holes are shared either way.
check_frame("wall", WALL_MEMBERS, WALL_GUSSETS, _bracket_wall, []);

// The wall sits on the front rim, flush with the floor's outside edge.
_rim = FLOOR_MEMBERS[0];
assert(_rim[0][1] + EDGE * _rim[4][1] - _rim[3] == WALL_Y, "FAIL: wall not flush with the rim edge");
// Wall width matches the floor.
assert(WALL_MEMBERS[0][2] == _rim[2], "FAIL: wall and floor widths differ");
// Studs span exactly between the plates.
assert(WALL_MEMBERS[2][2] + 2 * BEAM_DEPTH == WALL_MEMBERS[1][0][1] + EDGE,
    "FAIL: studs don't span between the plates");
echo("PASS: wall stands flush on the floor's front rim");

echo("=== All Framing Starter Tests Passed ===");
