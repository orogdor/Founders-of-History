shader_type spatial;
render_mode cull_disabled,depth_draw_never,specular_schlick_ggx;
// Basins (falling 0) ripple outwards; the threads between them (falling 1) run down.
uniform float falling=0.;
float wave(vec2 p){return sin(p.x*7.+TIME*1.7)*sin(p.y*6.3-TIME*1.3)*.5+sin((p.x+p.y)*11.-TIME*2.6)*.25;}
varying vec3 spot;
void vertex(){spot=VERTEX;}
void fragment(){
	if(falling>.5){
		float edge=smoothstep(0.,.35,UV.x)*smoothstep(1.,.65,UV.x);
		float run=.5+.5*sin(UV.y*21.-TIME*13.+sin(UV.x*9.)*1.3);
		ALBEDO=mix(vec3(.62,.78,.84),vec3(.95,.98,1.),run);
		ALPHA=edge*(.32+.38*run)*COLOR.a;
		ROUGHNESS=.12;
	}else{
		float r=length(spot.xz);
		float ring=sin(r*16.-TIME*5.)*.5*smoothstep(.2,.9,r);
		vec2 tilt=vec2(wave(spot.xz+vec2(.05,0.))-wave(spot.xz),wave(spot.xz+vec2(0.,.05))-wave(spot.xz))*.55+spot.xz/max(r,.05)*ring*.035;
		NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(tilt.x,1.,tilt.y)),0.)).xyz);
		ALBEDO=mix(vec3(.10,.27,.31),vec3(.32,.52,.55),clamp(ring*.5+.35,0.,1.));
		ALPHA=.86;ROUGHNESS=.06;SPECULAR=.6;
	}
}
