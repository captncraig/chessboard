// Square caps: a face plate on top, a black light-blocking block that drops into the cell,
// a diffuser ring over the LEDs and a hole for the piece connector.
// All parts come out flipped face-down, ready to print.
//
// part = cap_light / cap_dark : one cap
//        plate_light / plate_dark : plate_count caps in a grid, for a full print bed
//
// Colour 3MF: render with lazy-union enabled; each top-level color() becomes its own part.
// See render.sh for the exact command line.

include <params.scad>

part = "plate_light"; // [cap_light, cap_dark, plate_light, plate_dark]

/* [Plates] */
plate_count   = 16;            // 32 caps of each colour -> two plates of 16
plate_spacing = 3;             // gap between caps on the bed
bed_size      = 256;           // printable area (square), only used for a fit check

/* [Cap] */
rim_clear  = 0.1;              // per-side clearance of the drop block in the cell
boss_clear = 0.3;              // clearance around the dogs
drop_h     = 1.5;              // height of the block that drops into the cell
ring_r     = 17;               // diffuser ring centreline radius
ring_w     = 3;
ring_ext   = 0;                // extend the ring below the block toward the LEDs
hole_d     = 8.3;              // connector hole
hole_ch    = 0.3;              // chamfer on the hole's top edge

/* [Hidden] */
cap_fn   = 120;
$fn      = 50;                 // everything else (e.g. the dog notches)
cap_w    = sq_size - gap;
rim_w    = sq_size - 2*half_wall - 2*rim_clear;
ring_bot = -drop_h - ring_ext;
ring_out = ring_r + ring_w/2;
ring_in  = ring_r - ring_w/2;

assert(ring_ext <= 1.5, "ring_ext above ~1.5 runs into the LEDs");
assert(cap_w - 2*edge_ch > 0, "edge chamfer too large for the cap");
assert(hole_d/2 < ring_in, "connector hole overlaps the diffuser ring");
assert(ring_out < rim_w/2, "diffuser ring wider than the drop block");
assert(ring_out < sq_size/sqrt(2) - (dog_d/2 + boss_clear), "diffuser ring hits the dog notches");

// z = 0 at the underside of the face plate (which rests on the wall tops)
module cap_hole(){
    translate([0, 0, ring_bot - 1]) cylinder(d = hole_d, h = face_t - ring_bot + 2, $fn = cap_fn);
    translate([0, 0, face_t - hole_ch])
        cylinder(d1 = hole_d, d2 = hole_d + 2*hole_ch + 2*eps, h = hole_ch + eps, $fn = cap_fn);
}
module cap_ring_solid(){
    translate([0, 0, ring_bot]) linear_extrude(face_t - ring_bot)
        difference(){ circle(r = ring_out, $fn = cap_fn); circle(r = ring_in, $fn = cap_fn); }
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

module flip() translate([0, 0, face_t]) rotate([180, 0, 0]) children();

// ---------------- layout ----------------
plate_cols  = ceil(sqrt(plate_count));
plate_pitch = cap_w + plate_spacing;
n_caps      = part == "plate_light" || part == "plate_dark" ? plate_count : 1;

assert(n_caps == 1 || plate_cols * plate_pitch - plate_spacing <= bed_size,
       str(plate_count, " caps don't fit a ", bed_size, " mm bed"));

// place each child copy at its spot on the plate (or at the origin for a single cap)
module laid_out() for (i = [0:n_caps - 1])
    translate([(i % plate_cols) * plate_pitch, floor(i / plate_cols) * plate_pitch, 0]) children();

// ================= output =================
light = part == "cap_light" || part == "plate_light";

if (light) {
    color(light_colour) laid_out() flip() cap_face();
    color(dark_colour)  laid_out() flip() cap_block();
} else {
    color(dark_colour)  laid_out() flip() { cap_face(); cap_block(); }
}
color(ring_colour, ring_alpha) laid_out() flip() cap_ring();
