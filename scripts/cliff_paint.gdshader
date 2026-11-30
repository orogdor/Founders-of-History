shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D strata : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 bed;
varying vec3 object_normal;
void vertex() {
	bed=VERTEX;
	object_normal=NORMAL;
}
void fragment() {
	vec3 axis=pow(abs(normalize(object_normal)),vec3(3.0));
	axis/=max(.001,axis.x+axis.y+axis.z);
	vec2 side=vec2(bed.z*1.12,-bed.y*1.55+bed.z*.095);
	vec2 front=vec2(bed.x*1.08,-bed.y*1.55-bed.x*.11);
	vec2 top=bed.xz*1.26;
	vec4 cut=texture(strata,side)*axis.x+texture(strata,front+vec2(.31,.17))*axis.z+texture(strata,top+vec2(.23,.41))*axis.y;
	float value=dot(cut.rgb,vec3(.27,.58,.15));
	vec3 stone=mix(vec3(value),cut.rgb,.76)*(.65+.38*smoothstep(.03,.46,value));
	vec3 rock=stone*mix(vec3(.64,.68,.71),vec3(1.13,1.08,.97),clamp(dot(COLOR.rgb,vec3(.30,.53,.17))*2.35,0.,1.));
	vec4 grass=texture(turf,top*.88+cut.r*.073);
	float cover=smoothstep(.29,.70,COLOR.a+(grass.a-.47)*.44+(cut.a-.5)*.49);
	float bedding=bed.y*9.5+cut.r*.38+.15*sin(bed.x*2.7+bed.z*2.1);
	float joint=1.-smoothstep(.012,.105,abs(fract(bedding)-.5));
	float seam=joint*(.3+.7*smoothstep(.03,.52,value))*(1.-axis.y);
	rock*=1.-seam*.31;
	vec3 cap=mix(vec3(dot(grass.rgb,vec3(.32,.54,.14))),grass.rgb,.69)*vec3(.79,.83,.62);
	ALBEDO=mix(rock*vec3(.68,.72,.74),cap,cover*.95);
	ROUGHNESS=.93;
	SPECULAR=.13;
}
