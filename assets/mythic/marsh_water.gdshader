shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = UV - vec2(0.5);
	float edge = length(p) + noise(UV * 12.0) * 0.06;
	float algae = noise(UV * 18.0 + vec2(TIME * 0.006, 0.0));
	float ripple = sin(UV.x * 105.0 + UV.y * 70.0 + TIME * 0.7) * 0.5 + 0.5;
	ALBEDO = mix(vec3(0.075, 0.14, 0.105), vec3(0.23, 0.29, 0.13), smoothstep(0.38, 0.8, algae));
	ALBEDO += vec3(0.025, 0.03, 0.02) * ripple;
	ROUGHNESS = mix(0.2, 0.65, algae);
	SPECULAR = 0.55;
	ALPHA = (1.0 - smoothstep(0.36, 0.505, edge)) * 0.92;
}
