shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/river_paint.gdshaderinc"
uniform bool high_water=false;
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 downstream;

void vertex() {
	downstream=TANGENT.xz;
}
void fragment() {
	float edge=abs(UV.x*2.-1.);
	vec2 atlas=UV2;
	// Stable underpainting; reach_water supplies bounded downstream advection.
	// Multiplying a turning tangent by elapsed session time eventually stretched
	// the painted texture over curved channels and produced crawling highlights.
	vec4 pigment=texture(painted_water,atlas*.23);
	vec3 profile=vec3(COLOR.rg,high_water ? 0. : COLOR.b);
	float foam;
	ALBEDO=reach_water(pigment.rgb,edge,atlas,profile,downstream,fwidth(atlas),foam);
	NORMAL=painted_relief(VERTEX,NORMAL,pigment.a,.0032);
	ALPHA=COLOR.a*max(.95-.38*pow(edge,2.1)-profile.b*.12,foam*.81);
	ROUGHNESS=mix(.43,.64,foam);
	SPECULAR=.26;
	METALLIC=0.;
}
