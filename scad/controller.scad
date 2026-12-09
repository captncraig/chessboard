// Controller box: holds the controller PCB (Pico 2 W carrier, hardware/chessbored, 75 x 50 mm) on
// the outside of the border, on the a-file side at the a4/a5 line. Two parts:
//   shell: top, walls and screw bosses. Printed upside down (top on the bed).
//   base:  floor plate with the PCB standoffs. Printed flat.
//
// The PCB sits like the tile PCBs: its top at z = 0, so the 5 mm pogo connector (U2) comes up flush
// with the box top, which is flush with the border and the caps. The Pico 2 W is soldered flat on the
// top; the JST-PH 8 (U34) and the 1000 uF cap (C1, laid flat) are on the underside. The PCB's long
// edge nearest the JST faces the board, so the plug and cable go straight through the inner wall and
// the notch in the border skirt.
//
// Fitting:
//   1. Two M3 screws from inside the shell, through its inner wall, into the inserts in the border.
//   2. Lay the PCB on the base. Long M3 screws from below go through the base standoffs and the
//      PCB's two holes into inserts in posts that hang from the shell top; two shorter ones go into
//      bosses in the strip between the PCB and the inner wall.

include <params.scad>

part = "shell"; // [shell, base]

/* [Controller PCB, in its own coordinates (EasyEDA, mm)] */
pcb_l      = 75;               // x, laid along the board edge
pcb_w      = 50;               // y; the y = pcb_w edge faces the board
pcb_t      = 1.6;
pcb_holes  = [[5, 5], [70, 45]];   // M3 (3.4 mm) mounting holes
pogo_xy    = [65, 25];             // U2
pogo_d     = 8.3;                  // same hole as the caps
pogo_ch    = 0.3;
pico_xy    = [26.924, 25];         // U1 centre
pico_size  = [51, 21];
pico_h     = 3.7;                  // Pico board + micro-USB receptacle above the PCB top
usb_x      = 0;                    // USB end of the Pico: the PCB's x = 0 edge
usb_z      = 2.4;                  // micro-USB centre above the PCB top
jst_x      = 28.067;               // U34 pin row centre, on the underside
jst_depth  = 6;                    // how far the header and plug hang below the PCB

/* [Box] */
wall       = 2;
top_t      = 2;
top_skin   = 0.8;              // top thickness left over the Pico pocket
clear      = 1;                // round the PCB
jst_room   = 8;                // between the PCB and the inner wall, for the plug
post_d     = 7;                // shell posts and base standoffs at the PCB holes
boss_d     = 7;                // base screw bosses in the board-side strip
usb_hole   = [9.5, 4.5];       // through the end wall, for the plug's metal shell
usb_relief = [12, 8, 1.2];     // pocket outside the end wall for the plug's overmould

/* [Hidden] */
$fn = 40;
box_top = wall_h + face_t;                     // flush with the border top
box_bot = -rim_h;                              // on the table
box_h   = box_top - box_bot;
pcb_top = 0;
in_l    = pcb_l + 2*clear;
in_w    = jst_room + pcb_w + clear;
out_l   = in_l + 2*wall;
out_w   = in_w + 2*wall;
base_t  = wall;
pcb_x0  = wall + jst_room;                     // PCB board-facing edge, from the board edge

// PCB coordinates -> box frame (x outward from the board edge, y along it, centred)
function bx(p) = [pcb_x0 + (pcb_w - p[1]), p[0] - pcb_l/2];
module at_pcb(p) translate(concat(bx(p), [0])) children();

strip_bosses = [for (s = [-1, 1]) [wall + jst_room/2, s*(in_l/2 - boss_d/2)]];

assert(pcb_top + pico_h + 0.4 <= box_top - top_skin, "Pico doesn't fit under the top");
assert(pcb_top - pcb_t - jst_depth >= box_bot + base_t + 0.5, "JST hangs onto the base");
assert(jst_room >= boss_d, "board-side strip too narrow for the base bosses");
for (y = ctrl_screw_ys) {
    assert(abs(y - ctrl_cable_dy) >= ctrl_cable_w/2 + 3.5, "a box screw is in the cable notch");
    assert(abs(y) <= in_l/2 - boss_d - 3, "a box screw runs into a base boss");
}
assert(abs(bx([jst_x, 0])[1] - ctrl_cable_dy) < 0.5, "ctrl_cable_dy (params.scad) doesn't match the JST");

