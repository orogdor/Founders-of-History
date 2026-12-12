shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded;
#include "res://scripts/river_paint.gdshaderinc"
#include "res://scripts/rain_rings.gdshaderinc"
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 water_position;
varying vec2 downstream;

void vertex() {
	// Independent waterfall feeder meshes are not atlas-UV river strips.
	water_position=COLOR.b<.5 ? VERTEX.xz/vec2(4.5,3.9) : UV;
	downstream=TANGENT.xz;
}
void fragment() {
	float edge=clamp(COLOR.r,0.,1.);
	// Stable underpainting; reach_water supplies bounded downstream advection.
	// Multiplying a turning tangent by elapsed session time eventually stretched
	// the painted texture over curved channels and produced crawling highlights.
	vec4 pigment=texture(painted_water,water_position*.23);
	float foam;
	ALBEDO=reach_water(pigment.rgb,edge,water_position,vec3(UV2,COLOR.g),downstream,fwidth(water_position),foam);
	vec3 world=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	ALBEDO=mix(ALBEDO,vec3(.80,.86,.88),rain_rings(world.xz,founders_wind.w)*.55);
	float transparency=0.93-0.44*pow(edge,2.1)-COLOR.g*.13;
	ALPHA=COLOR.a*max(transparency,foam*.81);
}
