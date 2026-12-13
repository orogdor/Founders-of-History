shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_schlick_ggx;
#include "res://scripts/character_palette.gdshaderinc"
uniform vec3 cloth=vec3(.24,.38,.53);
uniform vec3 edging=vec3(.96,.72,.36);
uniform vec3 facing=vec3(.51,.55,.60);
uniform float sheen=.4;
void fragment() {
	// The three packed channels are pigment weights, not display colours.
	vec3 ink=COLOR.r*cloth + COLOR.g*edging + COLOR.b*facing;
	ALBEDO=pigment_to_renderer(ink+vec3(.019,.013,.024));
	float hard=clamp((COLOR.g+COLOR.b)*sheen,0.,1.);
	METALLIC=.28*hard;
	ROUGHNESS=mix(.82,.36,hard);
	SPECULAR=mix(.18,.56,hard);
	if(!FRONT_FACING) NORMAL=-NORMAL;
}
