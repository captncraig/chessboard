// Controller box: holds the Pico 2 W carrier PCB on the outside of the border, on the a-file
// side, centred on the a4/a5 line. Two parts:
//   shell: top, walls and screw bosses. Printed upside down (top on the bed).
//   base:  floor plate with the PCB standoffs. Printed flat.
// The carrier PCB doesn't exist yet: its size, hole pattern and the Pico/USB/JST positions are
// parameters below, so the PCB can be drawn to fit (or these changed to match it).
//
// Fitting: the cable and JST plug go through the inner wall and the notch in the border's skirt.
// Two M3 screws from inside the box go through the inner wall into the inserts in the border:
// fit the shell first (its bottom is open), then the base with the PCB on it.
// The base is held by four M3 screws from below into inserts in the shell's corner bosses.

include <params.scad>

part = "shell"; // [shell, base]

/* [Carrier PCB] */
pcb_l      = 70;               // along the board edge
pcb_w      = 30;               // away from the board
pcb_t      = 1.6;
pcb_hole_d = 2.2;              // pilot holes in the standoffs for M2.5 self-tapping screws
pcb_hole_inset = 3.5;          // hole centres from the PCB edges
standoff_h = 4;                // PCB underside above the base
standoff_d = 6;

/* [Pico on the carrier] */
pico_l     = 51;
pico_w     = 21;
pico_z     = 2.5;              // Pico underside above the carrier top (soldered on pin headers)
pico_dx    = 9.5;              // Pico centre from the carrier centre, along y (USB end flush with the PCB)
usb_w      = 12;               // opening for a micro-USB plug, centred on the Pico's short edge
usb_h      = 8;

/* [JST on the carrier] */
// side-entry JST-PH 8 on the board-facing edge, pointing at the board
jst_dx     = 0;                // centre along the edge, from the carrier centre

/* [Side piece connector] */
// round hole in the top for the side piece's connector, same size and chamfer as the caps
slot_d     = 8.3;
slot_ch    = 0.3;
slot_dy    = -25;              // along the edge, from the box centre (clear of the Pico by default)
slot_dx    = 0;                // across, from the carrier centre

/* [Box] */
wall       = 2;
clear      = 1;                // round the PCB
jst_room   = 12;               // between the PCB and the inner wall, for the plug and cable bend
corner_d   = 8;                // base screw bosses
box_screw_head_d = 6;          // M3 pan head, for the counterbores in the inner wall

/* [Hidden] */
$fn = 40;
box_top = wall_h + face_t;                     // flush with the border top
box_bot = -rim_h;                              // on the table
box_h   = box_top - box_bot;
in_l    = pcb_l + 2*clear;
in_w    = jst_room + pcb_w + clear;
out_l   = in_l + 2*wall;
out_w   = in_w + 2*wall;
base_t  = wall;
pcb_x0  = wall + jst_room;                     // PCB board-facing edge, from the board edge
pcb_z0  = box_bot + base_t + standoff_h;       // PCB underside
boss_in = corner_d/2 - 1;                     // corner bosses sink 1 mm into the walls
usb_z   = pcb_z0 + pcb_t + pico_z + 1 + 1.5;   // micro-USB centre: Pico top + half the plug

assert(in_l/2 - 2*boss_in - 1 >= ctrl_screw_dy + box_screw_head_d/2, "mounting screw heads hit the corner bosses");
assert(ctrl_screw_dy - box_screw_head_d/2 >= ctrl_cable_w/2 + abs(jst_dx), "mounting screw heads over the cable hole");
assert(pcb_z0 + pcb_t + pico_z + 1 + 4 <= box_top - wall, "box too low for the Pico");
assert(abs(slot_dy) + slot_d/2 <= in_l/2 - 2*boss_in, "side piece hole runs into a corner boss");
assert(ctrl_cable_h <= pcb_z0 - box_bot + pcb_t + 4, "cable notch above the JST");

