shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"

#include "res://scripts/roof_weather.gdshaderinc"

uniform sampler2D painted_reed : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
 vec4 reed = texture(painted_reed, UV);
 ALBEDO = reed.rgb * vec3(0.91, 0.94, 1.0);
 float near_roof = 1.0 - smoothstep(25.0, 76.0, length(VERTEX));
 float ridge = smoothstep(0.28, 0.73, reed.a);
 float upward = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
 ALBEDO = roof_weather(ALBEDO, reed.a, upward, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
 NORMAL = painted_relief(VERTEX, NORMAL, reed.a, 0.034 * near_roof);
 AO = 1.0 - (1.0 - ridge) * near_roof * 0.14;
 ROUGHNESS = mix(0.98, 0.89, ridge * near_roof) - 0.23 * founders_rain * smoothstep(0.18, 0.72, upward);
 SPECULAR = 0.13;
}
