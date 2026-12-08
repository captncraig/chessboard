// Chessboard grid (with integrated border + notation) and caps
// part = "assembly"  : full board, grid + border + all 64 caps (preview)
//        "quarter"   : one grid quadrant incl. border and inlaid notation (print upright, 4 of them)
//        "cap_light" : one light-square cap, flipped face-down for printing
//        "cap_dark"  : one dark-square cap, flipped face-down for printing
// Colour 3MF: OpenSCAD snapshot, Preferences > Features > lazy-union ON, export 3MF using model colours.
// Each top-level color() becomes its own part.
//
// NOTE: the four quarters are NOT identical any more (the notation differs), so "quarter" takes
// quarter_x / quarter_y to pick which one: 0 = left/bottom, 1 = right/top.
part      = "quarter";
quarter_x = 0;
quarter_y = 1;

// ================= grid =================
sq_size    = 45;
wall       = 1.5;              // half wall: 3 mm between squares
sq_inner   = sq_size - wall - wall;
extra      = 20;               // border width (outer edge to the edge of the playing area)
h          = 4;                // wall height = connector height (5) - cap face (1)
dog_d      = 8;
dog_hole_d = 4;
dog_hole_h = 4.5;
$fn = 50;
total_size = sq_size * 8 + extra + extra;

// ================= cap =================
gap        = 0.4;      // gap between neighbouring caps (and between outer caps and border)
rim_clear  = 0.1;      // per-side clearance of the drop part in the cell
boss_clear = 0.3;      // clearance around the bosses
face_t     = 1.0;      // user-facing plate
drop_h     = 1.5;      // black light-block that drops into the cell
edge_ch    = 0.5;      // top edge chamfer -> V-groove
ring_r     = 17;       // diffuser ring centreline radius
ring_w     = 3;
ring_ext   = 0;        // extend ring below the block toward the LEDs (max ~1.5)
hole_d     = 8.3;
hole_ch    = 0.3;
cap_fn     = 120;

// ================= border =================
border_raise = 0;              // border top above the cap tops (0 = flush)
border_top   = h + face_t + border_raise;
text_size    = 8;
text_d       = 0.6;            // inlay depth of the notation
text_font    = "Liberation Sans:style=Bold";
grid_colour  = "#222";
text_colour  = "white";

// ---------------- grid ----------------
module grid(){
    difference(){
        cube([total_size, total_size, h]);
        for (x = [0:7], y = [0:7])
            translate([extra + wall + x*sq_size, extra + wall + y*sq_size, -.01])
                cube([sq_inner, sq_inner, h + 3]);
    }
}
module dogs(){
    for (x = [0:8], y = [0:8])
        translate([extra + x*sq_size, extra + y*sq_size, 0]) cylinder(d = dog_d, h = h);
}
module dog_holes(){
    for (x = [0:8], y = [0:8])
        translate([extra + x*sq_size, extra + y*sq_size, -.01]) cylinder(d = dog_hole_d, h = dog_hole_h);
}

// ---------------- border ----------------
inner_lo = extra - gap/2;                        // border inner edge (gap/2 short of the square line)
inner_hi = total_size - extra + gap/2;

module border_solid(){
    difference(){
        cube([total_size, total_size, border_top]);
        // opening for the playing area, with the top inner edge chamfered like the caps
        hull(){
            translate([inner_lo, inner_lo, -1]) cube([inner_hi - inner_lo, inner_hi - inner_lo, border_top + 1 - edge_ch]);
            translate([inner_lo - edge_ch, inner_lo - edge_ch, border_top - edge_ch])
                cube([inner_hi - inner_lo + 2*edge_ch, inner_hi - inner_lo + 2*edge_ch, edge_ch + 1]);
        }
    }
}

// V-groove running along +Y, centred on x = 0, same profile as the gap between two caps
module vgroove(len){
    hull(){
        translate([-(gap/2 + edge_ch), -1, border_top - 0.001]) cube([gap + 2*edge_ch, len + 2, 1]);
        translate([-gap/2, -1, border_top - edge_ch]) cube([gap, len + 2, 0.01]);
    }
    translate([-gap/2, -1, border_top - face_t]) cube([gap, len + 2, face_t + 1]);
}

// grooves carry every file/rank line out across the border (hides the quarter seams too)
module border_grooves(){
    for (i = [0:8]) {
        lx = extra + i*sq_size;
        translate([lx, 0, 0]) vgroove(inner_lo);                          // bottom
        translate([lx, inner_hi, 0]) vgroove(total_size - inner_hi);      // top
        translate([0, lx, 0]) rotate([0, 0, -90]) vgroove(inner_lo);                              // left
        translate([inner_hi, lx, 0]) rotate([0, 0, -90]) vgroove(total_size - inner_hi);          // right
    }
}

