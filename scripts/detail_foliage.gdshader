shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D cutout_leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 species_tint : source_color = vec4(1.0);
uniform float cutoff = 0.36;
varying vec3 branch_position;
varying float tree_tone;

void vertex() {
	branch_position = VERTEX;
	vec2 root = MODEL_MATRIX[3].xz;
	tree_tone = fract(sin(dot(root, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 leaves = texture(cutout_leaves, UV);
	ALPHA = leaves.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec2 canopy = vec2(branch_position.x + branch_position.z * 0.48, branch_position.y);
	vec4 pigment = texture(leaf_paint, canopy * 0.37);
	float grading = 0.79 + 0.24 * pigment.a;
	vec3 colour = mix(leaves.rgb, leaves.rgb * vec3(0.96, 0.94, 0.70) + pigment.rgb * 0.15, 0.48);
	float light = dot(colour, vec3(0.26,0.61,0.13));
	vec3 leaf_tone = mix(vec3(0.8, 0.9, 0.99), vec3(1.04, 0.93, 0.80), smoothstep(0.07, 0.52, light));
	vec3 tree_grade = mix(vec3(0.90, 0.93, 1.04), vec3(1.09, 1.04, 0.89), tree_tone);
	ALBEDO = mix(vec3(light), colour, 0.67) * grading * species_tint.rgb * leaf_tone * tree_grade;
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up, 0.38));
	BACKLIGHT = ALBEDO * 0.09;
	ROUGHNESS = 0.87;
	SPECULAR = 0.18;
}
