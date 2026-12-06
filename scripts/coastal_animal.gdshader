shader_type spatial;
render_mode cull_disabled;
uniform int gait = 0;
uniform float clock = 0.0;
uniform float effort = 1.0;
uniform float length_m = 1.0;
uniform vec3 coat = vec3(1.0);
void vertex() {
	float x = VERTEX.x / length_m;
	if (gait == 1) {
		float wing = smoothstep(.04, .23, abs(VERTEX.z)/length_m);
		float angle = effort * wing * sign(VERTEX.z) * (.42 * sin(clock) - .11);
		mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
		VERTEX.yz = turn * VERTEX.yz;
		NORMAL.yz = turn * NORMAL.yz;
	} else if (gait == 2) {
		VERTEX.z += effort * .11 * length_m * smoothstep(.0, .52, -x) * sin(clock + x * 4.0);
	} else if (gait == 3) {
		VERTEX.x += .035 * smoothstep(.42, .72, VERTEX.y) * sin(clock);
		VERTEX.y += effort * .025 * cos(clock) * smoothstep(.14, .55, -x);
	} else if (gait == 4) {
		VERTEX.x += .052 * length_m * (1.0-smoothstep(.05,.27,VERTEX.y/length_m)) * sin(clock + (VERTEX.z > 0.0 ? 3.14 : 0.0) + (x > 0.0 ? 3.14 : 0.0));
	}
}
void fragment() {
	ALBEDO = COLOR.rgb * coat;
	ROUGHNESS = .88;
}
