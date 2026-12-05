shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

void fragment() {
	vec2 pigment_uv = UV * 0.46 + vec2(local_point.x + local_point.z * 0.37, local_point.y) * 0.28;
	vec4 leaf = texture(leaves, pigment_uv);
	float vein = 1.0 - smoothstep(0.015, 0.085, abs(UV.x - 0.5));
	float deep = 0.70 + COLOR.r * 0.31;
	ALBEDO = leaf.rgb * vec3(1.10, 1.03, 0.84) * (deep + vein * 0.12);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = painted_relief(VERTEX, normalize(mix(NORMAL, up, 0.72)), leaf.a, 0.012 * (1.0 - smoothstep(12.0, 38.0, length(VERTEX))));
	BACKLIGHT = ALBEDO * 0.12;
	ROUGHNESS = 0.91;
	SPECULAR = 0.15;
}
