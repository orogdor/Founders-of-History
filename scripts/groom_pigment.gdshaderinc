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
		dye=mix(dye*.69+vec3(.071,.044,.032),vec3(.40,.31,.25),pale*.69);
	}
	vec3 shade=dye*vec3(.39,.36,.41)+vec3(.021,.014,.025);
	vec3 mid=dye*vec3(.97,.91,.86)+vec3(.025,.017,.014);
	vec3 light=dye*.78+vec3(.24,.18,.13);
	vec3 result=mix(shade,mid,smoothstep(.16,.76,paint.r));
	result*=1.-paint.b*.32;
	result=mix(result,light,paint.g*(brow?.41:.82));
	// A cool underpainting keeps dark locks readable against cap brims.
	vec3 glaze=vec3(.029,.023,.032);
	result+=glaze*(1.-smoothstep(.09,.38,result.r));
	result*=1.-.20*smoothstep(.35,.91,result.r);
	return pigment_to_renderer(result);
}

void light() {
	DIFFUSE_LIGHT += plane_irradiance(dot(NORMAL,LIGHT))*LIGHT_COLOR*ATTENUATION;
}
