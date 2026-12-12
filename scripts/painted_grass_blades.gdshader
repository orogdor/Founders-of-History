shader_type spatial;
render_mode diffuse_burley;
#include "res://scripts/founders_wind.gdshaderinc"

global uniform float founders_autumn;
global uniform float founders_rain;
global uniform float founders_snow;
varying float tip_tone;
varying float sheen;
varying vec3 stem_tint;

void vertex() {
	float distance_to_grass = length((VIEW_MATRIX * MODEL_MATRIX[3]).xyz);
	float detail = 1.0 - smoothstep(38.0, 98.0, distance_to_grass);
	tip_tone = smoothstep(0.0, 0.30, VERTEX.y) * detail;
	stem_tint = mix(COLOR.rgb * vec3(0.79, 0.86, 0.76), COLOR.rgb, detail);
	// At strategy height the meadow texture carries the grass, without
	// many individually lit blades thinner than a pixel.
	// Puhanguline laine painutab rohtu rohkem ja selle hari helgib (lehe alumine pool paistab).
	vec2 root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float wave = gust_wave(root) * detail;
	sheen = wave * tip_tone;
	VERTEX += local_wind(MODEL_MATRIX,wind_at(MODEL_MATRIX[3].xz))*tip_tone*tip_tone*(0.20+0.34*wave);
	VERTEX *= detail;
}

void fragment() {
	ALBEDO = stem_tint * mix(vec3(1.0), vec3(1.16, 0.85, 0.62), founders_autumn) * mix(0.72, 1.02, tip_tone);
	ALBEDO *= mix(vec3(1.0), vec3(1.20, 1.18, 1.02), sheen * 0.85);
	ALBEDO *= 1.0 - 0.22 * founders_rain;
	ALBEDO = mix(ALBEDO, vec3(0.61, 0.70, 0.78), founders_snow * (0.46 + tip_tone * 0.44));
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.78));
	SPECULAR = mix(0.14, 0.34, founders_rain);
	ROUGHNESS = mix(0.97, 0.55, founders_rain);
}
