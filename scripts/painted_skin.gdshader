shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform sampler2D skin_map : source_color, filter_linear_mipmap;
uniform vec4 complexion : source_color = vec4(1.0);

void fragment() {
	vec3 pigment = texture(skin_map, UV).rgb;
	float value = dot(pigment, vec3(0.32, 0.55, 0.13));
	// Overlapping washes preserve the eyes, lips and muscle planes in the UV painting.
	float middle = smoothstep(0.065, 0.25, value);
	float light = smoothstep(0.25, 0.48, value);
	vec3 wash = mix(vec3(0.14, 0.065, 0.058), vec3(0.50, 0.265, 0.15), middle);
	wash = mix(wash, vec3(0.74, 0.49, 0.29), light);
	ALBEDO = mix(pigment, wash, 0.70) * complexion.rgb;
	ROUGHNESS = 0.98;
}
