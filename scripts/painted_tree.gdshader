shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
// Trees, shrubs and herbs grown by tools/heritage/build_trees.py.
// COLOR: light that reaches the place, a random tone per twig, sway, 1 for leaves.

global uniform float founders_snow;
global uniform float founders_rain;
global uniform float founders_autumn;
// Four different twigs in one picture, growing up from the bottom of each quarter.
uniform sampler2D leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Normal in red and green, light passing through in blue, height in alpha.
uniform sampler2D leaf_shape : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Normal in red and green, roughness in blue, height in alpha.
uniform sampler2D bark_shape : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 foliage_tint : source_color;
// Two autumn colours; "turns" is 0 for evergreens.
uniform vec4 autumn_low : source_color = vec4(0.6, 0.4, 0.15, 1.0);
uniform vec4 autumn_high : source_color = vec4(0.8, 0.6, 0.2, 1.0);
uniform float turns = 0.0;
// Share of twigs that lose their leaves under snow.
uniform float sheds = 0.0;
uniform float moss = 0.5;
// The strategic map draws fewer, larger trees from afar; 1 everywhere else.
uniform float map_growth = 1.0;
uniform bool battle_cutaway = false;
uniform sampler2D battle_sight : hint_default_black, filter_linear, repeat_disable;
varying vec3 grown;
varying float compass;
varying float own;
varying float dress;

float shape_z(vec2 slope) {
	vec2 s = slope * 2.0 - 1.0;
	return sqrt(max(0.0, 1.0 - dot(s, s)));
}

void vertex() {
	vec3 anchor = MODEL_MATRIX[3].xyz;
	own = plant_roll(anchor.xz);
	grown = VERTEX;
	compass = 0.5 + 0.5 * dot(normalize((MODEL_NORMAL_MATRIX * NORMAL).xz + vec2(0.0001)), vec2(-0.76, 0.65));
	float leaf = step(0.5, COLOR.a);
	// A bare twig folds up into one point and costs no more than that.
	float lot = fract(COLOR.g * 7.31 + own);
	float bare = sheds * smoothstep(0.30, 0.92, founders_snow);
	VERTEX *= 1.0 - leaf * step(lot, bare);
	// Every twig turns in its own week.
	dress = turns * smoothstep(0.0, 0.34, founders_autumn * 1.30 - (0.55 * lot + 0.35 * own));
	VERTEX *= map_growth;
	vec2 wind = wind_at(anchor.xz);
	float metres = length((VIEW_MATRIX * vec4(anchor, 1.0)).xyz);
	float close = 1.0 - smoothstep(60.0, 170.0, metres);
	float phase = founders_wind.w * 1.9 + own * 6.28 + grown.x * 0.55 + grown.z * 0.47;
	float high = max(VERTEX.y, 0.0);
	vec3 push = local_wind(MODEL_MATRIX, wind);
	VERTEX += push * (high * high * 0.0011 + COLOR.b * close * (0.055 + 0.075 * sin(phase)));
	VERTEX.y += leaf * COLOR.b * close * length(wind) * 0.030 * sin(phase * 2.7 + grown.y * 3.1);
}

