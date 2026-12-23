shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"

global uniform float founders_snow;
global uniform float founders_rain;
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Normal in red and green, light passing through in blue, height in alpha.
uniform sampler2D leaf_shape : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark_color : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 foliage_tint : source_color;
uniform vec4 bark_tint : source_color;
// The strategic map draws fewer, larger trees from afar; 1 everywhere else.
uniform float map_growth = 1.0;
varying flat float paint_variant;
varying vec3 tree_space;
varying float compass_light;

void vertex() {
	vec3 anchor=MODEL_MATRIX[3].xyz;
	tree_space=VERTEX;
	VERTEX*=map_growth;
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
		vec4 shape = texture(leaf_shape, UV);
		// Retain the small gaps between leaves when the canopy occupies only a few pixels.
		float metres = length(VERTEX);
		if (leaf.a < mix(0.46, 0.22, smoothstep(8.0, 70.0, metres))) { discard; }
		float lightness = dot(leaf.rgb, vec3(0.25, 0.65, 0.10));
		// Near the camera every leaf keeps its own green; from the town view the
		// crown returns to the species tint that the map uses.
		float own = mix(0.42, 0.80, 1.0 - smoothstep(18.0, 90.0, metres));
		vec3 species = foliage_tint.rgb * (0.24 + 1.6 * lightness);
		ALBEDO = mix(species, leaf.rgb * vec3(0.84, 0.78, 0.70), own) * mix(0.62, 1.04, COLOR.r);
		// Far crowns carry the green of their species, not single dry leaves.
		ALBEDO = mix(ALBEDO, foliage_tint.rgb * vec3(0.62, 0.92, 0.58) * (0.42 + 1.15 * lightness) * mix(0.70, 1.12, COLOR.r), clamp((map_growth - 1.0) * 1.1, 0.0, 0.72));
		vec3 facing = FRONT_FACING ? NORMAL : -NORMAL;
		float detail = 1.0 - smoothstep(16.0, 60.0, metres);
		float surface_height = shape.a;
		// The twig map leans along the card: right on U, up against V.
		vec3 along = dFdx(VERTEX) * dFdy(UV.y) - dFdy(VERTEX) * dFdx(UV.y);
		vec3 rise = dFdx(VERTEX) * dFdy(UV.x) - dFdy(VERTEX) * dFdx(UV.x);
		float turn = sign(dFdx(UV.x) * dFdy(UV.y) - dFdy(UV.x) * dFdx(UV.y));
		vec2 lean = (shape.rg * 2.0 - 1.0) * detail;
		if (dot(along, along) > 1e-16 && dot(rise, rise) > 1e-16) {
			facing = normalize(facing + normalize(along) * turn * lean.x * 0.9 + normalize(rise) * turn * lean.y * 0.9);
		}
		float up = (INV_VIEW_MATRIX * vec4(facing, 0.0)).y;
		float frost = smoothstep(0.05, 0.85, up + (surface_height - 0.5) * 0.45);
		ALBEDO *= 1.0 - founders_rain * 0.16;
		ALBEDO = mix(ALBEDO, vec3(0.68, 0.76, 0.85), founders_snow * frost * 0.78);
		NORMAL = facing;
		// Thin leaves transmit some light when backlit, not on all faces equally.
		BACKLIGHT = ALBEDO * vec3(0.95, 1.0, 0.45) * mix(0.04, 0.20, shape.b);
		ROUGHNESS = mix(0.74, 0.46, founders_rain);
		SPECULAR = 0.16;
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
