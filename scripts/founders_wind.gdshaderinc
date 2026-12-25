#include "res://scripts/scene_place.gdshaderinc"
global uniform vec4 founders_wind;

vec2 wind_at(vec2 position) {
	float gust = 0.72 + 0.22 * sin(dot(position + founders_origin, vec2(0.078, 0.105)) - founders_wind.w * 1.65);
	return founders_wind.xy * founders_wind.z * gust;
}

vec3 local_wind(mat4 model, vec2 wind) {
	vec3 direction = vec3(wind.x, 0.0, wind.y);
	return vec3(dot(normalize(model[0].xyz), direction), 0.0, dot(normalize(model[2].xyz), direction));
}

// Tuulepuhangu laine, mis veereb tuule suunas üle rohu ja põõsaste (0..1). Kitsas hari,
// pikk vahe, servad kergelt looklevad, et lained ei oleks sirged triibud.
float gust_wave(vec2 position) {
	position += founders_origin;
	vec2 dir = normalize(founders_wind.xy + vec2(0.0001));
	vec2 side = vec2(-dir.y, dir.x);
	float s = dot(position, dir) * 0.12 - founders_wind.w * 1.15 + 1.4 * sin(dot(position, side) * 0.045);
	float w = 0.5 + 0.5 * sin(s);
	return w * w * w * w * clamp(founders_wind.z * 1.2, 0.0, 1.4);
}