void fragment() {
	// Keep the trees behind the fighters and their normal shadows. Only a
	// battle's material overrides enable this foreground cutaway.
	if (battle_cutaway && !IN_SHADOW_PASS) {
		// Stagger the edge by twig, keeping it stable as the camera moves.
		vec2 fringe = fract(vec2(own, COLOR.g) * vec2(6.7, 4.3) + vec2(COLOR.g, own)) - 0.5;
		vec2 offset = fringe * (1.0 + COLOR.a * 2.4) / vec2(textureSize(battle_sight, 0));
		float behind = textureLod(battle_sight, SCREEN_UV + offset, 0.0).r + VERTEX.z;
		if (behind > 0.0) { discard; }
	}
	float metres = length(VERTEX);
	if (COLOR.a > 0.5) {
		vec4 leaf = texture(leaves, UV);
		vec4 shape = texture(leaf_shape, UV);
		// Averaged texels thin a crown out; the edge moves with the size of a texel.
		vec2 du = dFdx(UV) * 2048.0;
		vec2 dv = dFdy(UV) * 2048.0;
		float blur = clamp(0.5 * log2(max(max(dot(du, du), dot(dv, dv)), 1.0)) / 5.5, 0.0, 1.0);
		if (leaf.a < mix(0.50, 0.31, blur)) { discard; }
		float lightness = dot(leaf.rgb, vec3(0.25, 0.65, 0.10));
		// Trees of one kind differ, and so do the twigs of one tree.
		vec3 paint = leaf.rgb * mix(vec3(0.70, 0.78, 0.62), vec3(0.88, 0.86, 0.58), fract(own * 5.7)) * mix(0.84, 1.12, COLOR.g);
		vec3 species = foliage_tint.rgb * vec3(0.86, 0.92, 0.74) * (0.20 + 1.45 * lightness);
		paint = mix(paint, species, 0.22 + 0.30 * smoothstep(20.0, 120.0, metres));
		// Far crowns on the map carry the green of their species.
		float map = clamp((map_growth - 1.0) * 1.9, 0.0, 0.86);
		paint = mix(paint, foliage_tint.rgb * vec3(0.44, 0.80, 0.47) * (0.40 + 1.25 * lightness), map);
		vec3 fire = mix(autumn_low.rgb, autumn_high.rgb, fract(COLOR.g * 3.7 + own * 1.7)) * (0.35 + 3.4 * lightness);
		paint = mix(paint, min(fire, vec3(0.86)), dress * 0.92);
		float open = COLOR.r;
		ALBEDO = paint * mix(0.42, 1.0, open);
		vec3 facing = FRONT_FACING ? NORMAL : -NORMAL;
		vec3 side = normalize(TANGENT);
		vec3 along = normalize(cross(facing, side));
		vec2 lean = (shape.rg * 2.0 - 1.0) * (1.0 - smoothstep(14.0, 60.0, metres));
		facing = normalize(facing + side * lean.x * 0.75 + along * lean.y * 0.75);
		float up = (INV_VIEW_MATRIX * vec4(facing, 0.0)).y;
		float frost = smoothstep(0.05, 0.85, up + (shape.a - 0.5) * 0.45);
		ALBEDO *= 1.0 - founders_rain * 0.16;
		ALBEDO = mix(ALBEDO, vec3(0.68, 0.76, 0.85), founders_snow * frost * mix(0.45, 0.80, shape.a) * mix(0.55, 1.0, open));
		NORMAL = facing;
		// Thin leaves glow against the light, deep inside the crown hardly any does.
		BACKLIGHT = ALBEDO * vec3(0.95, 1.0, 0.42) * mix(0.05, 0.34, shape.b) * open * (1.0 - 0.75 * map);
		AO = mix(0.38, 1.0, open);
		AO_LIGHT_AFFECT = 0.35;
		ROUGHNESS = mix(0.72, 0.42, founders_rain);
		SPECULAR = 0.18;
	} else {
		vec4 skin = texture(bark, UV);
		vec4 shape = texture(bark_shape, UV);
		float close = 1.0 - smoothstep(18.0, 62.0, metres);
		vec3 side = normalize(TANGENT);
		vec3 along = normalize(cross(NORMAL, side));
		vec2 lean = (shape.rg * 2.0 - 1.0) * close;
		vec3 facing = normalize(NORMAL * max(shape_z(shape.rg), 0.35) + side * lean.x + along * lean.y);
		vec3 wood = skin.rgb * mix(0.92, 1.08, own);
		float foot = 1.0 - smoothstep(-0.05, 1.10, grown.y);
		// Moss climbs the damp side from the roots and fills the furrows last.
		float green = moss * (1.0 - smoothstep(0.10, 1.05 + 1.5 * compass, grown.y + (0.5 - shape.a) * 0.55)) * smoothstep(0.28, 0.72, compass + (shape.a - 0.5) * 0.7);
		wood = mix(wood, vec3(0.105, 0.135, 0.045) * (0.65 + 0.9 * shape.a), green * 0.80);
		wood *= mix(1.0, 0.72, foot * (0.55 + 0.45 * founders_rain));
		wood *= 1.0 - 0.25 * founders_rain * (1.0 - shape.a * 0.5);
		float up = (INV_VIEW_MATRIX * vec4(facing, 0.0)).y;
		wood = mix(wood, vec3(0.70, 0.77, 0.85), founders_snow * smoothstep(0.18, 0.62, up) * 0.88);
		ALBEDO = wood * mix(0.62, 1.0, COLOR.r);
		NORMAL = facing;
		AO = mix(0.45, 1.0, COLOR.r) * mix(1.0, 0.55 + 0.45 * shape.a, close);
		AO_LIGHT_AFFECT = 0.25;
		ROUGHNESS = mix(shape.b, shape.b * 0.72, founders_rain);
		SPECULAR = 0.12;
	}
}
