shader_type spatial;
render_mode cull_back;
uniform vec4 heraldry : source_color;
uniform sampler2D stroke_map : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec3 base = COLOR.rgb;
	// Only the cobalt pennants, canvas seams and containers carry team livery.
	float badge = smoothstep(.16, .40, base.b - max(base.r, base.g));
	base = mix(base, heraldry.rgb * (.62 + .61 * base.b), badge);
	vec2 uv = vec2(local_position.z + .42*local_position.x, local_position.y - .24*local_position.x);
	float grain = texture(stroke_map, uv * vec2(.52, 1.83)).g;
	ALBEDO = base * (.88 + .31*smoothstep(.02, .44, grain));
	ROUGHNESS = .78;
}
