shader_type spatial;
render_mode diffuse_toon, specular_schlick_ggx;
uniform sampler2D hide_paint : source_color, repeat_enable,filter_linear_mipmap;
uniform vec4 tincture : source_color=vec4(.32,.43,.42,1.);
uniform vec4 binding : source_color=vec4(.53,.43,.28,1.);
void fragment(){
	vec2 uv=UV;
	vec3 hide=texture(hide_paint,uv*vec2(1.25,1.55)).rgb;
	float grain=dot(hide,vec3(.30,.57,.13));
	float stripe=1.-smoothstep(.030,.043+fwidth(uv.x),abs(abs(uv.x-.5)-.212));
	vec3 dyed=mix(tincture.rgb,binding.rgb,stripe*.76);
	ALBEDO=dyed*(.74+.46*grain);
	ROUGHNESS=.79+.13*(1.-grain);
	SPECULAR=.26;
}
