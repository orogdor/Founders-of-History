shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/painted_relief.gdshaderinc"
global uniform vec4 founders_wind;
uniform sampler2D grain_map : source_color, filter_linear_mipmap, repeat_enable;
uniform bool vent=false;
uniform bool wetland=false;
uniform bool glacier=false;
varying vec3 local;
varying vec3 weights;
varying float strength;
void vertex(){
	local=VERTEX;
	weights=pow(abs(NORMAL),vec3(3.));
	strength=length(MODEL_MATRIX[1].xyz)<1.? .0014:.08;
}
void fragment(){
	vec3 w=weights/max(.001,dot(weights,vec3(1.)));
	vec3 p=local*(vent?5.4:2.7);
	vec4 pigment=texture(grain_map,p.xy)*w.z+texture(grain_map,p.yz)*w.x+texture(grain_map,p.xz)*w.y;
	vec3 base=COLOR.rgb;
	float grain=dot(pigment.rgb,vec3(.29,.54,.17));
	float value=.64+.43*smoothstep(.03,.46,grain)+.28*pigment.a;
	ALBEDO=base*value;
	ROUGHNESS=.93;
	if(vent) {
		float rim=smoothstep(.39,.8,local.y);
		float hot=smoothstep(.54,.91,base.r)*rim;
		ALBEDO*=.81+.16*sin(56.*local.y+7.*grain)+.09*pigment.a;
		EMISSION=vec3(1.,.205,.008)*hot*(.7+grain+.12*sin(2.4*founders_wind.w));
	}
	if(glacier) {
		ALBEDO=mix(ALBEDO,vec3(.89,.97,1.),smoothstep(.24,.57,w.y+.16*grain));
		ROUGHNESS=.52;
	}
	if(wetland && base.b>base.r*1.35 && base.g>base.r*1.23){
		float ripples=sin(p.x*52.+p.z*24.+founders_wind.w*2.+4.*grain);
		ALBEDO=mix(vec3(.033,.22,.21),vec3(.117,.46,.41),smoothstep(.15,.43,length(local.xz)));
		ALBEDO+=.084*smoothstep(.77,1.,ripples)*grain;
		ROUGHNESS=.28;
	}
	NORMAL=painted_relief(VERTEX,NORMAL,grain+.38*pigment.a,strength);
}
