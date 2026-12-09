// Shared dimensions for the frame, the border and the caps (and later the pieces). All in mm.
// Included by frame.scad, border.scad and caps.scad; not meant to be rendered on its own.
//
// z = 0 is the underside of the frame (the top of the tile PCBs); the frame walls run up to wall_h
// and the cap faces and the border top are flush at wall_h + face_t.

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

// ---------------- frame <-> border joint ----------------
// The frame's outer wall is thickened to edge_wall past the outer square line, and a flange
// flange_t thick runs out to flange_w under the border. The border has a matching rebate in its
// underside, and bosses on the rebate ceiling drop through holes in the flange. The bosses locate
// the frame; an M3 screw from below into a heat-set insert in each boss, with a large washer
// (DIN 9021, 9 mm OD), clamps the flange up against the border.
// All "past the line" distances are measured outward from the outer square line.
edge_wall   = 3;               // outer wall of the frame, past the line (holds the outer dog inserts)
flange_t    = 2;               // flange thickness
flange_w    = 13;              // flange reaches this far past the line
fit_xy      = 0.25;            // per-side clearance, frame to border, sideways
fit_z       = 0.1;             // clearance above the flange and the outer wall
boss_d      = 6.4;             // border boss around the insert
boss_off    = 7.5;             // boss centre, past the line
boss_along  = sq_size/4;       // boss centre along the edge, from the square's line (clear of the
                               // notation at the square centre and the groove on the line)
insert_d    = dog_hole_d;      // same M3x4 heat-set inserts as the dog holes
insert_h    = 4;
boss_lift   = 0.25;            // boss stops this far above the frame underside, so the washer
                               // clamps the flange rather than bottoming out on the boss

// one boss per square along each edge; positions for the bottom edge, rotate for the others
function boss_points() = [for (i = [0:7]) [border_w + i*sq_size + boss_along, border_w - boss_off]];
module at_bosses() for (r = [0:3])
    translate([board_size/2, board_size/2]) rotate(90*r) translate([-board_size/2, -board_size/2])
        for (p = boss_points()) translate(p) children();

// ---------------- skirt and controller box ----------------
rim_h          = 15;           // skirt height below the frame underside: room for the PCBs and wiring

// The controller box hangs on the outside of the border on the a-file side, centred on the a4/a5
// line. The border's a-file side piece has a cable notch at the bottom of the skirt and two
// horizontal M3x4 heat-set inserts for the box's screws (see controller.scad).
ctrl_cable_w   = 22;           // cable notch: wide enough to pass the JST-PH 8 plug
ctrl_cable_h   = rim_h - 1;    // open at the bottom, up to just under the controller PCB
ctrl_cable_dy  = -9.433;       // notch centre along the edge, from the box centre (the PCB's JST, U34)
ctrl_screw_ys  = [-26, 16];    // box screws along the edge, from the box centre, clear of the notch
ctrl_screw_z   = -rim_h/2;     // screw height (z = 0 is the frame underside)
ctrl_insert_h  = 5;
// local frame for the box: origin on the board's outer edge at the box centre, x outward, y along
// the edge (towards rank 8), z as the board
module at_ctrl() translate([0, board_size/2, 0]) mirror([1, 0, 0]) children();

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
assert(edge_wall >= dog_hole_d/2 + 0.8, "edge_wall too thin around the outer dog inserts");
assert(boss_off - boss_d/2 - fit_xy >= edge_wall + 0.5, "boss holes cut into the frame's outer wall");
assert(boss_off + boss_d/2 + fit_xy <= flange_w - 1, "flange too narrow outside the boss holes");
assert(flange_w + fit_xy < border_w, "flange runs past the board edge");
assert(boss_lift + insert_h <= wall_h + face_t - 0.6, "inserts come too close to the border top");
