shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D leaf_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D bark_color : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 tree_position;
varying vec3 tree_facing;
varying flat float paint_variant;

void vertex() {
	tree_position = VERTEX;
	tree_facing = NORMAL;
	paint_variant = painted_region_variant(floor(MODEL_MATRIX[3].xz * 12.0));
}

void fragment() {
	vec3 facing = abs(tree_facing);
	vec2 side = vec2(facing.x > facing.z ? tree_position.z : tree_position.x, tree_position.y);
	if (COLOR.a > 0.5) {
		vec2 planar = mix(side,tree_position.xz,smoothstep(0.37,0.82,facing.y));
		vec4 leaves = painted_atlas_sample(leaf_color, planar * 0.36, paint_variant);
		float brush = dot(leaves.rgb, vec3(0.27, 0.65, 0.08));
		float foliage = smoothstep(0.055,0.25,brush);
		ALBEDO = mix(COLOR.rgb, leaves.rgb, 0.15) * mix(vec3(0.67,0.84,0.86),vec3(1.28,1.15,0.97),foliage);
		NORMAL = painted_relief(VERTEX,NORMAL,leaves.a,0.025);
		ROUGHNESS = 0.92;
		SPECULAR = 0.22;
	} else {
		vec4 bark = painted_atlas_sample(bark_color, vec2(UV.x * 2.0, -UV.y * 0.18), paint_variant);
		float brush = dot(bark.rgb, vec3(0.30, 0.59, 0.11));
		float ridges = smoothstep(0.07, 0.43, brush);
		ALBEDO = COLOR.rgb * mix(vec3(0.71,0.73,0.76),vec3(1.30,1.19,1.06),ridges);
		NORMAL = painted_relief(VERTEX,NORMAL,bark.a,0.017);
		ROUGHNESS = 0.91;
		SPECULAR = 0.18;
	}
}
