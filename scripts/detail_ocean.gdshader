shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/scene_place.gdshaderinc"
#include "res://scripts/ocean_paint.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/rain_rings.gdshaderinc"

uniform sampler2D ground_heights : filter_linear, repeat_disable;
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
uniform float grid_size=9.0;
uniform vec2 atlas_origin=vec2(0.);
varying vec2 atlas_position;
// Water dug out along quays and jetties: strokes in metres from the middle of the tile.
uniform int pool_count=0;
uniform vec4 pools[32];

float dredged(vec2 at) {
	float gap=1000.;
	for(int i=0;i<pool_count;i++) {
		vec2 run=pools[i].zw-pools[i].xy;
		float along=clamp(dot(at-pools[i].xy,run)/max(dot(run,run),.001),0.,1.);
		gap=min(gap,distance(at,pools[i].xy+run*along));
	}
	return 1.-smoothstep(3.,17.,gap);
}
#include "res://scripts/detail_outlet.gdshaderinc"

void vertex() {
	atlas_position=atlas_origin+VERTEX.xz/vec2(4.5,3.9);
	vec2 height_uv=UV*((grid_size-1.)/grid_size)+vec2(.5/grid_size);
	float depth=-textureLod(ground_heights,height_uv,0.).r;
	vec2 current;
	float fresh=outlet_water(atlas_position,current).x;
	VERTEX.y+=sea_surface_height(atlas_position,depth)*(1.-pack_ice(atlas_position).a)*(1.-fresh*.92);
}
void fragment() {
	vec2 height_uv=UV*((grid_size-1.)/grid_size)+vec2(.5/grid_size);
	float depth=-texture(ground_heights,height_uv).r;
	if(depth<=0.)discard;
	vec4 pigment=texture(painted_water,atlas_position*.125-sea_heading()*founders_wind.w*.023);
	vec2 current;
	vec4 mouth=outlet_water(atlas_position,current);
	float fresh=mouth.x;
	vec2 tilt;float foam;float shore;
	vec3 ink=sea_ink_with_outflow(atlas_position,depth,pigment.rgb,fresh*.94,tilt,foam,shore);
	// A dug basin takes the colour of deep water with a soft, uneven rim and no surf.
	float basin=pool_count>0 ? dredged((atlas_position-atlas_origin)*vec2(4.5,3.9)+(pigment.rg-.5)*9.) : 0.;
	// Do not make a nearly dry fragment opaque merely because a channel
	// passes behind it. Keep the undisturbed shoreline feather on both tiles.
	basin*=smoothstep(0.,.32,depth);
	if(basin>.002) {
		vec2 calm_tilt;float calm_foam;float calm_shore;
		vec3 deep=sea_ink_with_outflow(atlas_position,max(depth,1.12),pigment.rgb,fresh*.94,calm_tilt,calm_foam,calm_shore);
		ink=mix(ink,deep,basin);
		tilt=mix(tilt,calm_tilt*.6,basin);
		foam=mix(foam,calm_foam*.3,basin);
		shore=mix(shore,calm_shore,basin);
		depth=mix(depth,max(depth,1.12),basin);
	}
	if(fresh>.001) {
		ink=mix(ink,outlet_ink(atlas_position,current,mouth,1.-smoothstep(.0,.62,depth)),smoothstep(.02,.94,fresh));
		tilt*=1.-fresh*.72;
		foam*=1.-smoothstep(.12,.62,fresh);
	}
	vec4 ice=pack_ice(atlas_position);
	tilt*=1.-ice.a;
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(-tilt.x,1.,-tilt.y));
	NORMAL=painted_relief(VERTEX,NORMAL,pigment.a,.014*(1.-shore*.53));
	float grazing=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
	float absorption=mix(mix(.33,.96,smoothstep(.035,1.56,depth)),mix(.42,.95,smoothstep(.02,.50,depth)),fresh);
	// Cheap sky reflection: low viewing angles pick up blue-grey sky on
	// the facing side of a swell, rather than a black horizontal cutout.
	// An albedo wash (not emission) keeps night and weather lighting intact.
	float sky=grazing*(.54-.25*shore)*(1.-foam*.82);
	ALBEDO=mix(ink,vec3(.35,.50,.55),sky);
	vec3 world=ground_place((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	ALBEDO=mix(ALBEDO,vec3(.78,.86,.88),rain_rings(world.xz,founders_wind.w)*.45*(1.-foam));
	ROUGHNESS=mix(.40,.63,max(shore*.73,foam));
	ALBEDO=mix(ALBEDO,ice.rgb,ice.a);
	ROUGHNESS=mix(ROUGHNESS,.84,ice.a);
	SPECULAR=.32;
	METALLIC=0.;
	ALPHA=max(ice.a,max(foam*.91,min(.97,absorption+grazing*.29)))*smoothstep(0.,.047,depth);
	// Up in the river its own strip carries the water, so the sea ends without a rim.
	if(mouth.y>-900. && mouth.y<0.)ALPHA*=mix(1.,smoothstep(0.,.42,depth)*smoothstep(-66.,-40.,mouth.y),smoothstep(-8.,-32.,mouth.y));
}
