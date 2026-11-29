shader_type canvas_item;
uniform vec4 accent : source_color = vec4(0.0, 0.9, 1.0, 1.0);
void fragment() {
    vec2 p = abs(UV - vec2(0.5)) * 2.0;
    float edge = max(p.x, p.y);
    float glow = pow(edge, 7.0) * (0.32 + 0.12 * sin(TIME * 2.2));
    float border = smoothstep(0.97, 0.99, edge);
    COLOR = vec4(accent.rgb, glow + border * 0.5);
}
