// Board frame: the grid of walls and alignment dogs that the tile PCBs screw to from below,
// with a thin flange around the outside that tucks under the border (see border.scad).
// Printed as four quarters, the right way up. They are the same part turned round, but
// quarter_x / quarter_y still pick which one is rendered: 0 = left/bottom, 1 = right/top.

include <params.scad>

quarter_x = 0; // [0, 1]
quarter_y = 0; // [0, 1]

/* [Hidden] */
$fn = 50;
line_lo = border_w;                  // outer square lines
line_hi = board_size - border_w;

// ---------------- grid ----------------
// walls, with the outer wall thickened to edge_wall past the outer square lines
module grid_outline(out) translate([line_lo - out, line_lo - out]) square(line_hi - line_lo + 2*out);

module grid(){
    difference(){
        linear_extrude(wall_h) grid_outline(edge_wall);
        for (x = [0:7], y = [0:7])
            translate([border_w + half_wall + x*sq_size, border_w + half_wall + y*sq_size, -eps])
                cube([sq_inner, sq_inner, wall_h + 3]);
    }
}

module flange(){
    linear_extrude(flange_t) difference(){ grid_outline(flange_w); grid_outline(0); }
}

// The quarters split through the middle row/column of dogs, so those print as halves.
// The outer dogs are trimmed flush with the outer wall.
// Through holes for M3x4 heat-set inserts (see params.scad).
module dogs(){
    intersection(){
        for (x = [0:8], y = [0:8])
            translate([border_w + x*sq_size, border_w + y*sq_size, 0]) cylinder(d = dog_d, h = wall_h);
        linear_extrude(wall_h) grid_outline(edge_wall);
    }
}
module dog_holes(){
    for (x = [0:8], y = [0:8])
        translate([border_w + x*sq_size, border_w + y*sq_size, -eps]) cylinder(d = dog_hole_d, h = dog_hole_h);
}

// holes for the border's bosses
module boss_holes(){
    at_bosses() translate([0, 0, -1]) cylinder(d = boss_d + 2*fit_xy, h = flange_t + 2);
}

// ---------------- whole frame and quarters ----------------
module frame(){
    difference(){
        union(){ grid(); dogs(); flange(); }
        dog_holes();
        boss_holes();
    }
}

module quarter_box(){
    translate([quarter_x * board_size/2, quarter_y * board_size/2, -1])
        cube([board_size/2, board_size/2, wall_h + 2]);
}

// ================= output: one quarter =================
color(dark_colour) intersection(){ frame(); quarter_box(); }
