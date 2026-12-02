shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D hide_grain : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D hide_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 hide_tint : source_color = vec4(0.65, 0.51, 0.34, 1.0);

void fragment() {
	// Retain the game's painted hide grain without making every tent orange.
	vec3 grain = texture(hide_grain, UV).rgb;
	float value = dot(grain, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = hide_tint.rgb * clamp(0.7 + value * 1.4, 0.7, 1.05);
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(hide_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.2;
}
