// Board border: the notation surround, flush with the caps, with a skirt underneath that is the
// edge standoff (the board stands on it). The frame's flange tucks into a rebate in its underside,
// where bosses drop through holes in the flange to locate it (see "frame <-> border joint" in
// params.scad). Fix it either with screws up into inserts in the bosses, or with glue.
//
// Printed as eight pieces, split 2/4/2 along each edge: four corner Ls with two squares on each
// arm, and four sides of four squares each. The seams sit on the 2 and 6 lines, two squares away
// from the frame's quarter seams, and each side is centred over a frame seam, so each layer
// bridges the other's joints. Pick one with piece: 0..3 are the corners, 4..7 the sides,
// both counting anticlockwise from the a1 corner / the a-h edge.
//
// Inlaid notation comes out face-down (clean bed surface, no supports); raised notation face-up.
//
// Colour 3MF: render with lazy-union enabled; each top-level color() becomes its own part.
// See render.sh for the exact command line.

include <params.scad>

piece = 0; // [0:corner a1, 1:corner h1, 2:corner h8, 3:corner a8, 4:side 1st rank, 5:side h-file, 6:side 8th rank, 7:side a-file]

/* [Border] */
// screws: M3x4 heat-set insert in each boss, M3 screw and DIN 9021 washer from below.
// glue:   the bosses are plain locating pins; glue the flange into the rebate.
fasten       = "glue"; // [screws, glue]
border_raise = 0;              // border top above the cap tops (0 = flush)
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
seam       = border_w + 2*sq_size;             // corner pieces end on the 2 line
washer_r   = 4.5;                              // DIN 9021 M3 washer under each boss screw

assert(text_style == "inlay" || text_style == "raised", "text_style must be inlay or raised");
assert(text_t > 0 && text_t < border_top, "text_t out of range");
assert(text_weight >= 0 && text_weight < 1, "text_weight out of range");
assert(fasten == "screws" || fasten == "glue", "fasten must be screws or glue");
assert(piece >= 0 && piece <= 7, "piece must be 0..7");
assert(skirt_in < border_w - 2, "skirt too thin");
screws = fasten == "screws";
assert(!screws || skirt_in >= boss_off + washer_r + 0.5, "skirt too close to the boss screws");
assert(!screws || pcb_ext <= boss_off - washer_r - 0.5, "PCBs reach under the boss screws: move boss_off out");
assert(pcb_ext < skirt_in - 0.5, "PCBs run into the skirt");
assert(ctrl_insert_h <= border_w - skirt_in - 1, "controller box inserts go through the skirt");
assert(board_size - 2*seam <= bed_size, "side pieces don't fit the bed");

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
        // controller box: cable notch through the skirt and inserts for its screws
        at_ctrl(){
            translate([-1, ctrl_cable_dy - ctrl_cable_w/2, -rim_h - 1]) cube([border_w, ctrl_cable_w, ctrl_cable_h + 1]);
            for (y = ctrl_screw_ys) translate([-eps, y, ctrl_screw_z]) rotate([0, 90, 0])
                cylinder(d = insert_d, h = ctrl_insert_h);
        }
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
        if (screws) insert_holes();
        border_grooves();
        if (text_style == "inlay") notation_solid(cut = true);
    }
}

// piece 0 (the a1 corner) runs to the 2 line along both edges; piece 4 is the bottom edge
// between the 2 and 6 lines. The others are the same regions turned round the board centre.
module piece_box(){
    translate([mid, mid]) rotate(90*(piece % 4)) translate([-mid, -mid])
        translate([0, 0, -rim_h - 1]) linear_extrude(rim_h + border_top + text_t + 2)
            if (piece < 4) union(){
                square([seam, border_w + 1]);
                square([border_w + 1, seam]);
            } else
                translate([seam, 0]) square([board_size - 2*seam, border_w + 1]);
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
