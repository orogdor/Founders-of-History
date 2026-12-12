// Use the original height map for snow caught in the joints. Steep slopes
// shed it first. Shaded roof edges and material grain remain readable.
global uniform float founders_snow;
global uniform float founders_rain;

vec3 roof_weather(vec3 paint, float ridge, float up, vec2 position) {
	float exposure = smoothstep(0.18, 0.72, up);
	vec3 result = paint * (1.0 - 0.23 * founders_rain * exposure);
	if (founders_snow > 0.001 && exposure > 0.0) {
		float drift = sin(position.x * 2.8 + position.y) * sin(position.y * 1.7);
		float depth = founders_snow * exposure + drift * 0.11 + (0.5 - ridge) * 0.24;
		float mask = smoothstep(0.09, 0.87, depth) * smoothstep(0.0, 0.23, founders_snow);
		vec3 winter = vec3(0.74, 0.82, 0.91) * (0.91 + 0.12 * ridge + drift * 0.045);
		result = mix(result, winter, mask * 0.9);
	}
	return result;
}
