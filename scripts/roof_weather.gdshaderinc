#include "res://scripts/weather_brush.gdshaderinc"
#include "res://scripts/scene_place.gdshaderinc"
global uniform float founders_snow;
global uniform float founders_rain;

// All roof kits use the same metre-scale patches. Preserve the material's
// original height grain and let steeper slopes shed snow first.
vec3 roof_weather(vec3 paint, float ridge, float up, vec2 position) {
	position += founders_origin;
	float exposure = smoothstep(0.18, 0.72, up);
	vec3 result = paint;
	if (founders_rain > 0.001) {
		float film = exposure * founders_rain;
		float shine = smoothstep(0.16,0.84,ridge) * (0.56 + 0.44 * weather_patch(position * 1.7));
		result *= 1. - 0.31 * film;
		result += vec3(0.046,0.077,0.106) * film * shine;
	}
	if (founders_snow > 0.001 && exposure > 0.0) {
		vec2 clump = vec2(dot(position,vec2(.52,.25)), dot(position,vec2(-.37,.81)));
		float drift = 0.78 * weather_patch(clump) + 0.22 * weather_patch(clump * 3.9);
		float depth = founders_snow * exposure + (drift - 0.5) * 0.72 + (0.5 - ridge) * 0.23;
		float mask = smoothstep(0.16,0.76,depth) * smoothstep(0.,0.22,founders_snow * exposure);
		vec3 winter = mix(vec3(0.48,0.62,0.79),vec3(.94,.965,1.),smoothstep(0.23,0.93,depth));
		result = mix(result, winter * (0.91 + 0.16 * ridge), mask * 0.96);
	}
	return result;
}
