shader_type canvas_item;

// Captures the entire screen behind the ColorRect
uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform bool crt_enabled = true;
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
    
    float scanline = crt_enabled ? 1.0 - 0.025 * (0.5 + 0.5 * sin(FRAGCOORD.y * 3.14159)) : 1.0;
    float vignette = 1.0 - 0.22 * pow(length((uv - 0.5) * 1.3), 1.7);
    COLOR = vec4(vec3(r, g, b) * scanline * vignette, 1.0);
}