shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap;
uniform bool falling = false;
float noise1(float x){
	float i=floor(x), t=fract(x);
	return mix(fract(sin(i*127.1)*43758.5),fract(sin((i+1.)*127.1)*43758.5),t*t*(3.-2.*t));
}
void fragment(){
	if(falling){
		float x=UV.x, y=UV.y;
		float wave=texture(pigment,vec2(x*1.8+y*.08,y*.38-TIME*.17)).g;
		float braid=x+.014*sin(y*5.+TIME*.49)+.017*wave;
		float line=.64*noise1(braid*27.)+.36*noise1(braid*73.+y*.7);
		float edge=smoothstep(.0,.12,min(x,1.-x)+.015*sin(y*17.+x*9.));
		float spray=smoothstep(.58,.78,y)*(1.-smoothstep(.83,1.16,y+.065*sin(x*29.)));
		float lip=1.-smoothstep(.012,.085,abs(y-.15-.02*sin(x*27.)));
		float strands=smoothstep(.35,.84,line)*(.34+.66*wave);
		vec3 current=mix(vec3(.09,.28,.265),vec3(.39,.60,.53),.53*strands+.31*wave);
		ALBEDO=mix(current,vec3(.73,.82,.73),clamp(spray*(.16+.63*line)+lip*.28+strands*.21,0.,.86));
		ALPHA=edge*smoothstep(-.28,-.04,y)*(1.-smoothstep(.71,1.15,y+.055*sin(x*28.)))*(.75+.19*line);
		ROUGHNESS=.46;
	}else{
		float r=length(UV),a=atan(UV.y,UV.x);
		float edge=r/(.85+.11*sin(a*3.)+.085*cos(a*5.)+.04*sin(a*8.+.5));
		float rip=texture(pigment,UV*vec2(1.6,2.1)+vec2(TIME*.006,0.)).g;
		vec3 deep=vec3(.064,.135,.13);
		vec3 shallow=vec3(.16,.21,.15);
		ALBEDO=mix(deep,shallow,smoothstep(.28,.92,edge))*(.9+.38*rip);
		float margin=edge+.034*sin(a*11.);
		float fringe=smoothstep(.76,.87,margin)*(1.-smoothstep(.88,.96,margin));
		ALBEDO=mix(ALBEDO,vec3(.20,.20,.125),fringe*(.29+.35*rip));
		ALPHA=.89*(1.-smoothstep(.84,1.03,margin));
		ROUGHNESS=.53;
	}
	SPECULAR=.26;
}
