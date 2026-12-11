#include "res://scripts/character_palette.gdshaderinc"
#include "res://scripts/pigment_light.gdshaderinc"

uniform sampler2D locks : filter_linear_mipmap,repeat_disable;
uniform vec3 hair_dye = vec3(.24,.15,.09);
uniform bool brow=false;

vec3 lock_colour(vec3 paint){
	vec3 dye=hair_dye;
	if(brow) {
		// Silver and flaxen hair still cast a legible brow over the eye.
		float pale=smoothstep(.42,.82,dot(dye,vec3(.30,.58,.12)));
		dye=mix(dye*.77,vec3(.39,.32,.28),pale*.66);
	}
	vec3 shade=dye*vec3(.39,.36,.41)+vec3(.021,.014,.025);
	vec3 mid=dye*vec3(.97,.91,.86)+vec3(.025,.017,.014);
	vec3 light=dye*.78+vec3(.24,.18,.13);
	vec3 result=mix(shade,mid,smoothstep(.16,.76,paint.r));
	result*=1.-paint.b*.32;
	result=mix(result,light,paint.g*(brow?.41:.82));
	return pigment_to_renderer(result);
}

void light() {
	DIFFUSE_LIGHT += plane_irradiance(dot(NORMAL,LIGHT))*LIGHT_COLOR*ATTENUATION;
}