module label(s, x, y, r) translate([x, y]) rotate(r)
    text(s, size = text_size, font = text_font, halign = "center", valign = "center");

module notation2d(){
    for (i = [0:7]) {
        c = extra + (i + 0.5)*sq_size;
        label(chr(97 + i), c, extra/2, 0);                     // files, bottom (white's side)
        label(chr(97 + i), c, total_size - extra/2, 180);      // files, top (black's side)
        label(str(i + 1), extra/2, c, 0);                      // ranks, left
        label(str(i + 1), total_size - extra/2, c, 180);       // ranks, right
    }
}
module notation_solid(){
    translate([0, 0, border_top - text_d]) linear_extrude(text_d + 0.001) notation2d();
}

module whole(){
    difference(){
        union(){ grid(); dogs(); border_solid(); }
        dog_holes();
        border_grooves();
        notation_solid();
    }
}

module quarter_box(){
    translate([quarter_x * total_size/2, quarter_y * total_size/2, -1])
        cube([total_size/2, total_size/2, border_top + 2]);
}

// ---------------- cap ----------------
// z = 0 at the underside of the face plate (which rests on the wall tops)
cap_w    = sq_size - gap;
rim_w    = sq_size - 2*wall - 2*rim_clear;
ring_bot = -drop_h - ring_ext;

module cap_hole(){
    translate([0, 0, ring_bot - 1]) cylinder(d = hole_d, h = face_t - ring_bot + 2, $fn = cap_fn);
    translate([0, 0, face_t - hole_ch])
        cylinder(d1 = hole_d, d2 = hole_d + 2*hole_ch + 0.02, h = hole_ch + 0.01, $fn = cap_fn);
}
module cap_ring_solid(){
    translate([0, 0, ring_bot]) linear_extrude(face_t - ring_bot)
        difference(){ circle(r = ring_r + ring_w/2, $fn = cap_fn); circle(r = ring_r - ring_w/2, $fn = cap_fn); }
}
module cap_face(){
    difference(){
        hull(){
            translate([-cap_w/2, -cap_w/2, 0]) cube([cap_w, cap_w, face_t - edge_ch]);
            translate([-(cap_w/2 - edge_ch), -(cap_w/2 - edge_ch), 0])
                cube([cap_w - 2*edge_ch, cap_w - 2*edge_ch, face_t]);
        }
        cap_ring_solid(); cap_hole();
    }
}
module cap_block(){
    difference(){
        translate([0, 0, -drop_h]) linear_extrude(drop_h)
            difference(){
                square(rim_w, center = true);
                for (sx = [-1, 1], sy = [-1, 1])
                    translate([sx*sq_size/2, sy*sq_size/2]) circle(d = dog_d + 2*boss_clear);
            }
        cap_ring_solid(); cap_hole();
    }
}
module cap_ring(){ difference(){ cap_ring_solid(); cap_hole(); } }

function is_dark(x, y) = (x + y) % 2 == 0;          // a1 is dark
module at_square(x, y) translate([extra + (x + 0.5)*sq_size, extra + (y + 0.5)*sq_size, h]) children();

module caps(){
    color("white")
        for (x = [0:7], y = [0:7]) if (!is_dark(x, y)) at_square(x, y) cap_face();
    color("#222")
        for (x = [0:7], y = [0:7]) at_square(x, y) { if (is_dark(x, y)) cap_face(); cap_block(); }
    color("lightblue", 0.6)
        for (x = [0:7], y = [0:7]) at_square(x, y) cap_ring();
}

module flip() translate([0, 0, face_t]) rotate([180, 0, 0]) children();

// ================= output =================
if (part == "assembly") {
    color(grid_colour) whole();
    color(text_colour) notation_solid();
    caps();
}
if (part == "quarter") {
    color(grid_colour) intersection(){ whole(); quarter_box(); }
    color(text_colour) intersection(){ notation_solid(); quarter_box(); }
}
if (part == "cap_light") {
    color("white") flip() cap_face();
    color("#222") flip() cap_block();
    color("lightblue", 0.6) flip() cap_ring();
}
if (part == "cap_dark") {
    color("#222") flip() { cap_face(); cap_block(); }
    color("lightblue", 0.6) flip() cap_ring();
}
