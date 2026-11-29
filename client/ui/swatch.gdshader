shader_type canvas_item;
#include "res://ui/color_assist.gdshaderinc"
uniform int mode = 0;
void fragment() {
    COLOR.rgb = color_assist(COLOR.rgb, mode);
}
