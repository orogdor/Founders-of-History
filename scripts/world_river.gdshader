shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/river_paint.gdshaderinc"
uniform bool high_water=false;
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
uniform float atlas_view : hint_range(0.0,1.0) = 0.0;
varying vec2 downstream;

void vertex() {
	downstream=TANGENT.xz;
	// Along the line of sight only the depth changes, so ground never pokes through a bend.
	vec3 seen=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	VERTEX+=normalize(CAMERA_POSITION_WORLD-seen)*.10*atlas_view;
}
void fragment() {
	float edge=abs(UV.x*2.-1.);
	vec2 atlas=UV2;
	// Stable underpainting; reach_water supplies bounded downstream advection.
	// Multiplying a turning tangent by elapsed session time eventually stretched
	// the painted texture over curved channels and produced crawling highlights.
	vec4 pigment=texture(painted_water,atlas*.23);
	vec3 profile=vec3(COLOR.rg,high_water ? 0. : COLOR.b);
	float foam;
	ALBEDO=reach_water(pigment.rgb,edge,atlas,profile,downstream,fwidth(atlas),foam);
	NORMAL=painted_relief(VERTEX,NORMAL,pigment.a,.0032);
	ALPHA=COLOR.a*max(.95-.38*pow(edge,2.1)-profile.b*.12,foam*.81);
	ROUGHNESS=mix(.43,.64,foam);
	SPECULAR=.26;
	METALLIC=0.;
	// The ribbon is seen from both sides of its winding; its light comes from above.
	NORMAL=mix(NORMAL,normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz),max(atlas_view,.6));
	// The strategic map reads rivers as clear blue ribbons with a light margin.
	float run=1.-smoothstep(.45,1.,edge);
	vec3 clear=mix(vec3(.17,.45,.50),vec3(.075,.325,.475),run);
	clear=mix(clear,vec3(.33,.36,.24),profile.g*.45);
	clear+=(dot(ALBEDO,vec3(.3,.59,.11))-.18)*.95;
	// Long glints run with the current.
	float along=dot(atlas,normalize(downstream+vec2(.0001)));float side=dot(atlas,vec2(-downstream.y,downstream.x));
	float glint=smoothstep(.62,.88,fluvial_grain(vec2(along*.16-founders_wind.w*.22,side*1.15)));
	clear+=vec3(.05,.085,.09)*glint*run*(1.-smoothstep(.8,3.,max(fwidth(atlas.x),fwidth(atlas.y))));
	ALBEDO=mix(ALBEDO,clear,atlas_view*.86);
	ALPHA=mix(ALPHA,COLOR.a*(1.-smoothstep(.90,1.,edge)),atlas_view);
}
