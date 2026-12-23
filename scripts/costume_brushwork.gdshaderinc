// Godot imports one 32-layer texture. Hardware generates each cut's mip
// chain independently, including the final one-pixel distant colour.
uniform highp sampler2DArray stroke_atlas : filter_linear_mipmap,repeat_enable;
uniform int uPlate=0;
uniform int brush_front=0;
uniform vec4 brush_cut=vec4(1.7857,0.,0.,0.);
uniform vec3 brush_shadow=vec3(.43,.48,.62);
uniform vec4 brush_raised=vec4(.30,.23,.145,1.);

vec3 stroke_cell(int cell, vec2 p) {
	vec2 rim=clamp(.5*fwidth(p),vec2(.5/256.),vec2(.49));
	return texture(stroke_atlas,vec3(clamp(p,rim,1.-rim),float(cell))).rgb;
}

vec3 fabric_marks(int surface,vec2 p) {
	return texture(stroke_atlas,vec3(p,float(16+surface))).rgb;
}

vec3 illustrate_costume(vec3 base,vec2 uv,vec3 channels,float px,int mat,float edge,float metal_zone,float detail) {
	int plate=abs(uPlate);
	int cloth_kind=int(brush_cut.w);
	// The historic mail image also contains the linen showing between
	// links. Reserve the cold metal accent for the links themselves.
	bool under_mail=mat==6 && metal_zone<.44;
	if(under_mail) cloth_kind=1;
	float x=uPlate<0?(channels.x-.5)*1.8:uv.x;
	float h=1.-channels.z;
	vec3 fold=vec3(0.);
	if(plate>0){
		float across=x*brush_cut.x+.5;
		vec2 pattern=vec2(across,h);
		// Paired armour plates need a local centre on each limb. The
		// shoulder-to-wrist axis is horizontal in the skinned bind pose.
		if(plate==16) pattern=vec2(h,(abs(x)-.15)/.60);
		else if(plate==17) pattern.x=(abs(x)-.11)*brush_cut.x+.5;
		else if(plate==18) pattern=vec2(h,fract(abs(x)*7.0));
		int reverse=int(brush_cut.y);
		float back=1.-smoothstep(.20,.80,channels.y);
		if(reverse==brush_front || back<.025) fold=stroke_cell(brush_front,pattern);
		else if(back>.975) fold=stroke_cell(reverse,pattern);
		else fold=mix(stroke_cell(brush_front,pattern),stroke_cell(reverse,pattern),back);
		if(brush_cut.z>.5){
			float arm=smoothstep(.22,.32,abs(x))*(1.-smoothstep(.45,.64,h));
			vec3 sleeve=stroke_cell(14,vec2(fract(abs(x)*2.12),h*1.35));
			fold=mix(fold,sleeve,arm);
		}
	}
	float fine=(1.-smoothstep(.006,.026,px))*detail;
	vec3 brush=vec3(.5,0.,.5);
	if(fine>.002){
		vec2 grain=uv*(cloth_kind==3?vec2(3.0,2.4):cloth_kind==4?vec2(2.1,2.7):vec2(3.8,3.8));
		brush=mix(brush,fabric_marks(cloth_kind,grain),fine);
	}
	float pigment=brush.r-.5;
	float shadow=clamp(fold.r*.99-max(-.32,pigment)*.30,0.,1.);
	float shine=clamp(fold.g*.93+fold.b*.23+brush.g*(cloth_kind==4?.25:.12),0.,1.);
	vec3 ground_shadow=under_mail?vec3(.51,.55,.63):brush_shadow;
	vec3 raised_pigment=under_mail?vec3(.25,.235,.195):brush_raised.rgb;
	shine*=brush_raised.w;
	if(cloth_kind==3) shine=clamp(shine+max(0.,pigment)*.35,0.,1.);
	if(cloth_kind==4) {
		float bronze=smoothstep(.05,.35,base.r-base.b);
		raised_pigment=mix(raised_pigment,vec3(.56,.39,.22),bronze);
	}
	vec3 dark=base*ground_shadow+vec3(.012,.008,.018);
	vec3 warm=base*(cloth_kind==4?1.12:1.04)+(1.-base)*raised_pigment;
	vec3 painted=mix(mix(base,dark,shadow),warm,shine);
	// A pressed edge has an ink wash just under its lip and reflected
	// light on the upper bead. Fade the narrow pair before it aliases.
	float resolved=(1.-smoothstep(.004,.016,px))*detail;
	if(resolved>.002 && edge<.019 && plate>0) {
		float width=cloth_kind==4?.0052:(cloth_kind==2?.0047:.0037);
		float valley=1.-smoothstep(0.,width+px*.60,edge);
		float crest=1.-smoothstep(.0008,.0023+px*.64,abs(edge-width*1.52));
		painted=mix(painted,dark,valley*resolved*(cloth_kind==4?.51:.32));
		painted=mix(painted,warm,crest*resolved*(cloth_kind==4?.66:.26));
	}
	return painted*(1.+pigment*.18);
}