module shell(){
    difference(){
        union(){
            difference(){
                translate([0, -out_l/2, box_bot + base_t]) cube([out_w, out_l, box_h - base_t]);
                translate([wall, -in_l/2, box_bot - 1]) cube([in_w, in_l, box_h + 1 - top_t]);
            }
            // posts down to the PCB top at its holes
            for (h = pcb_holes) at_pcb(h) translate([0, 0, pcb_top]) cylinder(d = post_d, h = box_top - pcb_top - eps);
            // base bosses in the board-side strip, merged into the inner wall
            for (b = strip_bosses) translate([b[0], b[1], box_bot + base_t])
                hull(){ cylinder(d = boss_d, h = box_h - base_t); translate([-b[0], -boss_d/2, 0]) cube([1, boss_d, box_h - base_t]); }
        }
        for (h = pcb_holes) at_pcb(h) translate([0, 0, pcb_top - eps]) cylinder(d = insert_d, h = insert_h + 0.5);
        for (b = strip_bosses) translate([b[0], b[1], box_bot + base_t - eps]) cylinder(d = insert_d, h = insert_h + 0.5);
        // pocket over the Pico
        at_pcb(pico_xy) translate([-pico_size[1]/2 - 1, -pico_size[0]/2 - 1, box_top - top_t - 1])
            cube([pico_size[1] + 2, pico_size[0] + 2, top_t - top_skin + 1]);
        // pogo connector
        at_pcb(pogo_xy) translate([0, 0, box_top - top_t - 1]) {
            cylinder(d = pogo_d, h = top_t + 2);
            translate([0, 0, top_t + 1 - pogo_ch]) cylinder(d1 = pogo_d, d2 = pogo_d + 2*pogo_ch + 2*eps, h = pogo_ch + eps);
        }
        // cable and plug, open at the bottom, lined up with the notch in the skirt
        translate([-1, ctrl_cable_dy - ctrl_cable_w/2, box_bot]) cube([wall + 2, ctrl_cable_w, ctrl_cable_h]);
        // mounting screws into the border
        for (y = ctrl_screw_ys) translate([-1, y, ctrl_screw_z]) rotate([0, 90, 0]) cylinder(d = 3.4, h = wall + 2);
        // micro-USB through the end wall at the PCB's x = 0 end
        translate([bx([0, pico_xy[1]])[0], -out_l/2 - 1, pcb_top + usb_z]) rotate([-90, 0, 0]) {
            linear_extrude(wall + 2) offset(r = 1) offset(delta = -1) square(usb_hole, center = true);
            linear_extrude(usb_relief[2] + 1) offset(r = 1) offset(delta = -1) square([usb_relief[0], usb_relief[1]], center = true);
        }
    }
}

module base(){
    sh = pcb_top - pcb_t - (box_bot + base_t);   // standoff height
    difference(){
        union(){
            translate([0, -out_l/2, box_bot]) cube([out_w, out_l, base_t]);
            for (h = pcb_holes) at_pcb(h) translate([0, 0, box_bot + base_t - eps]) cylinder(d = post_d, h = sh + eps);
        }
        for (h = pcb_holes) at_pcb(h) translate([0, 0, box_bot - 1]) cylinder(d = 3.4, h = base_t + sh + 2);
        for (p = concat([for (h = pcb_holes) bx(h)], strip_bosses)) translate([p[0], p[1], box_bot - eps]) {
            cylinder(d = 3.4, h = base_t + 2);
            cylinder(d1 = 6.4, d2 = 3.4, h = 1.5);  // countersink
        }
    }
}

// the PCB and its parts, for the assembly preview only
module carrier_ghost(){
    translate([pcb_x0, -pcb_l/2, pcb_top - pcb_t]) cube([pcb_w, pcb_l, pcb_t]);
    at_pcb(pico_xy) translate([-pico_size[1]/2, -pico_size[0]/2, pcb_top]) cube([pico_size[1], pico_size[0], 1]);
    at_pcb(pogo_xy) cylinder(d = 8, h = 5);
    at_pcb([jst_x, pcb_w]) translate([-6, -10, pcb_top - pcb_t - jst_depth]) cube([9, 20, jst_depth]);
}

module controller_box(){ shell(); base(); }

// ================= output =================
if (part == "shell")      color(dark_colour) translate([0, 0, box_top]) rotate([180, 0, 0]) shell();
else if (part == "base")  color(dark_colour) translate([0, 0, -box_bot]) base();
