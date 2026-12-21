shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/close_surface.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"
uniform sampler2D craft : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 stain : source_color = vec3(1.);
void fragment() {
	vec4 paint = texture(craft, UV);
	vec2 tile = floor(UV * 4.);
	bool wood = (tile.y==3. && tile.x<2.) || (tile.y==1. && tile.x==3.);
	float proximity = 1. - smoothstep(7., 35., length(VERTEX));
	vec3 n = normalize(NORMAL);
	float depth = tile.y==2. ? .013 : .005;
	if(tile.y==3. && tile.x>=2.)paint.rgb*=vec3(.46,.395,.34);
	if(tile.y==2. && tile.x==0.)paint.rgb*=vec3(.57,.48,.41);
	ALBEDO = roof_weather(paint.rgb * (wood ? stain : vec3(1.)), paint.a,
		(INV_VIEW_MATRIX*vec4(n,0.)).y,(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xz);
	NORMAL = painted_relief(VERTEX,n,paint.a,depth*proximity);
	AO = 1.-(1.-paint.a)*.27*proximity;
	ROUGHNESS = tile.y==0. && tile.x==1. ? .56 : .87;
	SPECULAR = .22;
	float detail = close_grain(UV*4.8,wood ? TIMBER_FIELD : LIME_FIELD,length(VERTEX))*(1.-founders_snow*.78);
	ALBEDO = worn_tint(ALBEDO,detail,1.18);
	NORMAL = close_normal(VERTEX,normalize(NORMAL),detail*.0014);
	ROUGHNESS = clamp(ROUGHNESS-.29*detail,.3,1.);
}
