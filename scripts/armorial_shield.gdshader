shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scripts/weave_house.gdshaderinc"
uniform sampler2D hide_paint : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D timber_paint : source_color, repeat_enable, filter_linear_mipmap;
uniform bool wood_face;
uniform bool pointed;
uniform vec4 tincture : source_color;
uniform vec4 border : source_color;
uniform vec4 leaf : source_color;
uniform vec4 metal : source_color;
uniform int mark;
uniform bool polished;

// Distances in local paint space. The contour coordinate in UV2 stays
// continuous around an oval or a pointed heraldic shield as well as a circle.
float ink(float d,float aa) { return 1.0-smoothstep(-aa,aa,d); }
void fragment() {
	vec2 p=UV*2.-1.;
	float rim=UV2.x;
	float zone=UV2.y;
	float aa=clamp(max(fwidth(p.x),fwidth(p.y))*.60,.002,.095);
	float ra=clamp(fwidth(rim)*.58,.001,.085);
	vec3 grain=texture(hide_paint,UV*vec2(1.33,1.64)).rgb;
	float tone=dot(grain,vec3(.30,.57,.13));
	vec3 timber=texture(timber_paint,UV*vec2(.73,.81)).rgb;
	float slat=abs(fract(p.x*3.25)-.5);
	timber*=1.-.43*ink(slat-.019,aa*2.7);
	vec3 pigment=metal.rgb;
	float gloss=polished?.28:.43;
	float metallic=.46;
	if(zone<.5) {
		// Split the field subtly, with a second colour below the inlay.
		vec3 paint=tincture.rgb*(.82+.24*smoothstep(-.92,.76,p.y));
		paint*=1.-.18*step(p.x,0.)+.06*step(.0,p.y);
		// Early boards are painted across the grain, leaving bare boards
		// where the end of each plank shows at the sides of the device.
		if(wood_face) {
			float stripe=1.-smoothstep(.405-aa,.405+aa,abs(p.x));
			paint=mix(timber*.94,paint*(.64+.90*timber.r),stripe);
			paint*=1.-.24*ink(slat-.018,aa*2.7);
		}
		vec2 motif=p*(pointed?1.19:1.);
		float fade=1.-smoothstep(.76,.815,rim);
		if(mark>0){
			// Opposed UV vertical axes: the raven's head faces up on both
			// the breast and the shield. The existing boards share this map.
			vec3 inlay=device_plate(float(mark-1),vec2(.5)+vec2(.626,-.626)*motif);
			vec3 badge=mix(paint,paint*.19,inlay.r);
			badge=mix(badge,border.rgb*(.54+.62*inlay.g),inlay.g);
			badge=mix(badge,leaf.rgb*(.29+.93*inlay.b),min(inlay.b*1.67,1.));
			paint=mix(paint,badge,fade);
		}else{
			// Unmarked, rank-and-file boards retain the two painted stripes.
			float stripe=abs(abs(p.x)-.25)-.057;
			paint=mix(paint,paint*.32,ink(stripe-.024,aa)*fade);
			paint=mix(paint,leaf.rgb*(.95+.13*p.y),ink(stripe,aa)*fade);
		}
		paint=mix(paint,border.rgb,ink(.822-rim,ra));
		float piping=ink(abs(rim-.807)-.010,ra)+ink(abs(rim-.885)-.010,ra);
		paint=mix(paint,leaf.rgb,clamp(piping,0.,1.)*.90);
		pigment=paint*(.72+.73*tone)*mix(1.,.52,smoothstep(.86,.95,rim));
		gloss=.79;
		metallic=.015;
	} else if(zone<1.5) {
		pigment=timber*.77;
		gloss=.89;
		metallic=0.;
	} else if(zone<2.5) {
		pigment*=.83+.41*tone;
	} else if(zone<3.5) {
		pigment*=.26+.26*tone;
		gloss=.55;
	} else if(zone<4.5) {
		pigment=mix(leaf.rgb,metal.rgb,.36)*(.96+.32*tone);
	} else {
		pigment=grain*.59;
		gloss=.85;
		metallic=.0;
	}
	ALBEDO=pigment;
	ROUGHNESS=gloss;
	METALLIC=metallic;
	SPECULAR=.38;
}
