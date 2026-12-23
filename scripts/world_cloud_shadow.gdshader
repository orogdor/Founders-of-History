shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;
// Broad, soft shadows of clouds that drift over the campaign map with the wind.
uniform float strength=0.0;
uniform float drift=0.0;
varying vec2 spot;
float cloud_hash(vec2 p) {
	vec3 v=fract(vec3(p.xyx)*.1031);v+=dot(v,v.yzx+33.33);return fract((v.x+v.y)*v.z);
}
float cloud_noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(cloud_hash(i),cloud_hash(i+vec2(1.,0.)),f.x),mix(cloud_hash(i+vec2(0.,1.)),cloud_hash(i+vec2(1.)),f.x),f.y);
}
void vertex() {
	spot=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
	vec2 p=spot*.062+vec2(drift*.0105,drift*.0042);
	float field=.56*cloud_noise(p)+.28*cloud_noise(p*2.1+7.3)+.16*cloud_noise(p*4.3+vec2(3.1,9.7)-drift*.004);
	ALBEDO=vec3(.012,.032,.075);
	ALPHA=smoothstep(.54,.74,field)*.17*strength;
}
