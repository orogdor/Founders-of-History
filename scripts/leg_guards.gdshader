shader_type spatial;
render_mode diffuse_toon, specular_schlick_ggx;
#include "res://scripts/character_palette.gdshaderinc"
#include "res://scripts/costume_brushwork.gdshaderinc"
uniform vec3 tint;
uniform int style;
uniform int era;

float band(float dist,float radius,float px){
	return 1.-smoothstep(radius-px,radius+px,abs(dist));
}

void fragment(){
	// Both legs use mirrored coordinates: zero faces forward; positive
	// towards the outside. Keep buckles, stripes and cuffs off the seam.
	float x=UV.x;
	float u=abs(x);
	float y=UV.y;
	float px=clamp(.65*max(fwidth(x)*1.75,fwidth(y)),.003,.13);
	float detail=1.-smoothstep(.028,.107,px);
	float rim=min(y,1.-y);
	vec3 dye=mix(tint,vec3(.17,.135,.12),.19);
	vec3 trim=era==0?vec3(.68,.53,.355):vec3(.73,.55,.278);
	vec3 leather=vec3(.33,.209,.143);
	vec3 ink=vec3(.15,.105,.097);
	if(era==6){
		dye=mix(dye,vec3(.27,.295,.22),.48);
		trim=vec3(.55,.53,.415);
		leather=vec3(.225,.179,.146);
	}
	float sheen=0.;
	float face=1.-smoothstep(.19,.28,u);
	vec3 col=leather;
	if(style==0){
		// Tone-on-tone woven puttees with a continuous spiral and a tie.
		vec3 flax=mix(vec3(.54,.485,.36),dye,era==0?.21:.50);
		float turn=fract(5.*y-x+.28);
		col=flax*(.91+(.29*turn-.18*band(turn-.09,.06,px*3.))*detail);
		col=mix(col,dye,band(y-.87,.065,px));
		col=mix(col,trim,.84*band(y-.871,.011,px)*detail);
	}else if(style==1){
		// Two crossed ties hold down a russet panel with a dyed cuff.
		col=leather*(.70+.55*face);
		float crossband=abs(y-.491)-.364*sin(u*3.14159);
		col=mix(col,ink,band(crossband,.061,px));
		col=mix(col,mix(vec3(.535,.336,.191),trim,era==6?.86:.0),band(crossband,.036,px));
		col=mix(col,dye,band(y-.885,.059,px));
		float stud=length(vec2(x*1.72,y-.49));
		col=mix(col,ink,band(stud,.068,px));
		col=mix(col,trim,band(stud,.052,px));
		col=mix(col,leather,band(stud,.024,px)*detail);
	}else if(style==2){
		// A ridge and rolled rim on the front; dark laced backing.
		vec3 plate=era==1?vec3(.55,.36,.175):vec3(.365,.423,.498);
		float edge=u+.046*pow(1.-y,2.);
		float metal=1.-smoothstep(.236-px,.236+px,edge);
		col=leather*(.52+.48*band(rim-.21,.048,px));
		col=mix(col,plate*(.72+.38*face-.35*band(u-.128,.048,px*3.+.013)),metal);
		col+=vec3(.14,.125,.11)*band(u,.016,px+.011)*detail;
		col=mix(col,dye,band(edge-.21,.026,px));
		float border=y-.76-.655*u;
		col=mix(col,trim,band(border,.027,px)*metal);
		col=mix(col,trim,band(edge-.189,.006,px)*detail);
		float boss=abs(y-.637)+u*1.83;
		col=mix(col,ink,band(boss,.111,px));
		col=mix(col,trim,band(boss,.087,px));
		col=mix(col,dye,band(boss,.05,px)*detail);
		sheen=metal;
	}else{
		vec3 cloth=mix(vec3(.331,.334,.244),dye,era==5?.61:.18);
		float pad=band(u,.182,px)*band(y-.532,.31,px);
		float row=fract(4.5*y-.41*u);
		col=cloth*.66;
		col=mix(col,cloth*(1.16-.48*band(row-.1,.088,px*3.)*detail),pad);
		col=mix(col,dye,band(y-.889,.037,px));
		trim=vec3(.54,.51,.36);
	}
	col=mix(col,ink,band(rim,.055,px));
	col=mix(col,trim,band(rim-.069,.013,px)*detail);
	// Use the very same painted cloth/metal swatches as the parent boot
	// and coat. Wash out the brushwork when this occupies only a few pixels.
	int family=(style==2?4:(style==1?3:1));
	vec3 grain=fabric_marks(family,vec2(2.*x,y*1.46));
	vec3 brushwork=stroke_cell(style==2?10:6,vec2(.5+1.12*x,.06+.88*(1.-y)));
	float scratch=grain.r-.5;
	float shade=brushwork.r*.32-.36*scratch;
	float warm=brushwork.g*.29+brushwork.b*.17+grain.g*.23;
	vec3 worn=col*(1.-shade)+mix(vec3(.32,.23,.14),vec3(.37,.45,.52),sheen)*warm;
	col=mix(col,worn,detail);
	col*=.81+.15*face+.086*y;
	if(era==6 && style<2)col*=vec3(.72,.74,.72);
	ALBEDO=pigment_to_renderer(col);
	METALLIC=.28*sheen;
	ROUGHNESS=mix(.88,.365,sheen);
	SPECULAR=mix(.17,.55,sheen);
}
