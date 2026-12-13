// Jellyfish Attack — assembly reference (not printed)
//
// The whole set put together: the slam station on the track before the
// tower, its arm cocked, and the tower with its bell, tentacle clusters and
// stinging gate. Orange slabs are reference track.

include <jellyfish_attack_lib.scad>

/* [View] */
// Pose of the slam arm
slam_pose = "cocked"; // [cocked, hanging]
// Distance between the station and the tower, centre to centre
station_distance = 190; // [150:5:300]
// Tentacles hanging from the bell
tentacle_style = "dangly"; // [dangly, stiff]

/* [Rendering] */
// Curve resolution
$fn = 48; // [24:8:96]

color("deepskyblue") tower_body();
color("lightskyblue") bell_installed();
for (i = [0:len(cluster_angles) - 1])
    color("hotpink")
        if (tentacle_style == "dangly") dangly_tentacle_installed(cluster_angles[i]);
        else tentacle_cluster_installed(cluster_angles[i], i);
color("magenta") gate_installed();

translate([0, -station_distance, 0]) {
    color("mediumaquamarine") slam_station_base();
    color("hotpink") slam_arm_installed(slam_pose);
    color("silver") slam_stop_screws();
}
color("darkorange") {
    track_piece(-station_distance - slam_half_length - 80,
        -station_distance - slam_half_length + pocket_length);
    track_piece(-station_distance + slam_half_length - pocket_length,
        -deck_half_length + pocket_length);
    track_piece(deck_half_length - pocket_length, deck_half_length + 80);
}
