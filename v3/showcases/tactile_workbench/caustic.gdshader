shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

uniform float detent : hint_range(0.0, 1.0);

void fragment() {
    vec2 p = UV * 2.0 - 1.0;
    p.x += 0.40;
    p.y *= 1.65;
    float radius = length(p);
    float angle = atan(p.y, p.x);
    float warp = sin(angle * 3.0) * 0.047 + sin(angle * 7.0) * 0.018;
    float inner = exp(-abs(radius - warp - 0.85 - detent * 0.13) * 63.0);
    float outer = exp(-abs(radius + warp - 1.04 - detent * 0.10) * 90.0);
    float edge = smoothstep(0.0, 0.56, UV.x) * (1.0 - smoothstep(0.78, 1.0, UV.x));
    float taper = 1.0 - smoothstep(0.43, 1.0, abs(angle));
    ALBEDO = mix(vec3(0.74, 0.24, 0.047), vec3(1.0, 0.67, 0.22), inner) * 0.9;
    ALPHA = (inner * 0.52 + outer * 0.31) * edge * taper;
}
