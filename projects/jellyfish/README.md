# Jellyfish Sting Tower

![Jellyfish Sting Tower with track](jellyfish_sting_tower_scene.png)

An original track-playset module for 1:64 die-cast cars. A giant jellyfish
rears over the track, and the car drives through a tunnel in its twisted
stalk of oral arms. A curtain of stinging tentacles hangs across the tunnel
mouth: the car shoves it aside on the way in, and it swings back and slaps
the car as it passes.

It sits between ordinary pieces of orange track. Feed it from a launcher on
the eye side and run track out of the far end into the rest of your sets.

## Parts (`jellyfish_sting_tower.scad`)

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

## Fitting your track

Each lane end has a pocket `pocket_length` (25 mm) long and
`track_thickness` (2.0 mm) deep. Lay a track end in it and the track floor
sits flush with the lane, held between the rails.

The defaults assume the common orange track, about **41 mm** wide outside
with a floor about **2 mm** thick. **Measure your own track with calipers**
and set `track_width` and `track_thickness` before printing. If cars bump at
the joint, make the pocket a little deeper.

## Assembly

1. Hold the gate inside the tunnel mouth (the eye side), with the bar
   between the two small holes in the jaws and the flat face toward the
   oncoming car.
2. Thread a ~100 mm offcut of **1.75 mm filament** through one jaw, the gate
   bar and the other jaw. It is snug in the tower (2.0 mm holes) and loose in
   the gate (2.6 mm), so the gate swings freely.
3. Trim the ends flush, or mushroom them with a soldering iron.

## Key dimensions (defaults)

- Footprint 141 × 141 mm, 156 mm tall; print plate 181 × 141 mm
- Tunnel 50 mm wide; walls 50 mm tall, roof peak 75 mm
- Gate axle 46 mm above the lane; tentacle tips 10 mm above it
- Lane 42 mm between the rails

`jellyfish_sting_tower_test.scad` checks that a generous 35 × 38 mm car
envelope clears the tunnel and the rigid gate bar, that the tentacles reach
low enough to hit the car, and that the gate swings back without hitting the
tunnel. It also checks that every trailing tentacle stays clear of the lane,
the jaws and the stalk, and lands on the base.

## Printing

Print as laid out, with no supports: the tunnel roof is a 45-degree gable,
and the underside of the bell is a 45-degree cone. Sliced for the A1 at
0.20 mm in PLA, it takes about 11h35m and 284 g.

The tentacles' sway (`tentacle_sway`, 3 degrees) is kept gentle on purpose.
At 4 degrees or more the slicer starts adding small tree supports to the
tentacles. The canal ridges stop partway down the bell for the same reason:
lower down, they would stick out past the scalloped rim. Print it in a translucent
blue or glow-in-the-dark filament to make it look like a jellyfish.
