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
	vec4 pigment=texture(painted_water,atlas_position*.125-founders_wind.xy*founders_wind.w*.023);
	vec2 tilt;float foam;float shore;
	vec3 ink=sea_ink(atlas_position,depth,pigment.rgb,tilt,foam,shore);
	NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(-tilt.x*.71,1.,-tilt.y*.71));
	NORMAL=painted_relief(VERTEX,NORMAL,pigment.a,.0034);
	ALBEDO=ink;
	ROUGHNESS=mix(.52,.72,max(shore*.71,foam));
	SPECULAR=.24;
	METALLIC=0.;
}
