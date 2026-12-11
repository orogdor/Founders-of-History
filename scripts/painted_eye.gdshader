shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scripts/character_palette.gdshaderinc"

uniform sampler2D portrait_eye : filter_linear_mipmap,repeat_disable;
uniform vec3 iris_dye=vec3(.46,.29,.12);

void fragment(){
	vec3 p=texture(portrait_eye,UV).rgb;
	float radius=length(UV-vec2(.5));
	float iris=(1.-smoothstep(.096,.108,radius))*smoothstep(.039,.052,radius);
	// The dark pupil and the painted fleck retain their own values.
	iris*=1.-smoothstep(.72,.93,p.r);
	float value=dot(p,vec3(.30,.59,.11));
	vec3 coloured=vec3(.08,.063,.057)+iris_dye*clamp((value-.055)*2.65,0.,1.3);
	ALBEDO=pigment_to_renderer(mix(p,coloured,iris));
	ROUGHNESS=.73;
	SPECULAR=.16;
}
