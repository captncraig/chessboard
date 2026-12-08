// Board border: the notation surround, flush with the caps, with a skirt underneath that is the
// edge standoff (the board stands on it). The frame's flange tucks into a rebate in its underside
// and is screwed up into bosses there (see "frame <-> border joint" in params.scad).
//
// Printed as four L pieces, one per corner, in a pinwheel: each takes one whole edge minus one
// square plus the corner, so its seams sit on file/rank lines one square away from the frame's
// quarter seams and each layer bridges the other's joints. Pick one with piece (0..3, counting
// anticlockwise from the a1 corner).
//
// Inlaid notation comes out face-down (clean bed surface, no supports); raised notation face-up.
//
// Colour 3MF: render with lazy-union enabled; each top-level color() becomes its own part.
// See render.sh for the exact command line.

include <params.scad>

piece = 0; // [0, 1, 2, 3]

/* [Border] */
border_raise = 0;              // border top above the cap tops (0 = flush)
rim_h        = 15;             // skirt height below the frame underside: room for the PCBs and wiring
skirt_in     = 13;             // skirt inner face, past the outer square line
pcb_ext      = 2;              // how far the tile PCBs reach past the outer square line

/* [Notation] */
// inlay:  text set into the border, flush with its top. Best printed face-down (clean bed surface).
// raised: text sits on top of the border. Best printed face-up (keeps the black top layer unbroken).
text_style  = "inlay"; // [inlay, raised]
text_size   = 8;
text_t      = 0.6;             // inlay depth / raised height; a multiple of your layer height
text_weight = 0.3;             // extra stroke thickness per side, on top of the bold font
text_font   = "Liberation Sans:style=Bold";   // must be installed, or OpenSCAD silently substitutes

/* [Print] */
bed_size = 256;                // printable area (square), only used for a fit check

/* [Hidden] */
$fn = 50;
border_top = wall_h + face_t + border_raise;
inner_lo   = border_w - gap/2;                 // border inner edge (gap/2 short of the square line)
inner_hi   = board_size - border_w + gap/2;
mid        = board_size/2;
cut        = mid + sq_size;                    // where piece 0's long arm ends (a file line)
washer_r   = 4.5;                              // DIN 9021 M3 washer under each boss screw

assert(text_style == "inlay" || text_style == "raised", "text_style must be inlay or raised");
assert(text_t > 0 && text_t < border_top, "text_t out of range");
assert(text_weight >= 0 && text_weight < 1, "text_weight out of range");
assert(skirt_in >= boss_off + washer_r + 0.5, "skirt too close to the boss screws");
assert(skirt_in < border_w - 2, "skirt too thin");
assert(pcb_ext <= boss_off - washer_r - 0.5, "PCBs reach under the boss screws: move boss_off out");
assert(cut <= bed_size, str("border pieces are ", cut, " mm long, more than the ", bed_size, " mm bed"));

// ---------------- body ----------------
module ring2d(out_from_line) difference(){
    square(board_size);
    translate([border_w - out_from_line, border_w - out_from_line])
        square(board_size - 2*border_w + 2*out_from_line);
}

module border_solid(){
    difference(){
        translate([0, 0, -rim_h]) cube([board_size, board_size, rim_h + border_top]);
        // opening for the playing area, top inner edge chamfered like the caps
        hull(){
            translate([inner_lo, inner_lo, -rim_h - 1])
                cube([inner_hi - inner_lo, inner_hi - inner_lo, rim_h + border_top + 1 - edge_ch]);
            translate([inner_lo - edge_ch, inner_lo - edge_ch, border_top - edge_ch])
                cube([inner_hi - inner_lo + 2*edge_ch, inner_hi - inner_lo + 2*edge_ch, edge_ch + 1]);
        }
        // rebate for the frame's thickened outer wall
        translate([0, 0, -1]) linear_extrude(wall_h + fit_z + 1)
            difference(){ square(board_size); ring2d(edge_wall + fit_xy); }
        // rebate for the flange
        translate([0, 0, -1]) linear_extrude(flange_t + fit_z + 1)
            difference(){ square(board_size); ring2d(flange_w + fit_xy); }
        // inside the skirt: PCBs and wiring
        translate([0, 0, -rim_h - 1]) linear_extrude(rim_h + 1)
            difference(){ square(board_size); ring2d(skirt_in); }
    }
}

module bosses(){
    at_bosses() translate([0, 0, boss_lift]) cylinder(d = boss_d, h = flange_t + fit_z - boss_lift + eps);
}
module insert_holes(){
    at_bosses() translate([0, 0, boss_lift - 1]) cylinder(d = insert_d, h = insert_h + 1);
}

// V-groove running along +Y, centred on x = 0, same profile as the gap between two caps
module vgroove(len){
    hull(){
        translate([-(gap/2 + edge_ch), -1, border_top - eps]) cube([gap + 2*edge_ch, len + 2, 1]);
        translate([-gap/2, -1, border_top - edge_ch]) cube([gap, len + 2, eps]);
    }
    translate([-gap/2, -1, border_top - face_t]) cube([gap, len + 2, face_t + 1]);
}

// grooves carry every file/rank line out across the border (this also hides the piece seams)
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
// cut = true makes the inlay slightly taller so it cuts cleanly through the border's top face
module notation_solid(cut = false){
    z = text_style == "inlay" ? border_top - text_t : border_top;
    h = text_t + (cut ? eps : 0);
    translate([0, 0, z]) linear_extrude(h) offset(r = text_weight) notation2d();
}

// ---------------- whole border and pieces ----------------
module border(){
    difference(){
        union(){ border_solid(); bosses(); }
        insert_holes();
        border_grooves();
        if (text_style == "inlay") notation_solid(cut = true);
    }
}

// piece 0 owns the bottom edge up to the cut and the left edge below mid - sq_size;
// the others are the same region turned round the board centre
module piece_box(){
    translate([mid, mid]) rotate(90*piece) translate([-mid, -mid])
        translate([0, 0, -rim_h - 1]) linear_extrude(rim_h + border_top + text_t + 2) union(){
            square([cut, border_w + 1]);
            square([border_w + 1, board_size - cut]);
        }
}

// inlaid text prints face-down, raised text face-up
module print_orient(){
    if (text_style == "inlay") translate([0, 0, border_top]) rotate([180, 0, 0]) children();
    else translate([0, 0, rim_h]) children();
}

// ================= output: one piece =================
// The text is either cut out of the border (inlay) or sits on its top face (raised),
// so the two parts never overlap.
color(dark_colour) print_orient() intersection(){ border(); piece_box(); }
color(text_colour) print_orient() intersection(){ notation_solid(); piece_box(); }
