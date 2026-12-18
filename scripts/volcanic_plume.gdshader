shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
global uniform vec4 founders_wind;
uniform float phase_seconds = 0.;
varying float life;
varying float eruption;
void vertex() {
	float t=founders_wind.w;
	float clock=mod(t+phase_seconds,12600.);
	eruption=(1.-smoothstep(192.,240.,clock))*smoothstep(0.,12.,clock);
	life=fract(t*.095+UV2.x);
	float radius=(.09+.28*life)*(.68+eruption*1.35);
	vec3 origin=MODEL_MATRIX[3].xyz;
	float scale=length(MODEL_MATRIX[1].xyz);
	vec3 drift=vec3(founders_wind.x,0.,founders_wind.y)*life*life*.57;
	drift.x+=sin(19.*UV2.x+t*.46)*life*.039;
	vec3 center=origin+scale*(drift+vec3(0.,.77+life*(1.17+eruption*.95),0.));
	vec3 camera_plane=(INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y);
	POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(center+scale*radius*camera_plane,1.);
}
void fragment() {
	vec2 p=UV*2.-1.;
	float swirl=.07*sin(p.x*11.+life*8.)*cos(p.y*9.+life*9.);
	float density=1.-smoothstep(.17,.95,length(p)+swirl);
	float glow=(1.-smoothstep(.02,.33,life))*eruption;
	ALBEDO=mix(mix(vec3(.44,.40,.35),vec3(.69,.66,.59),life),vec3(.115,.087,.072),eruption*.8);
	ALBEDO+=vec3(1.,.28,.043)*glow;
	ALPHA=density*(1.-life)*(.34+.42*eruption);
}
