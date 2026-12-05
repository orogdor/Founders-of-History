shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float texture_scale = 0.6;
uniform float neutralize = 0.85;
uniform float depth = 0.016;
uniform float weathering = 0.16;
uniform float material_roughness = 0.96;
uniform float metal = 0.0;
uniform float paving = 0.0;
uniform float distant_courses = 0.0;
varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
 local_position = VERTEX;
 local_normal = NORMAL;
}

void fragment() {
 vec3 weights = pow(abs(normalize(local_normal)), vec3(4.0));
 weights /= max(dot(weights, vec3(1.0)), 0.00001);
 vec3 p = local_position * texture_scale;
 vec3 color = texture(paint, p.zy).rgb * weights.x
            + texture(paint, p.xz).rgb * weights.y
            + texture(paint, p.xy).rgb * weights.z;
 float height = texture(relief, p.zy).r * weights.x
              + texture(relief, p.xz).r * weights.y
              + texture(relief, p.xy).r * weights.z;
 // Geometry supplies the joints. Grain keeps dressed blocks from inheriting
 // a second, incompatible brick grid from the painted material library.
 float grain = dot(color, vec3(0.299, 0.587, 0.114));
 color = mix(color, vec3(mix(0.24, 0.58, grain)), neutralize);
 float ground = 1.0 - smoothstep(-0.10, 1.37, local_position.y);
 float mottling = 0.72 + 0.28 * sin(local_position.x * 1.61 + sin(local_position.z * 2.4));
 vec3 soil = vec3(0.11, 0.095, 0.068);
 ALBEDO = mix(color * tint.rgb * COLOR.rgb, soil * tint.rgb, ground * weathering * mottling);
 // Large staggered flagstones on the walk, independent of the wall courses.
 vec2 flag = local_position.xz / vec2(1.15, 0.86);
 flag.x += mod(floor(flag.y), 2.0) * 0.5;
 vec2 joint = min(fract(flag), 1.0 - fract(flag));
 ALBEDO *= mix(1.0, mix(0.55, 1.0, smoothstep(0.008, 0.025, min(joint.x, joint.y))), paving);
 // The map silhouette uses shader joints instead of thousands of small stones.
 float course = local_position.y / 0.58;
 float along = mix(local_position.x, local_position.z, weights.x);
 vec2 block = vec2(along / 1.24 + mod(floor(course), 2.0) * 0.5, course);
 vec2 mortar = min(fract(block), 1.0 - fract(block));
 ALBEDO *= mix(1.0, mix(0.72, 1.0, smoothstep(0.008, 0.030, min(mortar.x, mortar.y))), distant_courses * (1.0 - weights.y));
 float detail = depth * (1.0 - smoothstep(25.0, 55.0, length(VERTEX)));
 NORMAL = painted_relief(VERTEX, normalize(NORMAL), height, detail);
 AO = mix(0.91, 1.0, smoothstep(0.08, 0.7, height));
 ROUGHNESS = material_roughness;
 METALLIC = metal;
 SPECULAR = 0.18;
}
