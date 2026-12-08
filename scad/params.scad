// Shared dimensions for the frame and the caps (and later the pieces). All in mm.
// Included by frame.scad and caps.scad; not meant to be rendered on its own.

// ---------------- squares and walls ----------------
sq_size    = 45;               // square pitch
half_wall  = 1.5;              // half of the wall between squares (walls are 3 mm)
sq_inner   = sq_size - 2*half_wall;
wall_h     = 4;                // wall height = connector height (5) - cap face (1)
border_w   = 20;               // border width: outer edge to the edge of the playing area
board_size = sq_size*8 + 2*border_w;

// alignment dogs at every grid intersection (bosses on the frame, notches in the caps)
// The dog holes take M3x4 heat-set inserts for the tile PCBs, screwed from below.
// They go all the way through: the screws fill them, which also stops light leaking up.
dog_d      = 8;
dog_hole_d = 4;
dog_hole_h = 4.5;

// ---------------- cap surface (shared with the border, which is flush with it) ----------------
gap        = 0.4;              // gap between neighbouring caps, and between outer caps and border
face_t     = 1.0;              // user-facing plate of a cap
edge_ch    = 0.5;              // top edge chamfer -> V-groove between caps

// ---------------- colours ----------------
dark_colour  = "#222";         // frame, dark caps, light-blocking parts
light_colour = "white";        // light cap faces
text_colour  = "white";        // notation inlay
ring_colour  = "lightblue";    // diffuser rings
ring_alpha   = 0.6;

// tiny overlap so coincident faces don't leave slivers in boolean operations
eps = 0.01;

function is_dark(x, y) = (x + y) % 2 == 0;   // a1 is dark

assert(sq_inner > 0, "half_wall too thick for sq_size");
assert(dog_hole_d < dog_d, "dog hole wider than the dog");
assert(dog_hole_h >= wall_h, "dog holes must go through for the heat-set inserts");
