shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;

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
	vec3 to_eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float away=length(to_eye);
	VERTEX+=to_eye/max(away,.01)*clamp((away-30.)*.012,0.,2.);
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
	float broad=bank_noise(atlas*.62);
	float gravel=bank_noise(atlas*3.1+4.9);
	float pebble=bank_noise(atlas*9.7+21.);
	float pixel=max(length(dFdx(atlas)),length(dFdy(atlas)));
	float close=1.-smoothstep(.03,.16,pixel);
	float bends=dot(atlas,vec2(.38,.24))+1.4*sin(dot(atlas,vec2(.27,-.32)));
	float width=mix(.36,1.,smoothstep(-1.,1.,sin(bends)));
	float shore=UV2.x/width; // below 0 under water, 1.25 at the outer edge
	float ford=clamp(UV2.y,0.,1.);
	// Small tongues of shingle and turf, not broad clouds of one brown.
	float ragged=(broad-.5)*.30+(gravel-.5)*.26+(pebble-.5)*.10*close;
	float inner=smoothstep(-.60,-.20,shore);
	float outer=1.-smoothstep(.02,.44,shore+ragged);
	float wet=1.-smoothstep(-.10,.10,shore+ragged*.35);
	vec3 sand=mix(vec3(.470,.405,.285),COLOR.rgb,.34);
	vec3 stone=mix(vec3(.365,.360,.325),vec3(.560,.535,.465),pebble);
	vec3 dry=mix(sand,stone,smoothstep(.46,.72,gravel)*(.45+.35*ford)*mix(.4,1.,close));
	dry*=.88+.24*broad;
	vec3 damp=dry*vec3(.56,.60,.60);
	ALBEDO=mix(dry,damp,wet);
	vec2 coast_uv=shore_uv*((marine_grid-1.)/marine_grid)+vec2(.5/marine_grid);
	float sea_depth=has_marine_shore ? -texture(marine_heights,coast_uv).r : -1.;
	float bank_coast=1.-smoothstep(-.12,.02,sea_depth);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	ROUGHNESS=mix(.95,.62,wet);SPECULAR=.18;
	ALPHA=COLOR.a*inner*outer*(.74+.20*ford)*bank_coast;
	if(ALPHA<.003)discard;
}
