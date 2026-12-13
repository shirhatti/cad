// Jellyfish Attack — shared constants
//
// Every dimension the multi-part Jellyfish Attack set shares between its
// printable parts, its tests and its assembly reference. Change a value here
// and every part and test follows.
//
// HARDWARE (the same as the pull-up counter enclosure):
//   - M3x5x5 heat-set inserts (Zruosiniy kit, 5.0 mm OD) in 4.4 mm holes,
//     pressed in from outside until flush. If they go in too easily or too
//     hard on your printer, change `insert_hole_d` by 0.1-0.2 mm.
//   - M3 button-head screws (ISO 7380, Mr. Pen kit): M3x12 for the pivots
//     and the bell, M3x8 for the tentacle clusters.

/* [Hidden] */
eps = 0.01;

// ---- Hardware -------------------------------------------------------------
insert_hole_d = 4.4;      // M3x5x5 insert (5.0 OD): ~0.6 under for the knurl
insert_depth = 5.0;       // insert length
insert_screw_room = 2.0;  // extra hole depth past an insert for the screw tip
m3_clear_d = 3.4;
m3_head_d = 5.7;          // ISO 7380 button head, 5.7 dia x 1.65
m3_head_h = 1.65;
m3_head_cb_d = 6.4;       // counterbore for a button head
pivot_hole_d = 3.7;       // moving parts turn on the screw's thread
screw_lengths = [6, 8, 10, 12, 16, 20]; // M3 button heads in the kit

// Pivots: a screw goes in from outside through an insert in an 8 mm wall,
// and its tip sticks out the far side as the pin a moving part turns on.
pivot_wall = 8;           // insert + clearance through to the inner face
pivot_screw_len = 12;     // M3x12
pivot_stub = pivot_screw_len - pivot_wall; // pin length past the wall
part_side_clearance = 0.5; // between a moving part and the walls, per side
pivot_pocket_d = 8;       // access pocket for the screw head and the iron

// ---- Track interface --------------------------------------------------------
// MEASURE YOUR TRACK: outside width across the side walls, and floor thickness.
track_width = 41;
track_thickness = 2.0;    // pocket depth; err on the deep side
pocket_length = 25;       // track end each pocket takes
track_clearance = 0.5;    // per side, between the track and the rails
base_thickness = 4;
rail_height = 5;
rail_thickness = 4;

deck_top = base_thickness;                      // lane floor height
lane_width = track_width + 2 * track_clearance; // between the rails
tunnel_width = lane_width + 2 * rail_thickness; // rails run flush to the walls

// ---- Tower: stalk and tunnel ----------------------------------------------
tunnel_wall_height = 50;  // clear height before the 45-degree gable roof
min_tunnel_wall = pivot_wall; // the tunnel walls carry the gate's pivot inserts
stalk_height = 90;
stalk_radius = 40;
arm_depth = 3;            // twisted grooves between the oral arms
arm_count = 8;
stalk_twist = 60;         // more than ~60 makes the slicer add supports
stalk_flare = 1.15;

tunnel_apex = tunnel_wall_height + tunnel_width / 2;
stalk_top = deck_top + stalk_height;
stalk_min_radius = stalk_radius - arm_depth;
stalk_top_max_r = (stalk_radius + arm_depth) * stalk_flare;
function stalk_scale(z) = 1 + (stalk_flare - 1) * z / stalk_height;

// The mouth collar: a smooth cone enveloping the arm crests, between the
// pivot walls' outer faces, front and back.
function collar_r(z) = (stalk_radius + arm_depth) * stalk_scale(z);
pivot_x = tunnel_width / 2 + pivot_wall;        // pivot wall outer face

// Lane runs past the stalk with a track pocket at each end.
deck_half_length = stalk_radius + arm_depth + pocket_length + 6;
pocket_start = deck_half_length - pocket_length;

