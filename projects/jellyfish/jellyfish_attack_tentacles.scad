// Jellyfish Attack — tentacles plate
//
// Part 3 of the multi-part Jellyfish Attack set, all printed flat on one
// plate:
//   - 8 free-hanging tentacle clusters, three tentacles each. Each screws
//     to a seat on the bell's rim with an M3x8 into an insert, and hangs
//     free beside the track.
//   - The stinging gate, which swings in the tunnel mouth on two M3x12
//     pivot screws through the tower's tunnel walls.
//
// PRINT ORIENTATION: as laid out, flat. Print the clusters in a contrasting
// colour (pink or orange) if you like.

include <jellyfish_attack_lib.scad>

/* [Layout] */
// Spacing between the tentacle clusters on the plate
cluster_pitch = 28; // [24:1:40]

/* [Rendering] */
// Curve resolution
$fn = 48; // [24:8:96]

if (is_undef(RENDER_PLATE) ? true : RENDER_PLATE) {
    n = len(cluster_angles);
    for (i = [0:n - 1])
        translate([(i - (n - 1) / 2) * cluster_pitch, 0, 0]) tentacle_cluster(i);
    translate([0, -cluster_length - gate_bar - 8, 0]) gate();
}
