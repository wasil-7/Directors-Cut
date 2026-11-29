shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform int mode = 0;
void fragment() {
    vec4 source = texture(screen_texture, SCREEN_UV);
    vec3 c = source.rgb;
    vec3 simulated = c;
    if (mode == 1) simulated = vec3(dot(c, vec3(0.567,0.433,0.0)), dot(c, vec3(0.558,0.442,0.0)), dot(c, vec3(0.0,0.242,0.758)));
    if (mode == 2) simulated = vec3(dot(c, vec3(0.625,0.375,0.0)), dot(c, vec3(0.7,0.3,0.0)), dot(c, vec3(0.0,0.3,0.7)));
    if (mode == 3) simulated = vec3(dot(c, vec3(0.95,0.05,0.0)), dot(c, vec3(0.0,0.433,0.567)), dot(c, vec3(0.0,0.475,0.525)));
    vec3 error = c - simulated;
    if (mode == 1 || mode == 2) c += vec3(0.0, 0.7 * error.r + error.g, 0.7 * error.r + error.b);
    if (mode == 3) c += vec3(0.7 * error.b + error.r, 0.7 * error.b + error.g, 0.0);
    COLOR = vec4(clamp(c, vec3(0.0), vec3(1.0)), source.a);
}