// ---- Bell -------------------------------------------------------------------
bell_radius = 60;
bell_band_height = 10;    // vertical band at the rim that takes the inserts
bell_dome_height = 42;
bell_scallops = 12;
bell_scallop_depth = 3;
spot_radius = 4;
canal_count = 8;
canal_radius = 1.4;
canal_low_el = 25;        // canals stop above the tentacle spot faces
eye_radius = 11;
eye_elevation = 20;
eye_spread = 22;
brow_tilt = 25;
base_radius = bell_radius + 4;                  // sea-floor disc

// Two screws up from the tunnel roof into inserts in the bell's underside.
bell_screw_len = 12;      // M3x12
bell_screw_y = 20;        // along the tunnel's ridge, either side of centre
bell_screw_seat_z = stalk_top - (bell_screw_len - insert_depth - 1);

// ---- Stinging gate (tunnel mouth) ---------------------------------------------
gate_thickness = 2.4;
gate_bar = 8;             // square bar round the pivot holes
gate_tentacles = 7;
gate_floor_gap = 10;
gate_width = tunnel_width - 2 * part_side_clearance;
axle_z = deck_top + tunnel_wall_height - gate_bar / 2 - 1;
wall_front_y = sqrt(pow(stalk_min_radius * stalk_scale(axle_z - deck_top), 2)
    - pow(tunnel_width / 2, 2));
axle_y = -(wall_front_y - gate_bar);
gate_reach = axle_z - deck_top - gate_floor_gap; // pivot to tentacle tips

// ---- Free-hanging tentacle clusters -------------------------------------------
// Azimuths of the clusters, measured from +X, either side of the track.
cluster_angles = [-30, -10, 10, 30, 150, 170, 190, 210];
cluster_tentacles = 3;
cluster_tab_width = 14;
cluster_tab_thickness = 3;
cluster_thickness = 2.4;
cluster_screw_len = 8;    // M3x8
cluster_tip_gap = 12;     // tentacle tips above the lane floor
spot_face_r = bell_radius - bell_scallop_depth - 1; // clear of the scallop valleys
// The tab spans the band, so the tentacles start at the bell's underside.
cluster_length = stalk_top - (deck_top + cluster_tip_gap);

// ---- Slam station -------------------------------------------------------------
slam_gap = tunnel_width;  // between the posts
slam_pivot_z = deck_top + 70;
slam_hub = 8;             // square hub bar round the pivot holes
slam_hub_length = slam_gap - 2 * part_side_clearance;
slam_arm_thickness = 8;
slam_flap_thickness = 3;
slam_reach = slam_pivot_z - deck_top - 8;       // pivot to either tip
slam_shoulder = 22;       // full-width shoulder that lands on the stops
slam_tilt = 8;            // how far past vertical the cocked arm leans
slam_flap_width = 16;
slam_post_depth = 16;
slam_post_top = slam_pivot_z + slam_hub / 2 + 4;
slam_gusset = 20;         // outward reach of the post gussets at the base
slam_half_length = slam_post_depth / 2 + 2 + pocket_length;
slam_half_width = pivot_x + slam_gusset;
// Stops on the posts' inner faces that the cocked arm's shoulders lean on.
slam_stop_from = 16;      // contact patch, along the arm from the pivot
slam_stop_to = 22;
slam_stop_reach = 2.5;    // how far each stop sticks into the gap
// Each stop tapers down the post face to nothing here (along the arm from
// the pivot). Steep enough (~78 degrees) that the slicer adds no supports,
// yet clear of the hub's corners as the arm turns.
slam_stop_base = 4;
// The arm's tentacle: a hull chain of [x, y, radius] circles from the
// shoulder, curling at the tip. Every circle stays inside slam_reach of the
// pivot so the hanging arm clears the lane.
slam_curl = [[0, 24, 13], [2, 33, 12], [-1, 42, 10.5], [4, 49, 9],
    [11, 51, 7.5], [17, 47, 6], [17, 41, 5]];
