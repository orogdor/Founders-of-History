shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform sampler2D skin_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec4 complexion : source_color = vec4(1.0);
// Midtone of the UV painting, expressed in the same color space as the sampled pigment.
uniform vec4 atlas_midtone : source_color = vec4(0.75, 0.53, 0.34, 1.0);

void fragment() {
	vec3 pigment = texture(skin_map, UV).rgb;
	vec3 detail = pigment / atlas_midtone.rgb;
	// Keep the painted lips and facial planes, with softer ochre highlights.
	vec3 wash = mix(vec3(1.0), clamp(detail, vec3(0.10), vec3(1.62)), 0.78);
	float bristle = texture(brush, UV * 2.8).a - 0.5;
	ALBEDO = complexion.rgb * wash * (1.0 + bristle * 0.075);
	ROUGHNESS = 0.96;
}
