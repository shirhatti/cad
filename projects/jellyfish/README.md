# Jellyfish track sets

Two original track-playset designs for 1:64 die-cast cars that sit between
ordinary pieces of orange track:

- **[Jellyfish Sting Tower](#jellyfish-sting-tower)**: one print with no
  hardware.
- **[Jellyfish Attack](#jellyfish-attack-multi-part)**: a multi-part version
  held together with M3 heat-set inserts. It adds a slam station,
  free-hanging tentacles and screw pivots.

## Jellyfish Sting Tower

![Jellyfish Sting Tower with track](jellyfish_sting_tower_scene.png)

An original track-playset module for 1:64 die-cast cars. A giant jellyfish
rears over the track, and the car drives through a tunnel in its twisted
stalk of oral arms. A curtain of stinging tentacles hangs across the tunnel
mouth: the car shoves it aside on the way in, and it swings back and slaps
the car as it passes.

It sits between ordinary pieces of orange track. Feed it from a launcher on
the eye side and run track out of the far end into the rest of your sets.

### Parts (`jellyfish_sting_tower.scad`)

One print plate holds two parts:

- **Tower**: the base with a railed lane, a track pocket at each end, the
  twisted stalk with its 45-degree gable tunnel, the scalloped bell with angry
  eyes, glowing spots and radial canal ridges, and two curtains of seven long
  wavy tentacles that trail from the rim to the base on either side of the
  track.
- **Stinging gate**: an axle bar with seven wavy tentacles.

The Customizer `part` setting switches between `plate` (what you print),
`assembly` (the gate hung in place) and `scene` (assembly plus reference
track ends).

### Fitting your track

Each lane end has a pocket `pocket_length` (25 mm) long and
`track_thickness` (2.0 mm) deep. Lay a track end in it and the track floor
sits flush with the lane, held between the rails.

The defaults assume the common orange track, about **41 mm** wide outside
with a floor about **2 mm** thick. **Measure your own track with calipers**
and set `track_width` and `track_thickness` before printing. If cars bump at
the joint, make the pocket a little deeper.

### Assembly

1. Hold the gate inside the tunnel mouth (the eye side), with the bar
   between the two small holes in the jaws and the flat face toward the
   oncoming car.
2. Thread a ~100 mm offcut of **1.75 mm filament** through one jaw, the gate
   bar and the other jaw. It is snug in the tower (2.0 mm holes) and loose in
   the gate (2.6 mm), so the gate swings freely.
3. Trim the ends flush, or mushroom them with a soldering iron.

### Key dimensions (defaults)

- Footprint 141 × 141 mm, 156 mm tall; print plate 181 × 141 mm
- Tunnel 50 mm wide; walls 50 mm tall, roof peak 75 mm
- Gate axle 46 mm above the lane; tentacle tips 10 mm above it
- Lane 42 mm between the rails

`jellyfish_sting_tower_test.scad` checks that a generous 35 × 38 mm car
envelope clears the tunnel and the rigid gate bar, that the tentacles reach
low enough to hit the car, and that the gate swings back without hitting the
tunnel. It also checks that every trailing tentacle stays clear of the lane,
the jaws and the stalk, and lands on the base.

### Printing

Print as laid out, with no supports: the tunnel roof is a 45-degree gable,
and the underside of the bell is a 45-degree cone. Sliced for the A1 at
0.20 mm in PLA, it takes about 11h35m and 284 g.

The tentacles' sway (`tentacle_sway`, 3 degrees) is kept gentle on purpose.
At 4 degrees or more the slicer starts adding small tree supports to the
tentacles. The canal ridges stop partway down the bell for the same reason:
lower down, they would stick out past the scalloped rim.

Print it in translucent blue or glow-in-the-dark filament to make it look
like a jellyfish.

## Jellyfish Attack (multi-part)

![Jellyfish Attack: slam station and tower](jellyfish_attack_scene.png)

The same jellyfish, split into parts that print in their best orientations
and screw together with M3 heat-set inserts. That allows three things the
one-piece tower can't do:

- **Slam station**: a separate track module. A big slam tentacle stands
  cocked between two posts, leaning just past upright onto two stops, with
  a thin trigger tentacle hanging into the lane. A car that hits the trigger
  tips the arm back over the top. It slams down through the lane behind the
  car and swings on like a pendulum. Once it hangs, the next car pushes past
  it like a gate.
- **Free-hanging tentacles**: 8 clusters of 3, printed flat and screwed to
  seats round the bell's rim, so they hang free instead of standing on the
  base.
- **Screw pivots**: the stinging gate and the slam arm turn on the tips of
  M3 screws, not a filament axle, so they swing freely and come out easily.

### Parts

| File | What | Time / PLA (A1, 0.20 mm) |
|---|---|---|
| `jellyfish_attack_tower.scad` | Base, lane, twisted stalk, tunnel with a smooth mouth collar | 4h25m / 132 g |
| `jellyfish_attack_bell.scad` | Bell with eyes, canals and spots; flat underside | 3h46m / 109 g |
| `jellyfish_attack_tentacles.scad` | 8 tentacle clusters and the stinging gate, flat | 1h04m / 21 g |
| `jellyfish_attack_slam_station.scad` | Station base with posts, and the slam arm | 2h23m / 49 g |

That's about 11h40m and 311 g in all. None of the plates needs supports. The
station is sliced with supports turned off: every overhang on it is 45° or
steeper, but the slicer still tried to fill its insert holes. Print the
tentacle clusters and the slam arm in a contrasting colour if you like.

Shared dimensions (including your **track width**: measure it) are in
`jellyfish_attack_constants.scad`. The part geometry is in
`jellyfish_attack_lib.scad`. `jellyfish_attack_assembly_reference.scad`
shows the whole set put together (`slam_pose` switches the arm between
cocked and hanging).

### Hardware

The same as the pull-up counter enclosure:

- **14 × M3×5×5 heat-set inserts** (Zruosiniy kit, 5.0 mm OD) in 4.4 mm
  holes, each with 2 mm of extra depth for the screw tip. If they go in too
  easily or too hard, change `insert_hole_d` by 0.1–0.2 mm.
- **6 × M3×12 button-head** (Mr. Pen kit): 2 for the gate pivots, 2 for the
  bell, 2 for the slam arm pivots.
- **8 × M3×8 button-head**: one per tentacle cluster.

`jellyfish_attack_test.scad` checks that every screw reaches its insert
without bottoming out, and that each pivot screw's tip sticks out 3.5 mm
into its moving part.

### Assembly

1. **Inserts.** Heat-set them flush, pressing in from outside:
   - **Tower:** one into each round pocket beside the tunnel mouth.
   - **Bell:** two into the underside, then one radially into each of the
     8 flat seats round the rim.
   - **Slam station:** one into the outer face of each post.
2. **Gate.** Hold it in the tunnel mouth (the eye side), with its flat face
   toward the oncoming car. Drive an M3×12 into each pocket. The screw tips
   become the pins the gate swings on. Check that it swings freely.
3. **Bell.** Set the bell on the stalk with the eyes over the gate. Drive
   two M3×12 up through the counterbores in the tunnel roof, using a 2 mm
   hex key from inside the tunnel.
4. **Tentacles.** Screw each cluster to a rim seat with an M3×8, with its
   tab flat on the seat and the tentacles hanging down.
5. **Slam arm.** Hold the arm between the posts, with the heavy tentacle up
   and the thin trigger down. Drive an M3×12 into each post. It should swing
   freely and come to rest hanging, tentacle down.

### Playing

Put the slam station on the track at least ~70 mm before the tower, so the
swinging arm clears it. To cock it, lift the arm up the side facing the
oncoming car and over the top until its shoulders rest on the stops. It
then stands just past upright with the trigger hanging in the lane. Launch
a car: it knocks the trigger and the tentacle slams down behind it. The
car then runs on through the jellyfish's tunnel, past the stinging gate.

The slam mechanism hasn't been test-printed. If the arm falls too easily
when cocked, raise `slam_tilt` (8°); if cars fail to trip it, lower it.
