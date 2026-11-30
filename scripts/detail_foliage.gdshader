shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform sampler2D cutout_leaves : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_paint : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 species_tint : source_color = vec4(1.0);
uniform vec4 canopy_shadow : source_color = vec4(0.15, 0.24, 0.22, 1.0);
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
	// Group the many cutout leaves into a shaded lower crown and sunlit tips.
	float value = dot(leaves.rgb, vec3(0.26, 0.61, 0.13));
	float brightness = OUTPUT_IS_SRGB ? value : sqrt(max(value, 0.0));
	float crown = smoothstep(3.5, 16.0, branch_position.y);
	float tone = smoothstep(0.12, 0.85, 0.51 * brightness + 0.31 * crown + 0.18 * pigment.a);
	vec3 paint = mix(canopy_shadow.rgb, species_tint.rgb, tone);
	// Far billboards contain branches as well as leaves. Preserve their bark.
	float green = leaves.g - min(leaves.r, leaves.b);
	float foliage = smoothstep(0.015, 0.22, green / max(value, 0.03));
	ALBEDO = mix(leaves.rgb, mix(paint, leaves.rgb, 0.12), foliage);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up, 0.38));
	BACKLIGHT = ALBEDO * 0.08;
	ROUGHNESS = 0.87;
	SPECULAR = 0.18;
}
