shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/ocean_paint.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/rain_rings.gdshaderinc"

uniform sampler2D ground_heights : filter_linear, repeat_disable;
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
uniform float grid_size=9.0;
uniform vec2 atlas_origin=vec2(0.);
varying vec2 atlas_position;
#include "res://scripts/detail_outlet.gdshaderinc"

void vertex() {
	atlas_position=atlas_origin+VERTEX.xz/vec2(4.5,3.9);
	vec2 height_uv=UV*((grid_size-1.)/grid_size)+vec2(.5/grid_size);
	float depth=-textureLod(ground_heights,height_uv,0.).r;
	vec4 art;
	float outflow=outlet_flow(atlas_position,art).w;
	VERTEX.y+=sea_surface_height(atlas_position,depth)*(1.-pack_ice(atlas_position).a)*(1.-max(outflow*.45,art.w*.87));
}
void fragment() {
	vec2 height_uv=UV*((grid_size-1.)/grid_size)+vec2(.5/grid_size);
	float depth=-texture(ground_heights,height_uv).r;
	if(depth<=0.)discard;
	vec4 pigment=texture(painted_water,atlas_position*.125-sea_heading()*founders_wind.w*.023);
	vec4 art;
	vec4 outlet=outlet_flow(atlas_position,art);
	float obstruction=max(outlet.w*.84,art.w*.99);
	vec2 tilt;float foam;float shore;
	vec3 ink=sea_ink_with_outflow(atlas_position,depth,pigment.rgb,obstruction,tilt,foam,shore);
	if(max(outlet.w,art.w)>.001) {
		float thread;
		vec3 current=outlet_ink(outlet,art,pigment.rgb,thread);
		ink=mix(ink,current,max(outlet.w*(.53+.22*art.x),art.w*.97));
		tilt*=1.-max(outlet.w*.44,art.w*.82);
		foam+=thread*.12*max(outlet.w,art.w);
		float meeting=outlet_mixing_ripple(outlet,art);
		ink=mix(ink,vec3(.39,.55,.49),meeting*.27);
		foam+=meeting*.12;
	}
	vec4 ice=pack_ice(atlas_position);
	tilt*=1.-ice.a;
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(-tilt.x,1.,-tilt.y));
	NORMAL=painted_relief(VERTEX,NORMAL,pigment.a,.014*(1.-shore*.53));
	float grazing=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.);
	float absorption=max(mix(.33,.96,smoothstep(.035,1.56,depth)),.91*art.w);
	// Cheap sky reflection: low viewing angles pick up blue-grey sky on
	// the facing side of a swell, rather than a black horizontal cutout.
	// An albedo wash (not emission) keeps night and weather lighting intact.
	float sky=grazing*(.54-.25*shore)*(1.-foam*.82)*(1.-art.w*.73);
	ALBEDO=mix(ink,vec3(.35,.50,.55),sky);
	vec3 world=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	ALBEDO=mix(ALBEDO,vec3(.78,.86,.88),rain_rings(world.xz,founders_wind.w)*.45*(1.-foam));
	ROUGHNESS=mix(.40,.63,max(shore*.73,foam));
	ALBEDO=mix(ALBEDO,ice.rgb,ice.a);
	ROUGHNESS=mix(ROUGHNESS,.84,ice.a);
	SPECULAR=.32;
	METALLIC=0.;
	ALPHA=max(ice.a,max(foam*.91,min(.97,absorption+grazing*.29)))*smoothstep(0.,mix(.047,.100,max(outlet.w,art.w)),depth)*outlet_handoff(outlet,art);
}
