shader_type spatial;
render_mode diffuse_burley, specular_disabled;
#include "res://scripts/painted_relief.gdshaderinc"

uniform bool has_skin_normal=false;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D face_marks : filter_linear_mipmap,repeat_disable;
uniform float face_variant=0.0;
uniform bool young_face=false;
uniform bool has_detail_height = false;
uniform sampler2D skin_height : filter_linear_mipmap_anisotropic;
uniform sampler2D skin_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec4 complexion : source_color = vec4(1.0);
// Midtone of the UV painting, expressed in the same color space as the sampled pigment.
uniform vec4 atlas_midtone : source_color = vec4(0.75, 0.53, 0.34, 1.0);

void fragment() {
	vec3 pigment = texture(skin_map, UV).rgb;
	vec3 detail = pigment / atlas_midtone.rgb;
	// Keep the painted lips and facial planes, with softer ochre highlights.
	vec3 wash = mix(vec3(1.0), clamp(detail, vec3(0.10), vec3(1.62)), 0.78);
	float bristle = texture(brush, UV * 2.8).a - 0.5;
	vec3 marks=texture(face_marks,UV).rgb;
	vec3 skin=complexion.rgb*wash*(1.0+bristle*.075);
	skin*=mix(vec3(1.),vec3(1.055,.94,.89),marks.r*(young_face?.64:.44));
	skin*=1.-marks.g*(face_variant==1.0?.34:(face_variant==3.0?.16:0.));
	skin*=1.-marks.b*(young_face?0.:(face_variant==2.0?.175:.045));
	ALBEDO=skin;
	float depth = has_detail_height ? texture(skin_height, UV).r : 0.5;
	float near_detail = 1.0 - smoothstep(5.5, 16.0, length(VERTEX));
	vec3 n=NORMAL;
	if(has_skin_normal && near_detail>.01){
		vec3 tangent_normal=texture(skin_normal,UV).rgb*2.-1.;
		n=normalize(n+near_detail*.30*(TANGENT*tangent_normal.x+BINORMAL*tangent_normal.y));
	}
	NORMAL = painted_relief(VERTEX,n,depth+bristle*.05,near_detail*.003);
	ROUGHNESS = 0.96;
}
