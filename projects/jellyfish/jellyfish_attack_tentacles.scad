// Jellyfish Attack — tentacles plate
//
// Part 3 of the multi-part Jellyfish Attack set, all printed flat on one
// plate:
//   - 8 tentacles that hang from the bell's rim beside the track. Each
//     screws to a seat on the rim with an M3x8 into an insert. Choose:
//       dangly: a chain of five links on print-in-place joints that swings
//         when bumped. The joints come off the plate loose; if one sticks,
//         flex it side to side a few times to free it.
//       stiff: a cluster of three wavy tentacles in one piece.
//   - The stinging gate, which swings in the tunnel mouth on two M3x12
//     pivot screws through the tower's tunnel walls.
//
// PRINT ORIENTATION: as laid out, flat. Print the clusters in a contrasting
// colour (pink or orange) if you like.

include <jellyfish_attack_lib.scad>

/* [Tentacles] */
// Dangly chains on print-in-place joints, or stiff three-tentacle clusters
tentacle_style = "dangly"; // [dangly, stiff]

/* [Layout] */
// Spacing between the tentacles on the plate (dangly chains use at least 16)
cluster_pitch = 28; // [16:1:40]

/* [Rendering] */
// Curve resolution
$fn = 48; // [24:8:96]

if (is_undef(RENDER_PLATE) ? true : RENDER_PLATE) {
    n = len(cluster_angles);
    for (i = [0:n - 1])
        translate([(i - (n - 1) / 2) * cluster_pitch, 0, 0])
            if (tentacle_style == "dangly") dangly_tentacle();
            else tentacle_cluster(i);
    translate([0, -cluster_length - gate_bar - 8, 0]) gate();
}
