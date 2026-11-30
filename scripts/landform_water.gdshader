shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap;
uniform bool falling = false;
float noise1(float x){
	float i=floor(x), t=fract(x);
	return mix(fract(sin(i*127.1)*43758.5),fract(sin((i+1.)*127.1)*43758.5),t*t*(3.-2.*t));
}
void fragment(){
	if(falling && UV.y>=3.99){
		vec2 p=(UV-vec2(.5,4.5))*2.;
		float r=length(p);
		float grain=texture(pigment,p*.64+vec2(TIME*.06,-TIME*.11)).g;
		float ring=sin((r+.11*grain)*21.-TIME*3.1)*.5+.5;
		float foam=(.22+.53*ring+.19*grain)*(1.-smoothstep(.42,.98,r));
		ALBEDO=mix(vec3(.29,.55,.49),vec3(.83,.88,.79),foam);
		EMISSION=vec3(.1,.11,.10)*foam;
		ALPHA=foam*.81;
		ROUGHNESS=.57;
	}else if(falling && UV.y>=1.99){
		float h=UV.y-2.;
		vec2 d=vec2((UV.x-.5)*2.,(h-.28)*1.48);
		float eddy=texture(pigment,vec2(UV.x*1.3+TIME*.09,h*1.2-TIME*.22)).g;
		float plume=1.-smoothstep(.20,.99,length(d)+.44*(eddy-.4));
		ALBEDO=vec3(.69,.81,.77);
		EMISSION=vec3(.07,.08,.08)*plume;
		ALPHA=.30*plume*(1.-smoothstep(.53,1.,h))*smoothstep(0.,.11,h);
		ROUGHNESS=.9;
	}else if(falling){
		float u=UV.x, v=UV.y;
		float grain=texture(pigment,vec2(u*.8,v*.64-TIME*.38)).g;
		float stream=noise1(u*16.0+grain*1.7+.20*sin(v*19.-TIME*3.2));
		float fringe=min(u,1.-u);
		float edge=smoothstep(.0,.13,fringe+.028*sin(v*34.-TIME*3.7+u*7.));
		float fall=smoothstep(.16,.36,v)*(1.-smoothstep(.64,.8,v));
		float impact=smoothstep(.63,.76,v)*(1.-smoothstep(.82,.99,v));
		float turbulence=texture(pigment,vec2(u*2.7+v*.5,v*3.1-TIME*.52)).r;
		vec3 water=mix(vec3(.17,.37,.38),vec3(.47,.67,.67),grain);
		water=mix(water,vec3(.74,.87,.82),fall*(.45+.40*stream));
		water=mix(water,vec3(.88,.93,.85),impact*(.5+.47*turbulence));
		ALBEDO=water;
		EMISSION=water*(.12+.18*fall);
		ALPHA=edge*smoothstep(.0,.10,v)*(1.-smoothstep(.84,1.,v+.048*grain))*(.79+.17*stream);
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
