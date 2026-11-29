shader_type canvas_item;

// Captures the entire screen behind the ColorRect
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float glitch_intensity : hint_range(0.0, 1.0) = 0.0;

// Generates pseudo-random noise
float rand(vec2 co){
    return fract(sin(dot(co.xy ,vec2(12.9898,78.233))) * 43758.5453);
}

void fragment() {
    vec2 uv = SCREEN_UV;
    
    // Calculates a jagged, horizontal screen tear
    float shake = (rand(vec2(TIME, uv.y)) - 0.5) * 0.05 * glitch_intensity;
    
    // Splits the RGB channels for chromatic aberration
    float r = texture(SCREEN_TEXTURE, uv + vec2(shake + (0.01 * glitch_intensity), 0.0)).r;
    float g = texture(SCREEN_TEXTURE, uv + vec2(shake, 0.0)).g;
    float b = texture(SCREEN_TEXTURE, uv + vec2(shake - (0.01 * glitch_intensity), 0.0)).b;
    
    COLOR = vec4(r, g, b, 1.0);
}