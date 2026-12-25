// Eyes of the other peoples. UV runs from the middle of the pupil outwards.
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 uIris = vec3(.75,.32,.04); uniform vec3 uRim = vec3(.20,.05,.01); uniform vec3 uWhite = vec3(.62,.55,.38); uniform float uSlit = 0.; uniform float uSize = .56; uniform float uGlow = 0.;
void fragment(){
	vec2 p=(UV-.5)*2.;float r=length(p);float a=atan(p.y,p.x);float e=fwidth(r)+.004;
	float fibre=.72+.28*sin(a*34.+3.*sin(a*7.))*smoothstep(.10,.30,r);
	vec3 iris=mix(uIris*1.25,uRim,smoothstep(.45,1.,r/uSize))*fibre;
	vec3 white=mix(uWhite,vec3(.42,.12,.07),smoothstep(.70,1.05,r)*.7+.12*smoothstep(.55,.9,sin(a*11.+r*9.)));
	vec3 c=mix(white,iris,smoothstep(uSize+e,uSize-e,r));
	float pupil=mix(r/.21,length(p*vec2(6.2,1.9)),uSlit);c=mix(c,vec3(.008),smoothstep(1.+e*5.,1.-e*5.,pupil));
	c*=smoothstep(1.5,.55,r)*.75+.25;
	ALBEDO=c;ROUGHNESS=.09;SPECULAR=.75;EMISSION=iris*uGlow*step(r,uSize);
}
