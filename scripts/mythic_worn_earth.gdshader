shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_burley, specular_disabled;
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap;
uniform vec4 soil : source_color = vec4(.53,.46,.34,1.);
void fragment() {
	// The paint atlas is an RGBA cutout for buildings. A worn path is soil,
	// not a chain of cutout decals: use the pigment, never the atlas alpha.
	vec3 a=texture(grain,UV*.67).rgb;
	vec3 b=texture(grain,vec2(-UV.y,UV.x)*1.59+vec2(.31,.53)).rgb;
	float grit=dot(mix(a,b,.38),vec3(.28,.55,.17));
	ALBEDO=soil.rgb*(.74+.56*grit);
	ROUGHNESS=.96;
	ALPHA=COLOR.a*(.78+.29*smoothstep(.03,.58,grit));
}
