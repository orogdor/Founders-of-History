shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/close_surface.gdshaderinc"

// UV.x identifies fabric (0), horizontal rails (1) and upright boards (2).
// The second component shifts the cut on each separate piece of timber.
varying vec2 fitted_uv;

void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(COLOR.rgb/12.92, pow((COLOR.rgb+vec3(.055))/1.055,vec3(2.4)),step(vec3(.04045),COLOR.rgb));
	}
	vec2 tangent = vec2(NORMAL.z,-NORMAL.x);
	tangent *= inversesqrt(max(.00001,dot(tangent,tangent)));
	vec2 panel = abs(NORMAL.y)>.75 ? VERTEX.xz : vec2(dot(VERTEX.xz,tangent),VERTEX.y);
	fitted_uv = (UV.x>1.5 ? panel.yx : panel)*vec2(.93,1.34)+vec2(UV.y,.67*UV.y);
}

void fragment() {
	vec4 field = UV.x>.5 ? TIMBER_FIELD : LIME_FIELD;
	float tooth = close_grain(fitted_uv,field,length(VERTEX));
	ALBEDO = worn_tint(COLOR.rgb,tooth,1.86);
	NORMAL = close_normal(VERTEX,normalize(NORMAL),tooth*.0018);
	AO = 1.-max(.0,-tooth)*.44;
	ROUGHNESS = clamp(.91-tooth*.38,.48,.99);
}
