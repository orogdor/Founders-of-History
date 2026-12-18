shader_type spatial;
render_mode cull_back;
#include "res://scripts/painted_relief.gdshaderinc"
global uniform vec4 founders_wind;
uniform sampler2D grain_map : source_color, filter_linear_mipmap, repeat_enable;
uniform bool vent=false;
uniform bool wetland=false;
uniform bool glacier=false;
uniform vec4 water_tint : source_color = vec4(.06, .44, .47, 1.);
varying vec3 local;
varying vec3 weights;
varying float strength;
void vertex(){
	local=VERTEX;
	weights=pow(abs(NORMAL),vec3(3.));
	strength=min(.022, length(MODEL_MATRIX[1].xyz)*.0011);
}
void fragment(){
	vec3 w=weights/max(.001,dot(weights,vec3(1.)));
	vec3 p=local*(vent?5.4:2.7);
	vec4 pigment=texture(grain_map,p.xy)*w.z+texture(grain_map,p.yz)*w.x+texture(grain_map,p.xz)*w.y;
	vec3 base=COLOR.rgb;
	float grain=dot(pigment.rgb,vec3(.29,.54,.17));
	float value=.82+.29*smoothstep(.03,.46,grain)+.14*pigment.a;
	ALBEDO=base*value;
	ROUGHNESS=.93;
	if(vent) {
		float rim=smoothstep(.12,.65,local.y);
		float hot=smoothstep(.22,.74,base.r)*smoothstep(.1,.37,base.r-base.g)*rim;
		ALBEDO*=.81+.16*sin(56.*local.y+7.*grain)+.09*pigment.a;
		EMISSION=vec3(1.,.205,.008)*hot*(.7+grain+.12*sin(2.4*founders_wind.w));
	}
	if(glacier) {
		ALBEDO=mix(ALBEDO,vec3(.89,.97,1.),smoothstep(.26,.64,w.y+.16*grain)*smoothstep(.02,.36,local.y));
		ROUGHNESS=.52;
	}
	if(wetland && base.b>base.r*1.35 && base.g>base.r*1.23){
		float ripples=sin(p.z*58.+sin(p.x*17.+p.z*11.)*1.6+founders_wind.w*2.+7.*grain);
		ALBEDO=mix(base,water_tint.rgb,.32+.43*smoothstep(.12,.42,length(local.xz)));
		ALBEDO+=.14*smoothstep(.85,1.,ripples)*grain;
		grain*=.12;
		pigment.a*=.12;
		ROUGHNESS=.28;
	}
	NORMAL=painted_relief(VERTEX,NORMAL,grain+.38*pigment.a,strength);
}
