#include "res://scripts/weather_brush.gdshaderinc"
global uniform float founders_rain;

// Each impact lights a tiny centre, then two fading wavefronts. The ring
// vanishes before the cell boundary; no square edges where ripples overlap.
float rain_ring_layer(vec2 p, float t, float pixel) {
	vec2 cell = floor(p);
	float h = weather_hash(cell);
	float phase = fract(t * (1.38 + h * 0.62) + h * 7.3);
	vec2 centre = vec2(weather_hash(cell + 3.1), weather_hash(cell + 7.7)) * 0.36 + 0.32;
	float r = length(fract(p) - centre);
	float front = r - phase * 0.36;
	float width = 0.019 + pixel * 0.6;
	float ring = 1.0 - smoothstep(0.0, width, abs(front));
	float wake = 1.0 - smoothstep(0.0, width, abs(front + 0.082));
	float splash = (1.0 - smoothstep(0.0,0.09,r)) * (1.0 - smoothstep(0.0,0.22,phase));
	float falloff = (1.0 - smoothstep(0.17,0.82,phase)) * (1.0 - smoothstep(0.26,0.32,r));
	return (splash + ring + 0.36 * wake) * falloff * smoothstep(0.05,0.27,h);
}

float rain_rings(vec2 world, float t) {
	if (founders_rain < 0.01) { return 0.0; }
	float pixel = min(0.24, max(length(dFdx(world)),length(dFdy(world))));
	float detail = 1.0 - smoothstep(0.04,0.22,pixel);
	float a = rain_ring_layer(world * 1.36, t, pixel);
	float b = rain_ring_layer(world * 1.36 + vec2(0.5, 0.37), t + 0.5, pixel);
	return clamp(a + b, 0.0, 1.0) * founders_rain * detail * (0.023 / (0.023 + pixel * 0.4));
}

// Retain the pigment of submerged stones. The cool sky is most visible at
// shallow viewing angles. The thin rim breaks up around convex stones.
vec3 rain_pool(vec3 paint, float depth, float grazing, float cloud, float rings) {
	vec3 sky = mix(vec3(0.14,0.175,0.201),vec3(0.36,0.413,0.46),clamp(cloud,0.,1.));
	float reflection = depth * (0.43 + 0.40 * grazing);
	vec3 water = mix(paint * (1. - depth * 0.31), sky, reflection);
	float rim = depth * (1. - depth) * 0.12;
	return water + vec3(0.54,0.72,0.87) * (rim + rings * (0.045 + 0.67 * depth));
}
