shader_type canvas_item;
#include "res://ui/color_assist.gdshaderinc"
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform int mode = 0;
uniform bool crt_enabled = true;
void fragment() {
    vec4 source = texture(screen_texture, SCREEN_UV);
    vec3 color = color_assist(source.rgb, mode);
    if (crt_enabled) {
        color *= 1.0 - 0.018 * (0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159));
        color *= 1.0 - 0.12 * pow(length((SCREEN_UV - 0.5) * 1.3), 1.7);
    }
    COLOR = vec4(color, source.a);
}
