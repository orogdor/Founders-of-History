shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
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
float loop_at(vec2 p,float r,float w) { return abs(length(p)-r)-w; }
float diamond(vec2 p,vec2 size) { return (dot(abs(p),1.0/size)-1.0)*min(size.x,size.y); }
float ray(vec2 p,vec2 a,vec2 b,float w,float v) {
	vec2 f=b-a;
	float t=clamp(dot(p-a,f)/dot(f,f),0.,1.);
	return length(p-a-t*f)-mix(w,v,t);
}
float sun(vec2 p) {
	float r=length(p);
	float a=abs(fract(atan(p.y,p.x+.00001)*1.27323954+.5)-.5)*.78539816;
	vec2 q=vec2(r*sin(a),r*cos(a));
	float long_petal=diamond(q-vec2(0.,.458),vec2(.090,.265));
	float short_petal=diamond(vec2(r*sin(.392699-a),r*cos(.392699-a)) - vec2(0.,.409),vec2(.037,.129));
	return min(min(long_petal,short_petal),loop_at(p,.241,.031));
}
float wing(vec2 p) {
	p.x=abs(p.x);
	float wings=ray(p,vec2(.115,.035),vec2(.475,.315),.080,.074);
	wings=min(wings,ray(p,vec2(.405,.296),vec2(.679,.39),.082,.006));
	wings=min(wings,ray(p,vec2(.232,-.044),vec2(.658,.211),.059,.010));
	wings=min(wings,ray(p,vec2(.233,-.176),vec2(.54,.028),.045,.007));
	wings=min(wings,diamond(p-vec2(0.,-.258),vec2(.125,.317)));
	wings=min(wings,diamond(p-vec2(0.,.252),vec2(.088,.185)));
	return min(wings,ray(p,vec2(.117,-.194),vec2(.303,-.465),.038,.004));
}
float knot(vec2 p) {
	// Three interlaced rings. Alternating cut-outs at the crossings.
	vec2 a=p-vec2(0.,.237);
	vec2 b=p-vec2(.20525,-.1185);
	vec2 c=p-vec2(-.20525,-.1185);
	float da=loop_at(a,.319,.051), db=loop_at(b,.319,.051), dc=loop_at(c,.319,.051);
	float loops=min(max(da,.039-db),min(max(db,.039-dc),max(dc,.039-da)));
	return min(loops,diamond(vec2(abs(p.x)-.478,p.y-.368),vec2(.062,.102)));
}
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
		float artwork=abs(abs(p.x)-.25)-.057;
		if(mark==1)artwork=sun(motif);
		else if(mark==2)artwork=wing(motif);
		else if(mark==3)artwork=knot(motif);
		float fade=1.-smoothstep(.76,.815,rim);
		float darkline=ink(artwork-.024,aa)*fade;
		float fill=ink(artwork,aa)*fade;
		paint=mix(paint,paint*.32,darkline);
		paint=mix(paint,leaf.rgb*(.95+.13*p.y),fill);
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
