shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D cutout_leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 species_tint : source_color = vec4(1.0);
uniform float cutoff = 0.36;
varying vec3 branch_position;

void vertex() {
	branch_position = VERTEX;
}

void fragment() {
	vec4 leaves = texture(cutout_leaves, UV);
	ALPHA = leaves.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec2 canopy = vec2(branch_position.x + branch_position.z * 0.48, branch_position.y);
	vec4 pigment = texture(leaf_paint, canopy * 0.37);
	float grading = 0.86 + 0.30 * pigment.a;
	vec3 colour = mix(leaves.rgb, leaves.rgb * vec3(0.96, 0.94, 0.70) + pigment.rgb * 0.15, 0.48);
	float light = dot(colour, vec3(0.26,0.61,0.13));
	vec3 leaf_tone = mix(vec3(0.79, 0.91, 0.96), vec3(1.12, 1.05, 0.88), smoothstep(0.07, 0.52, light));
	ALBEDO = mix(vec3(light), colour, 0.91) * grading * species_tint.rgb * leaf_tone;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up, 0.38));
	BACKLIGHT = ALBEDO * 0.16;
	ROUGHNESS = 0.87;
	SPECULAR = 0.18;
}
