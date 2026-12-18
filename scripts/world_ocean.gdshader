shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/ocean_paint.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 world_center=vec2(0.);
varying float land_height;
varying vec2 atlas_position;

void vertex() {
	// Mesh colors are quantized. Keep shoreline elevation in a float UV.
	land_height=UV.x;
	atlas_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xz*25.+world_center;
}
void fragment() {
	float depth=(.72-land_height)*.30;
	if(depth<=0.)discard;
	vec4 pigment=texture(painted_water,atlas_position*.125-sea_heading()*founders_wind.w*.023);
	vec2 tilt;float foam;float shore;
	vec3 ink=sea_ink(atlas_position,depth,pigment.rgb,tilt,foam,shore);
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
	METALLIC=0.;
}
