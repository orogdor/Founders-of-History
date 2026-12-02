shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D portrait : source_color, filter_linear_mipmap;
uniform bool cleared = false;
void fragment() {
	float radius = length(UV - vec2(0.5));
	vec3 image_color = texture(portrait, UV * 0.78 + vec2(0.11, 0.015)).rgb;
	vec3 rim = mix(vec3(0.43, 0.30, 0.12), vec3(0.92, 0.77, 0.42), 1.0 - UV.y);
	vec3 ink = mix(image_color, rim, smoothstep(0.425, 0.442, radius));
	ALBEDO = cleared ? mix(ink, vec3(dot(ink, vec3(0.3, 0.59, 0.11))), 0.8) * 0.65 : ink;
	ALPHA = 1.0 - smoothstep(0.475, 0.49, radius);
}
