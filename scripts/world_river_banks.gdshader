shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/river_paint.gdshaderinc"

uniform bool high_water=false;
uniform vec2 world_center=vec2(0.);
uniform float atlas_view : hint_range(0.0,1.0) = 0.0;
varying vec2 atlas_position;

void vertex() {
	atlas_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xz*25.+world_center;
}

void fragment() {
	float patches=fluvial_grain(atlas_position*.23);
	float dry=clamp(UV.y,0.,1.);
	float damp=(1.-dry)*(.52+.33*patches);
	vec3 stones=vec3(.59,.53,.398);
	vec3 bank=mix(COLOR.rgb,stones,high_water ? 0. : UV.x*.74);
	ALBEDO=bank*mix(vec3(.71,.81,.81),vec3(1.12,1.08,.96),1.-damp);
	float bends=dot(atlas_position,vec2(.38,.24))+1.4*sin(dot(atlas_position,vec2(.27,-.32)));
	float width=mix(.36,1.,smoothstep(-1.,1.,sin(bends)));
	ALPHA=COLOR.a*(1.-smoothstep(.42,1.,dry/width))*(.78+.22*smoothstep(.22,.80,patches));
	ROUGHNESS=mix(.81,.96,dry);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	ALBEDO=mix(ALBEDO,mix(vec3(.50,.45,.30),vec3(.31,.37,.16),smoothstep(.05,.6,dry)),atlas_view*.85);
	ALPHA*=mix(1.,.80,atlas_view);
}
