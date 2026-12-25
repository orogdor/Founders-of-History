shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"
global uniform float founders_autumn;
global uniform float founders_rain;
global uniform float founders_snow;
// Grass around the camera. COLOR.a is the way up a blade, the rest its tint.
uniform float reach = 42.0;
// Broad tufts stand back where the fine blades of the near field take over.
uniform float hand_over = 0.0;
varying float tip;
varying float sheen;
varying vec3 tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float metres = length((VIEW_MATRIX * vec4(root, 1.0)).xyz);
	// Tufts sink into the painted turf before the edge of the field.
	float roll = plant_roll(root.xz);
	float stand = 1.0 - smoothstep(reach * (0.52 + 0.30 * roll), reach * (0.70 + 0.30 * roll), metres);
	stand *= mix(1.0, smoothstep(hand_over * (0.45 + 0.4 * roll), hand_over * (0.8 + 0.4 * roll), metres), step(0.01, hand_over));
	tip = COLOR.a;
	vec2 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float wave = gust_wave(spot);
	sheen = wave * tip;
	tint = COLOR.rgb;
	VERTEX += local_wind(MODEL_MATRIX, wind_at(spot)) * tip * tip * (0.05 + 0.13 * wave) * (0.4 + VERTEX.y * 2.0);
	VERTEX *= stand;
	VERTEX.y *= 1.0 - 0.45 * founders_snow;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.74));
}

void fragment() {
	vec3 paint = tint * mix(vec3(1.0), vec3(1.08, 0.93, 0.70), founders_autumn);
	paint *= mix(0.70, 1.12, smoothstep(0.0, 0.75, tip));
	paint = mix(paint, paint * vec3(1.10, 1.08, 0.92), tip * tip * 0.5);
	paint *= 1.0 + 0.24 * sheen;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Without light that bounces off the ground the blades would stand black in the turf.
	paint *= mix(vec3(1.64, 1.52, 1.32), vec3(1.0), smoothstep(0.22, 0.55, max(paint.r, max(paint.g, paint.b))));
#endif
	paint *= 1.0 - 0.22 * founders_rain;
	ALBEDO = mix(paint, vec3(0.70, 0.77, 0.84), founders_snow * (0.35 + tip * 0.5));
	vec3 facing = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(facing, up, 0.72));
	BACKLIGHT = paint * 0.18 * tip;
	AO = mix(0.70, 1.0, smoothstep(0.0, 0.6, tip));
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = mix(0.86, 0.48, founders_rain);
	SPECULAR = 0.18;
}
