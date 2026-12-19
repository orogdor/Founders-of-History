shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// One flat strip shared by moving merchant vessels. UVs follow the keel.
instance uniform vec2 voyage = vec2(0.,1.);
void fragment() {
	float t = 1.0 - UV.y;
	float x = abs(UV.x * 2.0 - 1.0);
	float ripple = sin(88.0*t - 4.1*voyage.x + 6.0*sin(19.0*UV.x + 10.0*t));
	float bow = 0.26 * (1.0 - exp(-10.0*t)) + 0.66*t;
	float trace = x - bow + 0.011*ripple;
	float wave = 1.0 - smoothstep(0.004, 0.055+0.07*t, abs(trace));
	float echo = 1.0 - smoothstep(0.0, 0.052, abs(trace+0.12));
	float foam = smoothstep(0.48,0.64,t)*(1.0-smoothstep(0.06,0.35,x));
	float grain = sin(157.0*x+44.0*t+3.0*ripple-voyage.x*6.5);
	float fade = smoothstep(0.008,0.12,t) * (1.0-smoothstep(0.35,1.0,t));
	ALBEDO = vec3(0.76,0.96,0.97);
	ALPHA = voyage.y*fade*(0.52*wave+0.23*echo+0.43*foam)*(0.68+0.19*grain+0.13*ripple);
}
