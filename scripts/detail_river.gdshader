shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded;
#include "res://scripts/river_paint.gdshaderinc"
uniform sampler2D painted_water : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 water_position;
varying vec2 downstream;
void vertex(){ // Only independent spring meshes (no atlas UV) need local coordinates.
 water_position=COLOR.b<.5 ? VERTEX.xz/vec2(4.5,3.9) : UV; downstream=TANGENT.xz; }
void fragment(){
 float flow=sin(water_position.x*0.84+water_position.y*0.43+TIME*0.8);
 flow+=0.45*sin(water_position.x*1.50-water_position.y*0.90-TIME*1.1);
 float edge=clamp(COLOR.r,0.0,1.0);
 vec3 deep=vec3(0.22,0.41,0.42),shallow=vec3(0.40,0.49,0.40);
 vec4 pigment=texture(painted_water,water_position*0.48+vec2(-TIME*0.026,TIME*0.011));
 ALBEDO=mix(mix(deep,shallow,pow(edge,2.2)*0.85),pigment.rgb,0.27)*(0.95+flow*0.035+pigment.a*0.05);
 ALBEDO=reach_water(ALBEDO,edge,water_position,vec3(UV2,COLOR.g),downstream,fwidth(water_position));
 ROUGHNESS=0.62;
 SPECULAR=0.25;
 ALPHA=COLOR.a*(0.94-0.36*pow(edge,2.5)-COLOR.g*0.11);
}
