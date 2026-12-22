shader_type spatial;
// Coat, wool, hooves, horns, eyes and hair of the game's animals (made by tools/beasts).
// COLOR = coat (square root) and hollow shade, UV = (what it is, hair length), UV2.x = height of a fur shell,
// CUSTOM0 = place on the resting animal, TANGENT = the way the hair lies.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec3 tint=vec3(1.);
uniform vec3 patch_colour=vec3(.86,.83,.78);
uniform float patches=0.;      // share of the body in the second colour
uniform float patch_seed=0.;
uniform float fur=.01;         // longest hair, metres
uniform float wool=0.;         // 0 straight hair, 1 curls
uniform float wet=0.;
varying vec3 rest;
varying float shell;
varying float hair;
varying flat float kind;

void vertex(){
	rest=CUSTOM0.xyz;shell=UV2.x;hair=UV.y;kind=UV.x;
	if(shell>0.)VERTEX+=(NORMAL*(1.-.35*shell*(1.-wool))+TANGENT.xyz*shell*.75*(1.-wool))*hair*fur*shell;
}
float hash(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.x+p.y)*p.z);}
vec3 hash3(vec3 p){p=fract(p*vec3(.1031,.1030,.0973));p+=dot(p,p.yxz+33.33);return fract((p.xxy+p.yxx)*p.zyx);}
float value(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);}
void fragment(){
	vec3 c=COLOR.rgb*COLOR.rgb;float ao=COLOR.a;
	float view=clamp(dot(NORMAL,VIEW),0.,1.);
	int what=int(kind+.5);
	float pixel=length(fwidth(rest));
	if(what==0){
		c*=tint;
		if(patches>0.){
			float n=value(rest*3.1+patch_seed*17.3)*.62+value(rest*7.+patch_seed*5.1)*.26+value(rest*19.)*.12;
			c=mix(c,patch_colour,smoothstep(1.-patches-.012,1.-patches+.012,n+.10));
		}
		if(shell>0.){
			float fine=mix(430.,240.,wool);
			// strands never get thinner than a pixel: farther away they join into tufts
			fine/=exp2(ceil(max(0.,log2(pixel*fine*1.15))));
			vec3 q=rest*fine;
			if(wool>0.)q+=wool*5.*(vec3(value(rest*70.),value(rest*70.+7.),value(rest*70.+13.))-.5)*(1.+shell*2.);
			vec3 id=floor(q);vec3 r=hash3(id);
			float reach=mix(.55+.45*r.x,.40+.60*value(rest*34.),wool*.8);
			float thick=length(fract(q)-.5-(r-.5)*.5);
			if(shell>reach||thick>mix(.62,.86,wool)*(1.-.62*shell/reach))discard;
			float deep=clamp(fur*24.,0.,1.);
			c*=mix(mix(.95,.60,deep),1.12,shell)*(.88+.24*r.y);
			ao*=mix(.72,1.,shell);
		}else{
			// short hair seen on the body itself: fine lines running with the coat
			float line=value(vec3(rest.x*520.,dot(rest,vec3(0.,.75,.25))*180.,dot(rest,vec3(0.,.25,.75))*150.));
			float near=1.-smoothstep(.0012,.0055,pixel);
			c*=1.+near*(line-.5)*mix(.34,.55,wool);
			if(wool>0.){float curl=value(rest*62.+value(rest*24.)*3.);c*=1.+wool*(curl-.5)*.5*(1.-smoothstep(.006,.02,pixel));}
			if(hair>.3&&fur>.012)c*=mix(1.,.78,near*clamp(fur*24.,0.,1.));
		}
		ROUGHNESS=mix(.62,.95,clamp(fur*22.+wool,0.,1.));SPECULAR=mix(.36,.12,clamp(fur*22.+wool,0.,1.));
		RIM=.18+.25*clamp(fur*18.,0.,1.);RIM_TINT=.8;
	}else if(what==1){
		float grain=value(vec3(rest.x*90.,rest.y*320.,rest.z*90.));
		c*=.86+.28*grain;ROUGHNESS=.42;SPECULAR=.42;
	}else if(what==2){
		ROUGHNESS=.06;SPECULAR=.75;
		vec3 up=(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz;
		float gleam=pow(clamp(dot(reflect(-VIEW,NORMAL),normalize(up+vec3(.25,.2,.55))),0.,1.),60.);
		EMISSION=vec3(gleam*.55);
	}else if(what==3){
		float pores=value(rest*420.);
		c*=tint*.5+.5;c*=.88+.24*pores;ROUGHNESS=.38;SPECULAR=.45;
	}else{
		c*=tint;
		float strand=value(vec3(rest.x*700.,rest.y*40.,rest.z*700.));
		c*=.72+.56*strand;ROUGHNESS=.55;SPECULAR=.3;RIM=.2;RIM_TINT=.6;
		if(!FRONT_FACING)NORMAL=-NORMAL;
	}
	if(what==0||what==4)c=min(mix(vec3(dot(c,vec3(.3,.6,.1))),c,.86)*1.32+.004,vec3(.86));   // the world is lit harder than the workshop
	ALBEDO=c*mix(.55,1.,ao);
	AO=ao;AO_LIGHT_AFFECT=.35;
	ROUGHNESS=mix(ROUGHNESS,ROUGHNESS*.45,wet);ALBEDO*=1.-.3*wet;
}
