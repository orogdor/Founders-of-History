shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"
uniform sampler2D strata : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool shore=false;
uniform bool spring=false;
varying float relief_scale;
varying vec3 local_rock;
varying vec3 stone_pos;
varying vec3 stone_normal;
void vertex() {
	local_rock=VERTEX;
	vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// In detail view the tile origin moves in 50-atlas-unit increments.
	// All horizontal paint frequencies are integral multiples of 1/50.
	bool overview=max(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz))<.9;
	relief_scale=overview?.0012:.095;
	stone_pos=pos/(overview?vec3(.04):vec3(4.5,3.8,3.9));
	stone_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 n=normalize(stone_normal);
	vec3 axis=pow(abs(n),vec3(3.));
	axis/=max(.001,axis.x+axis.y+axis.z);
	vec3 p=stone_pos;
	vec4 macro=texture(strata,p.xz*.04+vec2(.31,.73));
	// Keep big coherent bedding rather than bending every small brushstroke.
	vec2 warp=(macro.rg-vec2(.33))*.16;
	vec2 side=vec2(p.z*.10,-p.y*.16)+warp;
	vec2 front=vec2(p.x*.10,-p.y*.16)+warp.yx;
	vec2 top=p.xz*.14+warp;
	vec4 cut=texture(strata,side)*axis.x+texture(strata,front+vec2(.31,.17))*axis.z+texture(strata,top)*axis.y;
	float value=dot(cut.rgb,vec3(.27,.58,.15));
	float pigment=clamp(.17+.85*value+.34*(macro.g-.30),0.,1.);
	vec3 stone=mix(vec3(.07,.079,.081),vec3(.41,.405,.36),pigment);
	stone=mix(stone,cut.rgb*vec3(.78,.80,.77),.44);
	stone*=mix(.72,1.17,smoothstep(.06,.48,value));
	float brush=dot(COLOR.rgb,vec3(.30,.53,.17));
	stone*=mix(.76,1.06,smoothstep(.05,.46,brush));
	// Offset successive bedding layers at sparse faults. Broken seam edges
	// and a lit lip read from the strategy camera without adding geometry.
	float fault= smoothstep(.42,.64,macro.a)-.5;
	float layer=p.y*.32+.55*warp.x+.15*sin(6.28318*(p.x*.04+p.z*.02))+fault*.24;
	float position_in_layer=fract(layer);
	float seam=1.-smoothstep(.024,.135,abs(position_in_layer-.45));
	float lip=1.-smoothstep(.026,.12,abs(position_in_layer-.59));
	float wall=1.-axis.y;
	float strata_strength=wall*(.46+.54*smoothstep(.13,.60,cut.a));
	stone*=1.-seam*strata_strength*.29;
	stone*=1.+lip*strata_strength*.12;
	vec4 grass=texture(turf,top+vec2(.17,.61));
	float ledge=smoothstep(.25,.79,n.y);
	float pocket=smoothstep(.35,.68,macro.a*.65+grass.a*.35);
	float moss=ledge*pocket*(.17+.54*smoothstep(.14,.78,COLOR.a));
	vec3 lichen=mix(vec3(.14,.155,.086),grass.rgb*.53,.48);
	stone=mix(stone,lichen,moss);
	float wet=0.;
	if (shore) wet=1.-smoothstep(-.05,.21,local_rock.y+warp.x*.29);
	if (spring) wet=(1.-smoothstep(.13,.74,abs(local_rock.x)+warp.y*.55))*(1.-smoothstep(.89,1.06,local_rock.y));
	ALBEDO=mix(stone,stone*vec3(.44,.55,.55),wet*.84);
	vec3 chipped=painted_relief(VERTEX,NORMAL,cut.a+wall*(lip*.065-seam*.103),relief_scale);
	NORMAL=normalize(mix(NORMAL,chipped,.36));
	ROUGHNESS=mix(.92,.56,wet);
	SPECULAR=mix(.14,.26,wet);
}
