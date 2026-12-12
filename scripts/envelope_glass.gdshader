shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/painted_relief.gdshaderinc"

// The packed channel stores the local variation in pane thickness.
// Individual panes sit in the same cutout behind the mullions. A single
// sheet avoids coplanar translucent layers and excess draw calls.
uniform sampler2D pane : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 divisions = vec2(1.);
uniform vec3 tint : source_color = vec3(1.);
uniform float unevenness : hint_range(0.,1.) = 1.;

void fragment() {
	vec4 paint = texture(pane, UV * divisions);
	float near_weight = 1. - smoothstep(8., 35., length(VERTEX));
	float fresnel = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	float highlight = fresnel * .16 + .067 * (1.-UV.y);
	ALBEDO = paint.rgb * tint + vec3(highlight);
	NORMAL = painted_relief(VERTEX, normalize(NORMAL), paint.a, .004 * near_weight * unevenness);
	ROUGHNESS = .18 + .17 * unevenness;
	SPECULAR = .54;
	ALPHA = .61 + .15 * fresnel + .09 * (1.-paint.a);
}
