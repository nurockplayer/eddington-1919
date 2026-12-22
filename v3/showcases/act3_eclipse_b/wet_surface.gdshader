shader_type spatial;

#include "eclipse_light.gdshaderinc"

uniform sampler2D wood_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_roughness : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 sun_direction;
uniform float totality;
uniform float diamond;
uniform float metal = 0.0;
varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = world_point.xz;
	float puddle = smoothstep(0.42, 0.62, noise2(q * vec2(1.45, 2.8)) + 0.16 * noise2(q * 8.5));
	vec2 tile = q * 19.0;
	vec2 cell = floor(tile);
	float cycle = fract(TIME * (1.4 + hash21(cell)) + hash21(cell + 31.0));
	vec2 drop = fract(tile) - vec2(0.23 + 0.51 * hash21(cell + 8.0), 0.21 + 0.55 * hash21(cell + 19.0));
	float ring = exp(-abs(length(drop) - cycle * 0.40) * 38.0) * (1.0 - cycle);
	vec2 ripple = drop * ring * mix(0.17, 0.34, puddle);
	vec3 grain = texture(wood_normal, UV).rgb;
	NORMAL_MAP = vec3(grain.xy + ripple * (1.0 + metal), grain.z);
	NORMAL_MAP_DEPTH = mix(0.68, 0.34, puddle);
	ALBEDO = texture(wood_color, UV).rgb * mix(0.78, 0.51, puddle * (1.0 - metal));
	ROUGHNESS = mix(texture(surface_roughness, UV).g, 0.12, puddle) + ring * 0.085;
	METALLIC = metal;
	SPECULAR = 0.64;

	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_point);
	vec3 reflected = reflect(-view, normalize(normal + vec3(ripple.x, 0.0, ripple.y)));
	float fresnel = pow(1.0 - max(0.0, dot(view, normal)), 4.0);
	float alignment = max(0.0, dot(reflected, sun_direction));
	vec3 light = horizon_light(reflected, sun_direction, totality);
	light += vec3(0.74, 0.82, 0.97) * pow(alignment, 97.0) * (0.47 + totality * 0.85);
	light += vec3(1.0, 0.67, 0.35) * pow(alignment, 190.0) * diamond * 2.4;
	EMISSION = light * (0.07 + 0.45 * fresnel) * (0.27 + puddle * 0.64 + metal * 0.22);
}
