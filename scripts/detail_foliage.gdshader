shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D cutout_leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool has_detail_height = false;
uniform sampler2D leaf_height : filter_linear_mipmap, repeat_disable;
uniform sampler2D leaf_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 species_tint : source_color = vec4(1.0);
uniform float cutoff = 0.36;
global uniform float founders_rain;
global uniform float founders_snow;
varying vec3 branch_position;
varying float tree_tone;

void vertex() {
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float distance_to_tree=length((VIEW_MATRIX*vec4(anchor,1.0)).xyz);
	float flexibility=smoothstep(0.65,3.8,VERTEX.y);
	float close_detail=1.0-smoothstep(42.0,142.0,distance_to_tree);
	float wave=gust_wave(anchor.xz)*close_detail;
	VERTEX+=local_wind(MODEL_MATRIX,wind_at(anchor.xz))*flexibility*(0.035+0.18*close_detail+0.10*wave);
	branch_position = VERTEX;
	vec2 root = MODEL_MATRIX[3].xz;
	tree_tone = fract(sin(dot(root, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 leaves = texture(cutout_leaves, UV);
	ALPHA = leaves.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec2 canopy = vec2(branch_position.x + branch_position.z * 0.48, branch_position.y);
	vec4 pigment = texture(leaf_paint, canopy * 0.37);
	float grading = 0.79 + 0.24 * pigment.a;
	vec3 colour = mix(leaves.rgb, leaves.rgb * vec3(0.96, 0.94, 0.70) + pigment.rgb * 0.15, 0.48);
	float light = dot(colour, vec3(0.26,0.61,0.13));
	vec3 leaf_tone = mix(vec3(0.8, 0.9, 0.99), vec3(1.04, 0.93, 0.80), smoothstep(0.07, 0.52, light));
	vec3 tree_grade = mix(vec3(0.90, 0.93, 1.04), vec3(1.09, 1.04, 0.89), tree_tone);
	ALBEDO = mix(vec3(light), colour, 0.67) * grading * species_tint.rgb * leaf_tone * tree_grade;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 normal = normalize(mix(NORMAL, up, 0.38));
	float near_detail = 1.0 - smoothstep(13.0, 40.0, length(VERTEX));
	float relief = has_detail_height ? texture(leaf_height, UV).r : pigment.a;
	NORMAL = painted_relief(VERTEX, normal, relief, near_detail * 0.014);
	// Märjad lehed on tumedamad ja läikivamad.
	ALBEDO *= 1.0 - 0.16 * founders_rain;
	float frost = smoothstep(0.1, 0.87, dot(up, normal) + (relief - 0.5) * 0.45);
	ALBEDO = mix(ALBEDO, vec3(0.69, 0.76, 0.84) * grading, founders_snow * frost * 0.82);
	BACKLIGHT = ALBEDO * 0.09;
	ROUGHNESS = mix(0.87, 0.5, founders_rain);
	SPECULAR = mix(0.18, 0.34, founders_rain);
}
