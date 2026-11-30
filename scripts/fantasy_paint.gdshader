shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D pigment : source_color, repeat_enable, filter_linear_mipmap;
uniform float frequency = 0.26;
uniform int glow_mode = 0;
varying vec3 point;
varying vec3 axis;
void vertex() {
	point=VERTEX;
	if (glow_mode==2) {
		float tip=clamp((VERTEX.y-15.)*.43,0.,1.);
		VERTEX.xz+=tip*vec2(.31*sin(TIME*4.2+VERTEX.z),.22*cos(TIME*5.7+VERTEX.x));
		VERTEX.y+=tip*.34*sin(TIME*6.2+VERTEX.x);
	} else if (glow_mode==3) {
		float phase=dot(MODEL_MATRIX[3].xz,vec2(.41,.72));
		VERTEX+=vec3(.32*sin(TIME+phase),.34*cos(TIME*1.6+phase),.19*cos(TIME+phase));
	}
	axis=abs(NORMAL);
}
void fragment() {
	vec3 w=pow(axis,vec3(3.0));
	w/=max(dot(w,vec3(1.0)),0.001);
	vec3 p=point*frequency;
	vec3 ink=texture(pigment,p.yz).rgb*w.x+texture(pigment,p.xz).rgb*w.y+texture(pigment,p.xy).rgb*w.z;
	float brush=smoothstep(.04,.55,dot(ink,vec3(.30,.57,.13)));
	ALBEDO=COLOR.rgb*(.62+.77*brush)+ink*.055;
	if (glow_mode>0) {
		ALBEDO=COLOR.rgb*.22;
		EMISSION=COLOR.rgb*(1.15+.12*sin(TIME*2.7+point.x));
	}
	ROUGHNESS=.9;
}
