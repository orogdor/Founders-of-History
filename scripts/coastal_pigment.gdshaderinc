#ifndef FOUNDERS_COASTAL_PIGMENT
#define FOUNDERS_COASTAL_PIGMENT
global uniform float founders_coast_phase;

float coastal_band(vec2 p) {
	float s=founders_coast_phase;
	return p.x*0.009+p.y*0.005+2.15*sin(p.y*0.014+s)+1.25*sin(p.x*0.013-p.y*0.009+s*0.31)+s;
}

float coastal_bedrock(vec2 p) {
	float b=coastal_band(p);
	float near_ledge=min(abs(mod(b-4.0+4.5,9.0)-4.5),abs(mod(b-6.0+4.5,9.0)-4.5));
	return 1.0-smoothstep(.31,.69,near_ledge);
}

vec3 coastal_finish(int kind, vec3 sand, vec3 stone, float grain, float tide, float bedding) {
	if(kind==1) return stone*vec3(.84,.83,.81)*(.81+.38*grain);
	if(kind==2) return mix(vec3(.071,.060,.043),vec3(.20,.174,.122),tide)*(.84+.22*grain+.10*bedding);
	if(kind==3) return mix(vec3(.082,.087,.042),vec3(.213,.207,.104),grain*.46+tide*.54);
	if(kind==4) return mix(stone,vec3(.56,.53,.41),.57)*(.81+.23*bedding);
	if(kind==5) return sand*vec3(1.13,1.08,.89)*(.91+.13*bedding);
	if(kind==6) return stone*vec3(.75,.80,.86)*(.71+.31*bedding);
	if(kind==7) return mix(vec3(.12,.17,.067),vec3(.27,.28,.128),grain)*(.81+.21*tide);
	if(kind==8) return mix(stone*vec3(.87,.87,.86),sand,.22)*(.77+.38*grain);
	return sand*(.94+.075*bedding+.06*grain);
}

vec3 coastal_paint(vec2 atlas, vec3 sand, vec3 stone, float grain, float tide, float bedding) {
	float band=coastal_band(atlas);
	int left=int(mod(floor(band),9.0));
	float join=smoothstep(.31,.69,fract(band));
	return mix(coastal_finish(left,sand,stone,grain,tide,bedding),
		coastal_finish((left+1)%9,sand,stone,grain,tide,bedding),join);
}
#endif
