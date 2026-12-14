shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded;
#include "res://scripts/river_paint.gdshaderinc"
#include "res://scripts/rain_rings.gdshaderinc"
#include "res://scripts/detail_outlet.gdshaderinc"
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 water_position;
varying vec2 downstream;
// Signed height is sampled in the very same coordinates as the sea plane.
uniform bool has_marine_shore=false;
uniform sampler2D marine_heights : filter_linear, repeat_disable;
uniform float marine_grid=33.0;
varying vec2 shore_uv;


void vertex() {
	shore_uv=VERTEX.xz/vec2(225.,195.)+vec2(.5);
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
	vec2 coast_uv=shore_uv*((marine_grid-1.)/marine_grid)+vec2(.5/marine_grid);
	float sea_depth=has_marine_shore ? -texture(marine_heights,coast_uv).r : -1.;
	// Fade the freshwater pigment and its foam into the existing sea.
	// Use a depth-dependent handoff, not a cut on a rectangular map tile.
	float saline=smoothstep(.018,.42,sea_depth);
	float shared_sea_coverage=1.;
	ALBEDO=mix(ALBEDO,vec3(.17,.31,.32),saline*.58);
	if (has_marine_shore && COLOR.b>.5) {
		vec4 art;
		vec4 outflow=outlet_flow(water_position,art);
		shared_sea_coverage=outlet_handoff(outflow,art);
		if (max(outflow.w,art.w)>.001) {
			float thread;
			vec3 ink=outlet_ink(outflow,art,pigment.rgb,thread);
			ALBEDO=mix(ALBEDO,ink,max(outflow.w*.62,art.w*.89));
			foam=mix(foam,thread*.12,max(outflow.w,art.w));
		}
	}
	float feather=1.-smoothstep(.88,1.0,edge);
	ALPHA=COLOR.a*max(transparency,foam*.81)*feather*(1.-saline*shared_sea_coverage);
	if(ALPHA<.003)discard;
}
