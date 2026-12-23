shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/ocean_paint.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/river_tone.gdshaderinc"

uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 world_center=vec2(0.);
uniform float atlas_view : hint_range(0.0,1.0) = 0.0;
varying float land_height;
varying float freshness; // share of river water, see river_mouth.gd
varying vec2 current;
varying vec2 atlas_position;

void vertex() {
	// Mesh colors are quantized. Keep shoreline elevation in a float UV.
	land_height=UV.x;
	freshness=UV.y;
	current=UV2;
	atlas_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xz*25.+world_center;
}
void fragment() {
	float depth=(.72-land_height)*.30;
	if(depth<=0.)discard;
	vec4 pigment=texture(painted_water,atlas_position*.125-sea_heading()*founders_wind.w*.023);
	vec2 tilt;float foam;float shore;
	// The plume thins out in long tongues instead of ending on a line.
	float frayed=.62*(sea_field(atlas_position*.085-founders_wind.w*.011)-.5)
	            +.55*(freshness>.001 ? current_marks(atlas_position,current,vec2(.06,.34),founders_wind.w*.012,31.)-.5 : 0.);
	float fresh=clamp(freshness+frayed*4.2*freshness*(1.-freshness),0.,1.);
	vec3 ink=sea_ink_with_outflow(atlas_position,depth,pigment.rgb,fresh*.94,tilt,foam,shore);
	foam*=1.-smoothstep(.12,.62,fresh);
	ink=mix(ink,river_tone(atlas_position,1.-smoothstep(.02,.52,depth)),smoothstep(0.,.72,fresh));
	tilt*=1.-fresh*.72;
	vec4 ice=pack_ice(atlas_position);
	tilt*=1.-ice.a;
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(-tilt.x*.71,1.,-tilt.y*.71));
	NORMAL=painted_relief(VERTEX,NORMAL,pigment.a,.0034);
	float sky=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),4.)*(.30-.10*shore);
	ALBEDO=mix(ink,vec3(.35,.50,.55),sky*(1.-foam*.82));
	ROUGHNESS=mix(.52,.72,max(shore*.71,foam));
	ALBEDO=mix(ALBEDO,ice.rgb,ice.a);
	ROUGHNESS=mix(ROUGHNESS,.84,ice.a);
	SPECULAR=.24;
	// A pixel that spans whole waves shows calm water, not a pattern of its own.
	float calm=smoothstep(.7,3.2,max(length(dFdx(atlas_position)),length(dFdy(atlas_position))));
	foam*=1.-calm;
	NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,calm*.92));
	ALBEDO=mix(ALBEDO,offshore_color(atlas_position,vec3(.03,.16,.25)),calm*.80);
	// A brighter coastal shelf separates land, passable shallows and open sea.
	float shelf=1.-smoothstep(.0,.42,depth);
	vec3 bright=mix(vec3(.022,.150,.255),vec3(.075,.41,.45),shelf)+ink*.55;
	ALBEDO=mix(ALBEDO,mix(bright,ALBEDO,max(ice.a,foam)),atlas_view*.70);
	METALLIC=0.;
	// The strategic ribbon of the river runs on into its mouth and fades there.
	ALBEDO=mix(ALBEDO,river_ribbon(atlas_position,current,1.-smoothstep(.0,.34,depth),founders_wind.w,length(fwidth(atlas_position))),smoothstep(.02,1.,fresh)*max(atlas_view,.72)*(1.-ice.a));
}
