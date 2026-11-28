# Framing Construction Starter

The satisfying parts of house framing, with no attempt at true scale: beams,
joists, gussets and screws on a grid system you can build, tear down and
rebuild. Members are chunky (beams 10 × 20 mm, joists 10 × 30 mm), so M3
heat-set inserts fit comfortably and the parts survive handling.

## The system

- **20 mm grid.** Every member has one row of insert holes, 10 mm from each
  end and then every 20 mm. Lengths are grid multiples (60–220 mm), so a
  member butted against another puts its first hole exactly 20 mm from the
  other's row: any member can join any other at any hole.
- **The row is 10 mm from the datum edge.** On beams (20 wide) that is the
  centreline. On joists (30 deep) the row sits 10 mm from one long edge and
  20 mm from the other. Butt other members against the **near** (10 mm)
  edge.
- **Holes go all the way through.** Print every hole empty and melt an
  insert in only where a joint actually lands, from the face the plate is on.
  One hole takes one insert, so two plates can't share a hole, even on
  opposite faces.
- **Gussets do the joining.** Flat plates (straight, T, L, cross) screw
  across joints into face inserts, like truss nail plates. They are the same
  through their thickness, so flip one over to get its mirror image. A
  90-degree corner bracket handles wall-to-floor joints.

## Parts (`scale_framing_starter.scad`)

Set `part` in the Customizer and export each STL:

| Part | What it is | Print (A1 profile, PLA) |
| --- | --- | --- |
| `coupon` | **Print this first.** Three holes, 4.0, 4.2 and 4.4 mm, marked with 1, 2 and 3 dimples | 23m, 7 g |
| `beam60` … `beam220` | 10 × 20 studs and plates, every 20 mm | 20m (60) to 50m (220), 6–20 g |
| `joist200`, `joist220` | 10 × 30 joists and rims | 57m / 1h02m, 26 / 28 g |
| `gusset_straight` | Splices two members end to end: 2 holes each side | 14m, 4 g |
| `gusset_t` | A member butting into the side of another: 3 holes + 2 | 16m, 5 g |
| `gusset_l` | A corner: 2 holes along the running member, 2 up the butting one | 14m, 4 g |
| `gusset_cross` | Four members meeting at a node: 2 per arm + centre | 23m, 9 g |
| `corner_bracket` | 90-degree joints. Teardrop holes, so no supports | 24m, 4 g |
| `wall_preview` | The first build, assembled. A layout check, not a print | |

The L gusset is deliberately compact (2 + 2 holes, not 3 + 3). That leaves
free holes beside each corner for the corner brackets.

## Hardware

- M3 standard heat-set inserts (5.7 mm long, CNC Kitchen / ruthex style),
  about 100
- M3 × 8 mm button-head screws, about 100. 8 mm clears a 3 mm gusset and
  leaves 5 mm in the insert without bottoming out.
- Soldering iron at about 230 °C for PLA, or 250 °C for PETG

## Print settings

- PLA for stiffness (PETG if joints will flex)
- Print everything as modelled: beams flat with holes up (vertical holes print
  round), plates flat, the bracket on its floor leg
- 4+ perimeters, 25–40% infill: the holes need solid plastic around them
- No supports

## First build

`wall_preview` shows this assembly, and the unit test checks that every screw
lands on a member hole and no hole takes two screws.

1. **Coupon.** Seat an insert in each hole, drive a screw into each, and set
   `hole_d` to the hole that held best. Then export the rest.
2. **Floor** (220 × 260 mm, laid flat): two `joist220` rims with their near
   edges facing in, and three `joist200` joists between them at 100 mm
   centres. L gussets at the four corners and T gussets at both ends of the
   middle joist, on top.
3. **Wall** (220 × 220 mm): two `beam220` plates and three `beam180` studs at
   100 mm centres. L gussets at the four corners and T gussets at both ends of
   the middle stud, all on the outside face.
4. **Stand the wall on the floor**, outside face flush with the front rim's
   edge, and fix it with two corner brackets on the inside face. They go on
   plate holes 3–4 and 8–9 (counting from 1), which line up with the same
   holes in the rim.

That takes 2 × `joist220`, 3 × `joist200`, 2 × `beam220`, 3 × `beam180`,
8 × `gusset_l`, 4 × `gusset_t` and 2 × `corner_bracket`: about 12 h and
285 g printed one part at a time, plus 60 inserts and 60 screws.

**Why three studs, not five:** a 220 mm plate has 11 holes. Five studs would
need 2 corner L's (2 holes each) plus three T's (3 each) = 13 holes. For
more studs, use a longer wall: splice plates with a straight gusset.

**Then:** a second wall at the back, a truss (cross gussets at the nodes),
sheathing panels screwed to spare grid holes, a window opening with a header
beam.

## Reference starters

- House Framing Generator (devtoolsdaily.com/3d/house-framing-generator):
  free OpenSCAD framing layouts and cut lists. Borrow the framing logic
  (headers, cripples, blocking), not the scale.
- Studs & Co 1:16 wood framing kits: the same idea in pine and glue, and a
  good reference for build sequence.
