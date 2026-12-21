shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/close_surface.gdshaderinc"
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"
uniform sampler2D painted_reed : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D craft : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.);
void fragment() {
	vec4 old = texture(painted_reed,UV);
	// Long fibres run up the slope. Independent scales avoid rows of identical bundles.
	vec2 p = UV*vec2(2.46,2.1);
	vec2 uv = vec2(.5,.75) + (.038+.924*abs(fract(p*.5)*2.-1.))*.25;
	vec4 strand = textureGrad(craft,uv,dFdx(p)*.23,dFdy(p)*.23);
	vec3 n = normalize(NORMAL);
	float level = 1.-smoothstep(15.,55.,length(VERTEX));
	float h = mix(old.a,strand.a,.38);
	vec3 base = (old.rgb * vec3(.34,.38,.42) + strand.rgb * vec3(.32,.33,.31)) * tint;
	ALBEDO = roof_weather(base, h, (INV_VIEW_MATRIX*vec4(n,0.)).y, (INV_VIEW_MATRIX*vec4(VERTEX,1.)).xz);
	NORMAL = painted_relief(VERTEX,n,h,.019*level);
	AO = 1.-(1.-h)*level*.32;
	ROUGHNESS = .95;
	SPECULAR = .11;
	float detail = close_grain(UV.yx*vec2(1.78,2.4),TIMBER_FIELD,length(VERTEX))*(1.-founders_snow*.94);
	ALBEDO = worn_tint(ALBEDO,detail,1.18);
	NORMAL = close_normal(VERTEX,normalize(NORMAL),detail*.0014);
	ROUGHNESS = clamp(ROUGHNESS-.29*detail,.3,1.);
}
