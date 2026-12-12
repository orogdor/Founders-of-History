// Vihmapiiskade ringid veepinnal. Tugevus tuleb globaalsest parameetrist founders_rain
// (scripts/weather_precipitation.gd). Ilma vihmata on tulemus 0 ja vesi näeb välja nagu enne.
global uniform float founders_rain;

float rain_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Üks kiht: igas ruudus üks laienev ring juhuslikus kohas ja ajal.
float rain_ring_layer(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 local = fract(p);
	float h = rain_hash(cell);
	float phase = fract(t * 0.85 + h * 7.3);
	vec2 centre = vec2(rain_hash(cell + 3.1), rain_hash(cell + 7.7)) * 0.6 + 0.2;
	float radius = phase * 0.42;
	float d = distance(local, centre);
	return (1.0 - smoothstep(0.0, 0.035, abs(d - radius))) * (1.0 - phase) * step(0.35, h);
}

// world = maailma xz meetrites. Tagastab 0..1 ringide heleduse.
float rain_rings(vec2 world, float t) {
	if (founders_rain < 0.01) { return 0.0; }
	float a = rain_ring_layer(world * 1.6, t);
	float b = rain_ring_layer(world * 1.6 + vec2(0.5, 0.37), t + 0.5);
	return clamp(a + b, 0.0, 1.0) * founders_rain;
}
