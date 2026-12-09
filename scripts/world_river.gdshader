shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/river_paint.gdshaderinc"
uniform bool high_water=false;
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;

varying vec2 river_world;
varying vec2 downstream;

void vertex() {
	river_world = VERTEX.xz;
	downstream=TANGENT.xz;
}

void fragment() {
	float edge = abs(UV.x * 2.0 - 1.0);
	float wave = sin(river_world.x * 17.0 + river_world.y * 11.0 + TIME * 0.8);
	wave += 0.45 * sin(river_world.x * 31.0 - river_world.y * 23.0 - TIME * 1.1);
	vec3 water = mix(vec3(0.1216,0.2941,0.3333),vec3(0.3686,0.5176,0.4),pow(edge,2.2)*0.85);
	vec4 pigment = texture(painted_water, river_world * 2.5 + vec2(-TIME * 0.022, TIME * 0.012));
	ALBEDO = mix(water, pigment.rgb, 0.19) * (0.97 + wave * 0.018);
	// Overview geometry is centered at the campaign midpoint. The UV2
	// origin is supplied by the mesh, also for non-default map dimensions.
	vec2 atlas=UV2;
	vec3 profile=vec3(COLOR.rg,high_water ? 0. : COLOR.b);
	ALBEDO=reach_water(ALBEDO,edge,atlas,profile,downstream,fwidth(atlas));
	NORMAL = painted_relief(VERTEX, NORMAL, pigment.a, 0.004);
	ALPHA = COLOR.a*(0.94-0.36*pow(edge,2.5)-profile.b*.11);
	ROUGHNESS = 0.14;
	METALLIC = 0.02;
}
