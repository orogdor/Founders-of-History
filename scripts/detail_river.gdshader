shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
#include "res://scripts/scene_place.gdshaderinc"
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
	// The bank mesh is coarse. Seen from above, the water lies over its corners, so
	// the smooth edge of the strip draws the shoreline; at eye level nothing moves.
	vec3 seen=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 to_eye=CAMERA_POSITION_WORLD-seen;
	float away=length(to_eye);
	VERTEX+=to_eye/max(away,.01)*clamp((away-30.)*.018,0.,3.2);
}
void fragment() {
	float edge=clamp(COLOR.r,0.,1.);
	// Stable underpainting; reach_water supplies bounded downstream advection.
	// Multiplying a turning tangent by elapsed session time eventually stretched
	// the painted texture over curved channels and produced crawling highlights.
	vec4 pigment=texture(painted_water,water_position*.23);
	float foam;
	ALBEDO=reach_water(pigment.rgb,edge,water_position,vec3(UV2,COLOR.g),downstream,fwidth(water_position),foam);
	float pixel=max(length(dFdx(water_position)),length(dFdy(water_position)));
	if(COLOR.b>.5)ALBEDO=mix(ALBEDO,river_surface(water_position,downstream,edge,.35+UV2.x,founders_wind.w,pixel),.66*(1.-foam));
	vec3 world=ground_place((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	ALBEDO=mix(ALBEDO,vec3(.80,.86,.88),rain_rings(world.xz,founders_wind.w)*.55);
	float transparency=0.95-0.40*pow(edge,3.2)-COLOR.g*.13;
	vec2 coast_uv=shore_uv*((marine_grid-1.)/marine_grid)+vec2(.5/marine_grid);
	float sea_depth=has_marine_shore ? -texture(marine_heights,coast_uv).r : -1.;
	// Without a mouth near by, only depth tells where the sea begins.
	float body=1.-smoothstep(.018,.42,sea_depth);
	if (COLOR.b>.5 && outlet_count>0) {
		vec2 current;
		vec4 mouth=outlet_water(water_position,current);
		if(mouth.y>-900.) {
			float near=smoothstep(-52.,-20.,mouth.y);
			ALBEDO=mix(ALBEDO,outlet_ink(water_position,current,mouth,edge),near*.85);
			foam*=1.-near;
			// Over a ford or a bar there is no sea surface to take over.
			if(has_marine_shore)body=max(outlet_strip(mouth),1.-smoothstep(.12,.62,sea_depth));
		}
	}
	// Lit like the sea beside it: one surface by day, at dusk and at night.
	float close_up=1.-smoothstep(.025,.20,length(fwidth(water_position)));
	vec2 ripple=sin(vec2(dot(water_position,vec2(17.,8.)),dot(water_position,vec2(-7.,21.)))+founders_wind.w*vec2(1.7,-2.1));
	ripple*=close_up*(.032+.046*foam);
	NORMAL=normalize((VIEW_MATRIX*vec4(ripple.x,1.,ripple.y,0.)).xyz);
	float grazing=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
	ALBEDO=mix(ALBEDO,vec3(.35,.50,.55),grazing*.42*(1.-foam));
	ROUGHNESS=mix(.42,.66,foam);SPECULAR=.30;METALLIC=0.;
	float feather=1.-smoothstep(.88,1.0,edge);
	ALPHA=COLOR.a*max(transparency,foam*.81)*feather*body;
	if(ALPHA<.003)discard;
}
