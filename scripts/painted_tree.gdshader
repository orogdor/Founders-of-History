shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_height : filter_linear_mipmap, repeat_disable;
uniform bool has_leaf_height = false;
uniform sampler2D bark_color : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 foliage_tint : source_color;
uniform vec4 bark_tint : source_color;
varying flat float paint_variant;

void vertex() {
	vec3 anchor=MODEL_MATRIX[3].xyz;
	float distance_to_tree=length((VIEW_MATRIX*vec4(anchor,1.0)).xyz);
	float flexibility=smoothstep(0.65,3.8,VERTEX.y);
	float close_detail=1.0-smoothstep(42.0,142.0,distance_to_tree);
	VERTEX+=local_wind(MODEL_MATRIX,wind_at(anchor.xz))*flexibility*(0.035+0.18*close_detail);
	paint_variant = painted_region_variant(floor(MODEL_MATRIX[3].xz * 12.0));
}

void fragment() {
	if (COLOR.a > 0.5) {
		vec4 leaf = texture(leaves, UV);
		// Retain the small gaps between leaves when the canopy occupies only a few pixels.
		if (leaf.a < 0.26) { discard; }
		float lightness = dot(leaf.rgb, vec3(0.25, 0.65, 0.10));
		ALBEDO = mix(foliage_tint.rgb, leaf.rgb, 0.33) * (0.67 + 0.64 * lightness) * mix(0.73, 1.0, COLOR.r);
		vec3 facing = FRONT_FACING ? NORMAL : -NORMAL;
		float detail = 1.0 - smoothstep(13.0,45.0,length(VERTEX));
		float surface_height = has_leaf_height && detail > 0.0 ? texture(leaf_height,UV).r : lightness;
		NORMAL = painted_relief(VERTEX,facing,surface_height,0.012 * detail);
		BACKLIGHT = foliage_tint.rgb * 0.18;
	} else {
		vec4 bark = painted_atlas_sample(bark_color, UV, paint_variant);
		float grain = dot(bark.rgb, vec3(0.30, 0.59, 0.11));
		ALBEDO = bark_tint.rgb * mix(0.65, 1.30, smoothstep(0.07, 0.43, grain));
		NORMAL = painted_relief(VERTEX, NORMAL, bark.a, 0.012);
	}
	ROUGHNESS = 0.93;
	SPECULAR = 0.16;
}
