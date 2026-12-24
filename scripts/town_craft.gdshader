shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"
uniform sampler2D town : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 stain : source_color = vec3(1.);
uniform vec3 wash : source_color = vec3(1.);
void fragment() {
	vec4 d=texture(town,UV);
	vec2 cell=floor(UV*4.);
	float id=(3.-cell.y)*4.+cell.x;
	vec3 tint=id<3.?stain:(id>=4.&&id<8.?wash:vec3(1.));
	vec3 n=normalize(NORMAL);
	vec3 world=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	float near=1.-smoothstep(8.,40.,length(VERTEX));
	float soil=1.-smoothstep(-.1,.58+sin(world.x*3.+world.z)*.07,world.y);
	if(id<3.){
		// Fences, racks and landings go grey in the open; only fresh ends stay ruddy.
		float grey=dot(d.rgb,vec3(.30,.58,.12));
		float turn=.5+.5*sin(world.x*.83+1.7*sin(world.z*.61));
		d.rgb=mix(d.rgb,vec3(grey)*vec3(1.10,1.02,.88),.46+.22*turn);
	}
	vec3 base=roof_weather(tint*d.rgb,d.a,(INV_VIEW_MATRIX*vec4(n,0.)).y,world.xz);
	ALBEDO=base*mix(vec3(1.),vec3(.73,.735,.60),soil*.72);
	ROUGHNESS=id==14.? .45 : .89;
	SPECULAR=.19;
	AO=1.-.39*near*(1.-d.a);
	if(id==15.) EMISSION=vec3(1.,.51,.086)*1.58;
	NORMAL=painted_relief(VERTEX,n,d.a,(id<4.?.008:.015)*near);
}
