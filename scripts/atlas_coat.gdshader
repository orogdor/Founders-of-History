shader_type spatial;
render_mode cull_back;
uniform int gait;
uniform float clock;
uniform float effort;
uniform vec3 coat = vec3(1.);
uniform sampler2D hide_paint : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 rest_position;

void vertex() {
	rest_position = VERTEX;
	float x = VERTEX.x;
	float tail = smoothstep(.34, .70, -x);
	if (gait == 0) {
		// Blend the two diagonal pairs from wrist to shoulder. Keep toes above the ground.
		float lower = 1. - smoothstep(.035,.31,VERTEX.y);
		float phase = clock + (VERTEX.z > 0. ? PI : 0.) + (x > 0. ? PI : 0.);
		float swing = lower * effort * (1.-tail);
		VERTEX.x += .068 * swing * sin(phase);
		VERTEX.y += .041 * swing * max(0.,cos(phase));
		VERTEX.y += .008 * effort * (1.-lower) * sin(clock*2.);
		VERTEX.z += tail * .044 * sin(clock*.69+2.*x);
	} else if (gait == 1) {
		VERTEX.z += .06 * effort * sin(clock + 11.*x);
	} else {
		VERTEX.z += .091 * effort * smoothstep(.0,.51,-x) * sin(clock+4.*x);
		VERTEX.y += .013 * effort * smoothstep(.06,.17,VERTEX.y) * sin(clock+4.*x);
	}
}

void fragment() {
	// Model-space strokes stay attached to the hide through all gait phases.
	vec3 p = rest_position;
	vec2 uv = vec2(p.x+.46*p.z, p.y+.68*p.z+.08*p.x);
	float tooth = texture(hide_paint, uv*vec2(2.6,4.5)).g;
	ALBEDO = COLOR.rgb * coat * (.91+.24*smoothstep(.02,.4,tooth));
	ROUGHNESS = .87;
}
