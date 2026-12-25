shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
#include "res://scripts/scene_place.gdshaderinc"
// Tilled, flowering or trodden soil under a plantation. UV.y counts the rows.
uniform sampler2D grain_map : source_color, filter_linear_mipmap, repeat_enable;
uniform bool overview=false;
varying vec3 spot;
void vertex() {
	spot=ground_place((MODEL_MATRIX*vec4(VERTEX,1.)).xyz)/(overview ? .04/4.2 : 1.);
	// Seen from above the cover lies over the coarse ground beneath it.
	vec3 to_eye=CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float away=length(to_eye);
	VERTEX+=to_eye/max(away,.001)*(overview ? min(away*.004,.09) : clamp((away-12.)*.010,0.,1.2));
}
void fragment() {
	vec4 grain=texture(grain_map,spot.xz*(overview ? .010 : .055));
	float value=dot(grain.rgb,vec3(.29,.54,.17));
	float width=fwidth(UV.y);
	float row=.5+.5*cos(6.28318*UV.y);
	row=mix(row,.5,smoothstep(.25,.8,width));
	ALBEDO=COLOR.rgb*(.66+1.1*smoothstep(.03,.5,value))*mix(.80,1.14,row);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz);
	ROUGHNESS=.95;SPECULAR=.12;
	ALPHA=clamp(COLOR.a*(.62+1.0*value),0.,1.);
}
