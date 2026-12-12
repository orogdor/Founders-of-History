shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"

global uniform float founders_snow;
global uniform float founders_rain;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_height : filter_linear_mipmap, repeat_disable;
uniform bool has_leaf_height = false;
uniform sampler2D bark_color : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 foliage_tint : source_color;
uniform vec4 bark_tint : source_color;
varying flat float paint_variant;
varying vec3 tree_space;
varying float compass_light;

void vertex() {
	vec3 anchor=MODEL_MATRIX[3].xyz;
	tree_space=VERTEX;
	// All trunk LODs have buried feet; short, asymmetrical roots are baked in near LOD.
	compass_light=.5+.5*dot(normalize((MODEL_NORMAL_MATRIX*NORMAL).xz+vec2(.0001)),vec2(-.76,.65));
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
		float up = (INV_VIEW_MATRIX * vec4(facing, 0.0)).y;
		float frost = smoothstep(0.05, 0.85, up + (surface_height - 0.5) * 0.45);
		ALBEDO *= 1.0 - founders_rain * 0.16;
		ALBEDO = mix(ALBEDO, vec3(0.68, 0.76, 0.85), founders_snow * frost * 0.78);
		NORMAL = painted_relief(VERTEX,facing,surface_height,0.012 * detail);
		// Thin leaves transmit some light when backlit, not on all faces equally.
		BACKLIGHT = foliage_tint.rgb * mix(0.06, 0.16, smoothstep(0.12, 0.67, lightness));
		ROUGHNESS = 0.88;
		SPECULAR = 0.13;
	} else {
		// Keep a readable, finer vertical grain in first person. Use the existing
		// authored bark UV seam and one atlas tap rather than triplanar textures.
		vec4 bark = painted_atlas_sample(bark_color, UV*vec2(1.70,1.22), paint_variant);
		float grain = dot(bark.rgb, vec3(0.30, 0.59, 0.11));
		float trough = smoothstep(.055,.41,grain);
		vec3 wood = bark_tint.rgb * mix(.59,1.30,trough);
		float foot = 1.0-smoothstep(-.10,1.14,tree_space.y);
		float moss = (1.0-smoothstep(.12,1.34+.42*compass_light+.36*bark.a,tree_space.y))
			* smoothstep(.21,.76,bark.a*.67+compass_light*.43);
		ALBEDO=mix(wood,vec3(.118,.132,.066)*(.62+.66*trough),moss*.46)*mix(1.0,.82,foot);
		float close_bark = 1.0-smoothstep(20.0,66.0,length(VERTEX));
		NORMAL = painted_relief(VERTEX, NORMAL, bark.a, .019*close_bark);
		AO = 1.0 - (1.0 - smoothstep(0.18, 0.67, bark.a)) * 0.15 * close_bark;
		ROUGHNESS = 0.97;
		SPECULAR = 0.10;
	}
}
