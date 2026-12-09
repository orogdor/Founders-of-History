shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform bool high_water=false;
void fragment() {
	ALBEDO = mix(COLOR.rgb,vec3(.59,.53,.398), high_water ? 0. : UV.x*.81);
	ALPHA = COLOR.a;
	ROUGHNESS = 0.95;
}
