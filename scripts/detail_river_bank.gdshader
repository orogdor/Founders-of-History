shader_type spatial;
render_mode cull_disabled, unshaded, blend_mix, depth_draw_never;

// Bed incline, not a second waterline. The mineral shelf disappears into
// shallow water on one side and into grass on the other. Atlas coordinates
// make neighboring detail tiles agree on every patch of gravel and earth.
// Signed height is sampled in the very same coordinates as the sea plane.
uniform bool has_marine_shore=false;
uniform sampler2D marine_heights : filter_linear, repeat_disable;
uniform float marine_grid=33.0;
varying vec2 shore_uv;

void vertex() {
	shore_uv=VERTEX.xz/vec2(225.,195.)+vec2(.5);
}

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
	float broad=bank_noise(atlas*.35), gravel=bank_noise(atlas*1.53+4.9);
	float shore=UV2.x;
	float shift=(broad-.5)*.37+(gravel-.5)*.065;
	float inner=smoothstep(-.51,-.22,shore+shift*.16);
	float outer=1.-smoothstep(-.13+shift,.38+min(shift,0.),shore);
	float wet=1.-smoothstep(-.09,.29,shore+(broad-.5)*.12);
	float mottling=smoothstep(.27,.75,broad*.69+gravel*.31);
	float ford=clamp(UV2.y,0.,1.);
	vec3 earth=COLOR.rgb*(.82+.24*broad);
	vec3 darker=earth*vec3(.72,.80,.79);
	vec3 damp=mix(earth,darker,wet*.65);
	vec3 grain=mix(damp,damp*vec3(1.24,1.20,1.15),gravel*(.38+.34*ford));
	ALBEDO=grain;
	vec2 coast_uv=shore_uv*((marine_grid-1.)/marine_grid)+vec2(.5/marine_grid);
	float sea_depth=has_marine_shore ? -texture(marine_heights,coast_uv).r : -1.;
	float bank_coast=1.-smoothstep(-.045,.23,sea_depth);
	ALPHA=COLOR.a*inner*outer*(.46+.33*mottling+.10*ford)*bank_coast;
	if(ALPHA<.003)discard;
}
