shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D portrait : source_color, filter_linear_mipmap;
// The carved ring of the interface, so that the crest belongs with the plates of the towns.
uniform sampler2D ring : source_color, filter_linear_mipmap;
uniform bool cleared = false;
void fragment() {
	vec2 at = UV - vec2(0.5);
	float radius = length(at);
	vec3 image_color = texture(portrait, at * 0.92 + vec2(0.5, 0.405)).rgb;
	vec3 night = mix(vec3(0.05, 0.13, 0.22), vec3(0.02, 0.05, 0.09), UV.y);
	image_color = mix(image_color, night, 0.12) * (1.0 - 0.45 * smoothstep(0.28, 0.42, radius));
	vec4 rim = texture(ring, UV);
	vec3 ink = mix(image_color, rim.rgb, rim.a);
	ALBEDO = cleared ? mix(ink, vec3(dot(ink, vec3(0.3, 0.59, 0.11))), 0.8) * 0.65 : ink;
	ALPHA = max(1.0 - smoothstep(0.425, 0.44, radius), rim.a);
}
