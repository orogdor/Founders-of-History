shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://scripts/founders_wind.gdshaderinc"
uniform float clock=0.0;
uniform float size=1.0;
uniform float daylight=1.0;
varying float age;
varying float lot;
void vertex() {
	vec3 anchor=MODEL_MATRIX[3].xyz;
	lot=fract(sin(dot(anchor.xz,vec2(12.989,78.233)))*43758.545+UV2.x*3.7);
	age=fract(clock*.11+UV2.x+lot*.12);
	vec3 centre=anchor+vec3(founders_wind.x,0.,founders_wind.y)*age*age*.42*size+vec3(.04*sin(age*9.+lot*6.),.52*age,0.)*size;
	float wide=(.05+.17*age)*size;
	vec3 right=INV_VIEW_MATRIX[0].xyz,up=INV_VIEW_MATRIX[1].xyz;
	VERTEX=centre-anchor+(right*VERTEX.x+up*VERTEX.y)*wide*2.;
}
void fragment() {
	vec2 p=UV*2.-1.;
	float soft=1.-smoothstep(.15,1.,length(p)+.16*sin(p.x*5.+lot*9.)*sin(p.y*6.+age*4.));
	ALBEDO=mix(vec3(.34,.33,.32),vec3(.72,.73,.74),age)*mix(.16,1.,smoothstep(.0,.45,daylight));
	ALPHA=soft*.42*smoothstep(0.,.12,age)*(1.-smoothstep(.45,1.,age));
}
