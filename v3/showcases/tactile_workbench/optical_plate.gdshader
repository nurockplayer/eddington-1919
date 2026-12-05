shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float focus : hint_range(0.0, 1.0) = 0.34;

const vec3 STARS[15] = {
    vec3(-0.02, -0.64, 0.85), vec3(-0.22, -0.42, 0.79),
    vec3(-0.41, -0.20, 0.71), vec3(-0.58, 0.09, 0.65),
    vec3(-0.67, 0.36, 0.53), vec3(0.17, -0.43, 0.92),
    vec3(0.29, -0.18, 0.69), vec3(0.49, 0.08, 0.61),
    vec3(0.65, 0.39, 0.73), vec3(-0.11, 0.12, 0.44),
    vec3(-0.26, 0.42, 0.32), vec3(0.30, 0.41, 0.41),
    vec3(0.32, -0.63, 0.37), vec3(0.69, -0.32, 0.33),
    vec3(-0.65, -0.48, 0.38)
};

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    float r = length(p);
    if (r > 1.0) {
        discard;
    }
    float sharpness = smoothstep(0.29, 0.96, focus);
    float spread = mix(0.092, 0.0085, sharpness);
    vec3 ink = vec3(0.005, 0.022, 0.036);
    vec3 silver = vec3(0.63, 0.87, 1.0);
    vec2 grid_uv = p * 7.0;
    float engraving = max(1.0 - smoothstep(0.005, 0.032, abs(fract(grid_uv.x + 0.5) - 0.5)),
                          1.0 - smoothstep(0.005, 0.032, abs(fract(grid_uv.y + 0.5) - 0.5)));
    ink += silver * engraving * 0.038 * (0.5 + sharpness * 0.5);
    ink += vec3(0.022, 0.08, 0.125) * (1.0 - smoothstep(0.1, 1.0, r));
    float rings = max(1.0 - smoothstep(0.002, 0.009, abs(r - 0.82)),
                      1.0 - smoothstep(0.001, 0.006, abs(r - 0.93)));
    ink += silver * 0.105 * rings;
    for (int i = 0; i < 15; i++) {
        vec3 star = STARS[i];
        vec2 offset = p - star.xy;
        float s = spread * (0.55 + star.z * 0.55);
        float distance_to_star = length(offset);
        float core = exp(-pow(distance_to_star / s, 2.0));
        float bokeh = exp(-pow((distance_to_star - s * 0.82) / (s * 0.21), 2.0));
        float glint = exp(-abs(offset.x * offset.y) * 32000.0) * exp(-distance_to_star * 49.0);
        vec3 tint = i == 8 ? vec3(1.0, 0.65, 0.30) : silver;
        ink += tint * star.z * (core * mix(0.32, 1.35, sharpness)
                + bokeh * (1.0 - sharpness) * 0.22 + glint * sharpness * 0.33);
    }
    vec2 speckle = p * 66.0;
    float seed = hash(floor(speckle));
    float pinprick = 1.0 - smoothstep(0.06, mix(0.28, 0.12, sharpness), length(fract(speckle) - 0.5));
    ink += silver * pinprick * step(0.94, seed) * mix(0.035, 0.29, sharpness);
    float fringe = exp(-abs(p.x + 0.42 * p.y + 0.55) * 32.0);
    ALBEDO = ink + vec3(0.11, 0.28, 0.36) * fringe * 0.13;
}
