shader_type spatial;
render_mode diffuse_burley, specular_disabled;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/pigment_light.gdshaderinc"
#include "res://scripts/character_palette.gdshaderinc"

uniform bool has_skin_normal=false;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D face_marks : filter_linear_mipmap,repeat_disable;
uniform sampler2D portrait_wash : filter_linear_mipmap,repeat_disable;
uniform float face_variant=0.0;
uniform bool young_face=false;
uniform bool has_detail_height = false;
uniform sampler2D skin_height : filter_linear_mipmap_anisotropic;
uniform sampler2D skin_map : filter_linear_mipmap_anisotropic;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec3 complexion = vec3(1.0);
// Midtone of the UV painting, expressed in the same color space as the sampled pigment.
const vec3 atlas_midtone = vec3(.75,.53,.34);

void fragment() {
	vec3 pigment = texture(skin_map, UV).rgb;
	vec3 luminance=vec3(.29,.57,.14);
	float value=dot(pigment,luminance)/dot(atlas_midtone,luminance);
	// Modulate value and chroma separately. Multiplying three independent
	// channel ratios turns the warm shadow of a child's eyelid violet.
	vec2 eyelid=vec2(abs(UV.x-.1845)-.050,UV.y-.171);
	float orbit=1.-smoothstep(.66,1.2,length(eyelid/vec2(.039,.030)));
	float chroma=mix(.92,mix(young_face?.27:.42,.79,smoothstep(.34,1.04,value)),orbit);
	vec3 detail=mix(vec3(value),pigment/atlas_midtone,chroma);
	// Keep the painted lips and facial planes, with softer ochre highlights.
	vec3 wash = mix(vec3(1.0), clamp(detail, vec3(0.075), vec3(1.72)), 0.94);
	float near_detail=1.-smoothstep(5.5,16.,length(VERTEX));
	float bristle=0.;
	vec3 marks=vec3(0.);
	vec3 portrait=vec3(0.);
	if(near_detail>.002){
		bristle=(texture(brush,UV*2.8).a-.5)*near_detail;
		if(UV.x<.375 && UV.y<.34375){
			marks=texture(face_marks,UV).rgb*near_detail;
			portrait=texture(portrait_wash,UV*vec2(1024./384.,1024./352.)).rgb*near_detail;
		}
	}
	// Warm broad planes under the eyes, then a smaller cool bounce and
	// a broken stroke on the cheekbone. Preserve each skin tone.
	float weathered=step(3.5,face_variant);
	float blush=young_face?.75:((face_variant==0. || face_variant==5.)?.62:.40);
	wash=mix(wash,max(wash,vec3(young_face?.66:.51)),orbit*.44);
	wash*=1.-portrait.r*vec3(.29,.25,.19);
	wash*=1.+portrait.g*vec3(.15,.16,.18);
	wash*=1.+portrait.b*blush*vec3(.09,-.19,-.13);
	vec3 skin=complexion*wash*(1.0+bristle*.105);
	skin*=mix(vec3(1.),vec3(1.055,.94,.89),marks.r*(young_face?.64:.44));
	skin*=1.-marks.g*(face_variant==1.0?.21:(face_variant==3.0 || face_variant==5.0?.11:0.));
	skin*=1.-marks.b*(young_face?0.:(face_variant==2.0?.12:.035+weathered*.21));
	// Soft roll-off in display pigment space also applies to the hands
	// and forearms. Avoid clipping the warm channel on sunlit planes.
	float lightest=max(skin.r,max(skin.g,skin.b));
	skin/=1.+.84*max(0.,lightest-.39);
	skin+=vec3(.017,.018,.024)*(1.-smoothstep(.15,.45,lightest));
	skin=mix(skin,vec3(dot(skin,luminance)),.052+weathered*.044);
	ALBEDO=pigment_to_renderer(skin);
	if(near_detail>.002){
		float depth=has_detail_height?texture(skin_height,UV).r:.5;
		vec3 n=NORMAL;
		if(has_skin_normal){
			vec3 tangent_normal=texture(skin_normal,UV).rgb*2.-1.;
			n=normalize(n+near_detail*.30*(TANGENT*tangent_normal.x+BINORMAL*tangent_normal.y));
		}
		NORMAL=painted_relief(VERTEX,n,depth+bristle*.05,near_detail*.003);
	}
	ROUGHNESS = 0.96;
}

void light() {
	DIFFUSE_LIGHT += plane_irradiance(dot(NORMAL,LIGHT))*LIGHT_COLOR*ATTENUATION;
}
