// Jellyfish Attack — tower
//
// Part 1 of the multi-part Jellyfish Attack set: the base with its railed
// lane and track pockets, the twisted stalk, and the tunnel with its smooth mouth collar.
// The bell (jellyfish_attack_bell.scad) screws on top, and the stinging
// gate (jellyfish_attack_tentacles.scad) swings in the tunnel mouth.
//
// INSERTS (2x M3x5x5): one into each side of the stalk, through the round
// pockets beside the tunnel mouth, pressed in until flush with the pocket
// floor. These carry the gate's pivot screws.
//
// SCREWS: 2x M3x12 for the gate pivots (in from the pockets; their tips are
// the pins the gate turns on), and 2x M3x12 up through the counterbores in
// the tunnel roof into the bell.
//
// PRINT ORIENTATION: as modelled, base down. No supports: the tunnel roof
// is a 45-degree gable, and the pockets and counterbores are small round
// holes. Dimensions (including your track width) are in
// jellyfish_attack_constants.scad.

include <jellyfish_attack_lib.scad>

/* [Stalk] */
// Number of oral arms twisted into the stalk (cosmetic; overrides the constant)
arm_count = 8; // [4:1:12]
// Twist of the arms, in degrees (above ~60 the slicer adds supports)
stalk_twist = 60; // [0:5:90]

/* [Rendering] */
// Curve resolution
$fn = 64; // [24:8:128]

if (is_undef(RENDER_PLATE) ? true : RENDER_PLATE)
    tower_body();