// local frame (see at_ctrl in params.scad): x outward from the board edge, y along it, z as the board
module corners() for (sx = [0, 1], sy = [-1, 1])
    translate([wall + boss_in + sx*(in_w - 2*boss_in), sy*(in_l/2 - boss_in), 0]) children();

module shell(){
    difference(){
        union(){
            difference(){
                translate([0, -out_l/2, box_bot + base_t]) cube([out_w, out_l, box_h - base_t]);
                translate([wall, -in_l/2, box_bot - 1]) cube([in_w, in_l, box_h + 1 - wall]);
            }
            corners() translate([0, 0, box_bot + base_t]) cylinder(d = corner_d, h = box_h - base_t);
        }
        // inserts for the base screws
        corners() translate([0, 0, box_bot + base_t - eps]) cylinder(d = insert_d, h = insert_h + 1);
        // cable and plug, lined up with the notch in the skirt
        translate([-1, -ctrl_cable_w/2 + jst_dx, box_bot]) cube([wall + 2, ctrl_cable_w, ctrl_cable_h]);
        // mounting screws into the border
        for (s = [-1, 1]) translate([-1, s*ctrl_screw_dy, ctrl_screw_z]) rotate([0, 90, 0])
            cylinder(d = 3.4, h = wall + 2);
        // side piece connector
        translate([pcb_x0 + pcb_w/2 + slot_dx, slot_dy, box_top - wall - 1]) {
            cylinder(d = slot_d, h = wall + 2);
            translate([0, 0, wall + 1 - slot_ch]) cylinder(d1 = slot_d, d2 = slot_d + 2*slot_ch + 2*eps, h = slot_ch + eps);
        }
        // micro-USB at the +y end
        translate([pcb_x0 + pcb_w/2, out_l/2 - wall - 1, usb_z]) rotate([-90, 0, 0])
            linear_extrude(wall + 2) offset(r = 1) offset(delta = -1) square([usb_w, usb_h], center = true);
    }
}

module base(){
    difference(){
        union(){
            translate([0, -out_l/2, box_bot]) cube([out_w, out_l, base_t]);
            for (sx = [0, 1], sy = [-1, 1])
                translate([pcb_x0 + pcb_hole_inset + sx*(pcb_w - 2*pcb_hole_inset),
                           sy*(pcb_l/2 - pcb_hole_inset), box_bot + base_t - eps])
                    cylinder(d = standoff_d, h = standoff_h + eps);
        }
        for (sx = [0, 1], sy = [-1, 1])
            translate([pcb_x0 + pcb_hole_inset + sx*(pcb_w - 2*pcb_hole_inset),
                       sy*(pcb_l/2 - pcb_hole_inset), box_bot + 0.6])
                cylinder(d = pcb_hole_d, h = base_t + standoff_h);
        corners() translate([0, 0, box_bot - 1]) cylinder(d = 3.4, h = base_t + 2);
        corners() translate([0, 0, box_bot - eps]) cylinder(d1 = 6.4, d2 = 3.4, h = 1.5);  // countersink
    }
}

// the PCB, Pico and plug, for the assembly preview only
module carrier_ghost(){
    translate([pcb_x0, -pcb_l/2, pcb_z0]) cube([pcb_w, pcb_l, pcb_t]);
    translate([pcb_x0 + pcb_w/2 - pico_w/2, pico_dx - pico_l/2, pcb_z0 + pcb_t + pico_z]) cube([pico_w, pico_l, 1]);
    translate([pcb_x0 - 6, jst_dx - 10, pcb_z0 + pcb_t]) cube([6, 20, 6]);
}

module controller_box(){ shell(); base(); }

// ================= output =================
if (part == "shell")      color(dark_colour) translate([0, 0, box_top]) rotate([180, 0, 0]) shell();
else if (part == "base")  color(dark_colour) translate([0, 0, -box_bot]) base();
