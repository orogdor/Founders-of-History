shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_schlick_ggx;
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D pattern : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pattern_height : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 dye : source_color = vec4(1.0);
uniform float pattern_weight = 0.45;
uniform vec4 finish = vec4(.94,0.,.18,.0025);
uniform float brush_scale = 1.0;
uniform vec2 offset;

void fragment() {
	vec3 cloth = texture(pattern, UV).rgb * dye.rgb;
	vec4 stroke = texture(pigment, UV * brush_scale + offset);
	float lightness = dot(stroke.rgb, vec3(0.28, 0.57, 0.15));
	float ridge = smoothstep(0.07, 0.49, lightness);
	vec3 shadow = cloth * vec3(0.56, 0.60, 0.78);
	vec3 highlight = cloth * vec3(1.62, 1.38, 1.16) + stroke.rgb * 0.22;
	ALBEDO = mix(mix(shadow, highlight, ridge), cloth, pattern_weight);
	float relief = mix(stroke.a, texture(pattern_height, UV).r, pattern_weight);
	NORMAL = painted_relief(VERTEX, FRONT_FACING ? NORMAL : -NORMAL, relief, finish.w);
	// Polished high points catch the light; recessed links keep their value.
	float crest = smoothstep(.30,.75,relief);
	ROUGHNESS = clamp(finish.x + (.46 - crest) * (.04 + .22 * finish.y),.25,1.);
	METALLIC = finish.y * mix(.65,1.,crest);
	SPECULAR = finish.z;
}
