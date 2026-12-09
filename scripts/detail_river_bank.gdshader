shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;

// Bed incline, not a second waterline. The mineral shelf disappears into
// shallow water on one side and into grass on the other. Atlas coordinates
// make neighboring detail tiles agree on every patch of gravel and earth.
float bank_hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}
float bank_noise(vec2 p) {
	vec2 cell=floor(p), uv=fract(p);uv=uv*uv*(3.-2.*uv);
	return mix(mix(bank_hash(cell),bank_hash(cell+vec2(1.,0.)),uv.x),
		   mix(bank_hash(cell+vec2(0.,1.)),bank_hash(cell+vec2(1.,1.)),uv.x),uv.y);
}
void fragment() {
	vec2 atlas=UV;
	float broad=bank_noise(atlas*.35), gravel=bank_noise(atlas*1.41+4.9);
	float shore=UV2.x;
	float shift=(broad-.5)*.24+(gravel-.5)*.07;
	float inner=smoothstep(-.49,-.20,shore+shift*.2);
	float outer=1.-smoothstep(-.16+shift,.40+min(shift,0.),shore);
	float erase=.56+.44*smoothstep(.22,.80,broad*.61+gravel*.39);
	ALBEDO=COLOR.rgb*(.91+.13*broad+.06*gravel);
	ALPHA=.74*COLOR.a*inner*outer*erase;
}
