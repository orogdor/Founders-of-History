shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"
uniform sampler2D town : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 stain : source_color = vec3(1.);
uniform vec3 wash : source_color = vec3(1.);
// Small stones and tool marks inside the modelled blocks, at one metre a repeat.
uniform sampler2D masonry : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying float above;
varying vec3 facing;
varying vec3 spot;
void vertex() {
	above=VERTEX.y;
	spot=ground_place((MODEL_MATRIX*vec4(VERTEX,1.)).xyz);
	facing=normalize((MODEL_MATRIX*vec4(NORMAL,0.)).xyz);
}
void fragment() {
	vec4 d=texture(town,UV);
	vec2 cell=floor(UV*4.);
	float id=(3.-cell.y)*4.+cell.x;
	vec3 tint=id<3.?stain:(id>=4.&&id<8.?wash:vec3(1.));
	vec3 n=normalize(NORMAL);
	vec3 world=ground_place((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
	float near=1.-smoothstep(8.,40.,length(VERTEX));
	float rag=weather_patch(vec2(world.x+world.z,world.y*.6)*2.7);
	float soil=1.-smoothstep(-.1,.42+.42*rag,above);
	if(id<3.){
		// Fences, racks and landings go grey in the open; only fresh ends stay ruddy.
		float grey=dot(d.rgb,vec3(.30,.58,.12));
		float turn=.5+.5*sin(world.x*.83+1.7*sin(world.z*.61));
		d.rgb=mix(d.rgb,vec3(grey)*vec3(1.10,1.02,.88),.46+.22*turn);
	}
	if(id>=4.&&id<8.){
		vec3 w=pow(abs(facing),vec3(3.)); w/=max(.001,w.x+w.y+w.z);
		vec3 g=texture(masonry,spot.zy*.62).rgb*w.x+texture(masonry,spot.xy*.62).rgb*w.z+texture(masonry,spot.xz*.62).rgb*w.y;
		float cut=dot(g,vec3(.30,.58,.12));
		float grey=dot(d.rgb,vec3(.30,.58,.12));
		// Quarried limestone weathers to grey; the pigment atlas painted it brick red.
		d.rgb=mix(d.rgb,vec3(grey)*vec3(1.10,1.0,.83),.72)*mix(.52,1.12,smoothstep(.10,.52,cut));
		d.rgb*=.86+.28*weather_patch(vec2(world.x+world.z,world.y*1.3)*.8);
		float moss=smoothstep(.55,.9,weather_patch(world.xz*1.7+world.y)*.55+max(facing.y,0.)*.30+soil*.35);
		d.rgb=mix(d.rgb,vec3(.10,.125,.045)*(.6+1.1*sqrt(grey)),moss*.55);
	}
	vec3 base=roof_weather(tint*d.rgb,d.a,(INV_VIEW_MATRIX*vec4(n,0.)).y,world.xz-founders_origin);
	ALBEDO=base*mix(vec3(1.),vec3(.58,.52,.40),soil*.80);
	ROUGHNESS=id==14.? .45 : .89;
	SPECULAR=.19;
	AO=1.-.39*near*(1.-d.a);
	if(id==15.) EMISSION=vec3(1.,.51,.086)*1.58;
	NORMAL=painted_relief(VERTEX,n,d.a,(id<4.?.008:.015)*near);
}
