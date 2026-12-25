shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/scene_place.gdshaderinc"
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec2 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + founders_origin;
}

void fragment() {
	vec2 field = world_point * vec2(.23, .29);
	vec4 pigment = texture(dirt, field);
	float verge = abs(UV.x * 2.0 - 1.0);
	float scuff = sin(dot(world_point, vec2(.81,.43))) * sin(dot(world_point,vec2(-.37,.96)));
	float edges = smoothstep(.54,.99,verge + .11 * scuff + .14 * (pigment.a - .5));
	ALBEDO = mix(vec3(.39,.30,.21),pigment.rgb,.68) * (.83 + .19 * pigment.a);
	ALPHA = 1.0 - edges;
	ROUGHNESS = .97;
	SPECULAR = .11;
}
