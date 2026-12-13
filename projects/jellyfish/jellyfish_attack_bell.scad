// Jellyfish Attack — bell
//
// Part 2 of the multi-part Jellyfish Attack set: the jellyfish's bell, with
// its angry eyes, radial canals and glowing spots. It screws onto the top
// of the stalk, and the eight tentacle clusters screw to its rim.
//
// INSERTS (10x M3x5x5): 2 into the flat underside (for the screws up from
// the tunnel roof), and 8 radially into the flat seats round the rim band
// (for the tentacle clusters). Press each in from outside until flush.
//
// PRINT ORIENTATION: as modelled, flat underside down. No supports: each
// rim seat has a 45-degree roof, and the brows slope back into the dome.
// Translucent blue or glow-in-the-dark filament suits it.

include <jellyfish_attack_lib.scad>

/* [Face] */
// Angle of each eye either side of the front, in degrees (cosmetic)
eye_spread = 22; // [10:1:40]
// How far the brows tilt down toward the middle, in degrees (angry)
brow_tilt = 25; // [0:1:45]
// Number of radial canal ridges round the back and sides
canal_count = 8; // [0:1:12]

/* [Rendering] */
// Curve resolution
$fn = 96; // [32:8:160]

if (is_undef(RENDER_PLATE) ? true : RENDER_PLATE)
    bell();
