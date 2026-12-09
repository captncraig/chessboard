// Preview only: the frame and the border put together, as they sit on the table.
// explode lifts the border off the frame and pulls the controller box away from the border;
// section cuts the model away to show the frame/border joint.

use <frame.scad>
use <border.scad>
use <controller.scad>
include <params.scad>

explode = 0;      // [0:1:40]
section = false;  // cut the board open through the bosses on the a-file

module cutaway() if (section) difference(){
    children();
    translate([-1, -1, -50]) cube([border_w + boss_along + 1, board_size + 2, 100]);
} else children();

cutaway() color(dark_colour) frame();
cutaway() translate([0, 0, explode]) color("dimgray") border();
at_ctrl() translate([explode, 0, 0]) {
    color("dimgray") shell();
    color("gray") translate([0, 0, -explode]) base();
    color("green") carrier_ghost();
}
