shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/founders_wind.gdshaderinc"
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap;
uniform bool falling = false;
// Ponds on the campaign map mirror the open sky; 0 on the detail map.
uniform float open_light = 0.0;
float noise1(float x){
	float i=floor(x), t=fract(x);
	return mix(fract(sin(i*127.1)*43758.5),fract(sin((i+1.)*127.1)*43758.5),t*t*(3.-2.*t));
}
void fragment(){
	float time=founders_wind.w;
	if(falling && UV.y>=3.99){
		vec2 p=(UV-vec2(.5,4.5))*2.;
		float r=length(p);
		float grain=texture(pigment,p*.64+vec2(time*.061,-time*.089)).g;
		float wake=r+.12*grain+.05*sin(atan(p.y,p.x)*6.+r*7.);
		float pulse=sin(wake*22.-time*3.1)*.5+.5;
		float broken=smoothstep(.22,.62,grain)+.22;
		float ring=smoothstep(.52,.91,pulse)*broken;
		float heart=1.-smoothstep(.20,.80,r);
		float foam=(.11+.58*ring+.45*heart)*(1.-smoothstep(.57,1.05,r));
		ALBEDO=mix(vec3(.20,.45,.43),vec3(.77,.87,.82),foam);
		EMISSION=vec3(.076,.097,.088)*foam;
		ALPHA=foam*.86;
		ROUGHNESS=.57;
	}else if(falling && UV.y>=1.99){
		float h=UV.y-2.;
		vec2 d=vec2((UV.x-.5)*2.,(h-.28)*1.48);
		float bias=sin(time*.68+h*4.8)*.04*clamp(h,0.,1.);
		float eddy=texture(pigment,vec2(UV.x*1.68+time*.075,h*1.14-time*.23)).g;
		float diffusion=.78+.22*smoothstep(.29,.64,eddy);
		float plume=1.-smoothstep(.15,.98,length(d+vec2(bias,0.))+.38*(eddy-.40));
		ALBEDO=mix(vec3(.55,.70,.70),vec3(.79,.88,.84),diffusion*.72);
		EMISSION=vec3(.045,.065,.060)*plume;
		ALPHA=.35*plume*(1.-smoothstep(.51,1.0,h))*smoothstep(0.,.14,h)*diffusion;
		ROUGHNESS=.9;
	}else if(falling){
		float u=UV.x, v=UV.y;
		// In the near-vertical fall, shorter pigment strokes ride down
		// the sheet; subtle slow lateral motion belongs only at its fringe.
		float acceleration=(.74+.28*v)*v;
		float grain=texture(pigment,vec2(u*1.19,acceleration*.86-time*.38)).g;
		float turbulence=texture(pigment,vec2(u*2.7+v*.5,acceleration*4.0-time*.62)).r;
		float flute=noise1(u*16.6+grain*1.26+.18*sin(v*19.-time*2.32));
		float ribbons=smoothstep(.34,.77,flute*.58+grain*.42);
		float fringe=min(u,1.-u);
		float edge=smoothstep(.0,.13,fringe+.023*sin(v*34.-time*3.1+u*7.));
		float fall=smoothstep(.12,.34,v)*(1.-smoothstep(.66,.84,v));
		float impact=smoothstep(.59,.78,v)*(1.-smoothstep(.86,1.02,v));
		vec3 water=mix(vec3(.103,.263,.270),vec3(.39,.61,.62),.44+.56*grain);
		water=mix(water,vec3(.76,.88,.87),fall*(.34+.49*ribbons));
		water=mix(water,vec3(.90,.95,.89),impact*(.32+.58*smoothstep(.17,.61,turbulence)));
		ALBEDO=water;
		EMISSION=water*(.068+.147*fall);
		ALPHA=edge*smoothstep(.0,.10,v)*(1.-smoothstep(.85,1.,v+.037*grain))*(.80+.19*ribbons);
		ROUGHNESS=mix(.37,.63,max(impact,ribbons*.72));
	}else{
		float r=length(UV),a=atan(UV.y,UV.x);
		float edge=r/(.85+.11*sin(a*3.)+.085*cos(a*5.)+.04*sin(a*8.+.5));
		float rip=texture(pigment,UV*vec2(1.6,2.1)+vec2(time*.018,-time*.013)).g;
		vec3 deep=vec3(.061,.154,.153);
		vec3 shallow=vec3(.205,.260,.180);
		float shoal=smoothstep(.25,.98,edge);
		ALBEDO=mix(deep,shallow,shoal)*(.90+.28*rip);
		float margin=edge+.027*sin(a*11.+2.5*rip);
		float fringe=smoothstep(.75,.87,margin)*(1.-smoothstep(.89,.97,margin));
		float beat=.5+.5*sin(margin*26.+3.*rip-time*1.55);
		float glass=fringe*beat*smoothstep(.37,.72,rip);
		ALBEDO=mix(ALBEDO,vec3(.39,.47,.33),glass*.44);
		// From above a marsh pool is dark, reedy water that melts into its wet meadow.
		ALBEDO=mix(ALBEDO,mix(vec3(.085,.235,.225),vec3(.170,.290,.130),smoothstep(.10,.80,edge)),open_light*.92);
		NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz,open_light));
		ALPHA=.90*(1.-smoothstep(mix(.84,.35,open_light),mix(1.03,.98,open_light),margin));
		ROUGHNESS=.42+.17*shoal;
	}
	SPECULAR=.26;
}
