shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// A road keeps its true course. From afar it widens a little and moves along the
// line of sight, so that neither the ground nor the distance breaks it into dashes.
uniform vec4 surface : source_color = vec4(0.5,0.43,0.33,1.0);
uniform float map_width = 0.0;
uniform float paved = 0.0;

float road_hash(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float road_noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(road_hash(i),road_hash(i+vec2(1.0,0.0)),f.x),mix(road_hash(i+vec2(0.0,1.0)),road_hash(i+vec2(1.0,1.0)),f.x),f.y);}
varying vec2 ground;

void vertex() {
	VERTEX+=NORMAL*map_width;
	vec3 seen=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	ground=seen.xz;
	VERTEX+=normalize(CAMERA_POSITION_WORLD-seen)*(0.02+map_width*1.6);
	NORMAL=vec3(0.0,1.0,0.0);
}

void fragment() {
	float across=abs(UV.x*2.0-1.0);
	float wear=road_noise(ground*9.0)*.6+road_noise(ground*23.0)*.4;
	float body=1.0-smoothstep(.60,.80,across+(wear-.5)*.16*(1.0-paved));
	vec3 bed=surface.rgb*(.84+.32*wear);
	// Two wheel ruts on an earth road, a crown of slabs on a paved one.
	float rut=(1.0-smoothstep(.0,.16,abs(across-.34)))*(1.0-paved);
	bed*=1.0-.20*rut;
	vec3 verge=surface.rgb*vec3(.42,.40,.34);
	ALBEDO=mix(verge,bed*1.16,body);
	ALPHA=(1.0-smoothstep(.82,1.0,across))*mix(.62,.95,body);
	NORMAL=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
	ROUGHNESS=.96;SPECULAR=.1;
}
