// Board frame: grid with integrated border and inlaid notation.
// Printed as four quarters. They are not identical (the notation differs), so pick one with
// quarter_x / quarter_y: 0 = left/bottom, 1 = right/top.
//
// Colour 3MF: render with lazy-union enabled; each top-level color() becomes its own part.
// See render.sh for the exact command line.

include <params.scad>

quarter_x = 0; // [0, 1]
quarter_y = 0; // [0, 1]

/* [Border] */
border_raise = 0;              // border top above the cap tops (0 = flush)

/* [Notation] */
// inlay:  text set into the border, flush with its top. Best printed face-down (clean bed surface).
// raised: text sits on top of the border. Best printed face-up (keeps the black top layer unbroken).
text_style  = "inlay"; // [inlay, raised]
text_size   = 8;
text_t      = 0.6;             // inlay depth / raised height; a multiple of your layer height
text_weight = 0.3;             // extra stroke thickness per side, on top of the bold font
text_font   = "Liberation Sans:style=Bold";   // must be installed, or OpenSCAD silently substitutes

/* [Hidden] */
$fn = 50;
border_top = wall_h + face_t + border_raise;
inner_lo   = border_w - gap/2;                 // border inner edge (gap/2 short of the square line)
inner_hi   = board_size - border_w + gap/2;

assert(text_style == "inlay" || text_style == "raised", "text_style must be inlay or raised");
assert(text_t > 0 && text_t < border_top, "text_t out of range");
assert(text_weight >= 0 && text_weight < 1, "text_weight out of range");

// ---------------- grid ----------------
module grid(){
    difference(){
        cube([board_size, board_size, wall_h]);
        for (x = [0:7], y = [0:7])
            translate([border_w + half_wall + x*sq_size, border_w + half_wall + y*sq_size, -eps])
                cube([sq_inner, sq_inner, wall_h + 3]);
    }
}

// Note: the quarters split through the middle row/column of dogs, so those print as halves.
// Through holes for M3x4 heat-set inserts (see params.scad).
module dogs(){
    for (x = [0:8], y = [0:8])
        translate([border_w + x*sq_size, border_w + y*sq_size, 0]) cylinder(d = dog_d, h = wall_h);
}
module dog_holes(){
    for (x = [0:8], y = [0:8])
        translate([border_w + x*sq_size, border_w + y*sq_size, -eps]) cylinder(d = dog_hole_d, h = dog_hole_h);
}

// ---------------- border ----------------
module border_solid(){
    difference(){
        cube([board_size, board_size, border_top]);
        // opening for the playing area, top inner edge chamfered like the caps
        hull(){
            translate([inner_lo, inner_lo, -1])
                cube([inner_hi - inner_lo, inner_hi - inner_lo, border_top + 1 - edge_ch]);
            translate([inner_lo - edge_ch, inner_lo - edge_ch, border_top - edge_ch])
                cube([inner_hi - inner_lo + 2*edge_ch, inner_hi - inner_lo + 2*edge_ch, edge_ch + 1]);
        }
    }
}

// V-groove running along +Y, centred on x = 0, same profile as the gap between two caps
module vgroove(len){
    hull(){
        translate([-(gap/2 + edge_ch), -1, border_top - eps]) cube([gap + 2*edge_ch, len + 2, 1]);
        translate([-gap/2, -1, border_top - edge_ch]) cube([gap, len + 2, eps]);
    }
    translate([-gap/2, -1, border_top - face_t]) cube([gap, len + 2, face_t + 1]);
}

// grooves carry every file/rank line out across the border (this also hides the quarter seams)
module border_grooves(){
    for (i = [0:8]) {
        lx = border_w + i*sq_size;
        translate([lx, 0, 0])        vgroove(inner_lo);                                   // bottom
        translate([lx, inner_hi, 0]) vgroove(board_size - inner_hi);                      // top
        translate([0, lx, 0])        rotate([0, 0, -90]) vgroove(inner_lo);               // left
        translate([inner_hi, lx, 0]) rotate([0, 0, -90]) vgroove(board_size - inner_hi);  // right
    }
}

// ---------------- notation ----------------
module label(s, x, y, r) translate([x, y]) rotate(r)
    text(s, size = text_size, font = text_font, halign = "center", valign = "center");

module notation2d(){
    for (i = [0:7]) {
        c = border_w + (i + 0.5)*sq_size;
        label(chr(97 + i), c, border_w/2, 0);                  // files, bottom (white's side)
        label(chr(97 + i), c, board_size - border_w/2, 180);   // files, top (black's side)
        label(str(i + 1), border_w/2, c, 0);                   // ranks, left
        label(str(i + 1), board_size - border_w/2, c, 180);    // ranks, right
    }
}
// cut = true makes the inlay slightly taller so it cuts cleanly through the frame's top face
module notation_solid(cut = false){
    z = text_style == "inlay" ? border_top - text_t : border_top;
    h = text_t + (cut ? eps : 0);
    translate([0, 0, z]) linear_extrude(h) offset(r = text_weight) notation2d();
}

// ---------------- whole frame and quarters ----------------
module frame(){
    difference(){
        union(){ grid(); dogs(); border_solid(); }
        dog_holes();
        border_grooves();
        if (text_style == "inlay") notation_solid(cut = true);
    }
}

module quarter_box(){
    translate([quarter_x * board_size/2, quarter_y * board_size/2, -1])
        cube([board_size/2, board_size/2, border_top + text_t + 2]);
}

// ================= output: one quarter =================
// The text is either cut out of the frame (inlay) or sits on its top face (raised),
// so the two parts never overlap.
color(dark_colour) intersection(){ frame(); quarter_box(); }
color(text_colour) intersection(){ notation_solid(); quarter_box(); }
