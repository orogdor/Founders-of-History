shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/close_surface.gdshaderinc"

uniform sampler2D swatches : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float palette = 0.0;

// The bottom three rows contain matching cloth, painted clay and carved panels.
// Move whole UV islands in the vertex stage. Each pixel samples just one tile.
void vertex() {
	float row = floor(UV.y * 8.0);
	if (row >= 5.0) {
		UV.y += (5.0 + mod(row - 5.0 + palette, 3.0) - row) * 0.125;
	}
}

void fragment() {
	vec3 base = texture(swatches, UV).rgb;
	vec2 tile = floor(UV * 8.0);
	bool hardware = (tile.y == 1.0 && tile.x < 2.0) || (tile.y == 4.0 && tile.x == 0.0);
	// The occlusion tint is stored in linear RGB by the Blender exporter.
	vec3 patina = COLOR.rgb;
	if (OUTPUT_IS_SRGB) {
		patina = sqrt(patina);
	}
	ALBEDO = base * patina;
	// The last swatch in the second row is reserved for glowing coals.
	EMISSION = (tile.y == 1.0 && tile.x == 7.0) ? base * 0.78 : vec3(0.0);
	ROUGHNESS = hardware ? 0.56 : 0.92;
	METALLIC = hardware ? 0.32 : 0.0;
	SPECULAR = hardware ? 0.42 : 0.14;
	float detail = close_grain(UV*5.6,hardware ? MINERAL_FIELD : (tile.y<1. ? TIMBER_FIELD : LIME_FIELD),length(VERTEX));
	ALBEDO = worn_tint(ALBEDO,detail,1.18);
	NORMAL = close_normal(VERTEX,normalize(NORMAL),detail*.0014);
	ROUGHNESS = clamp(ROUGHNESS-.29*detail,.3,1.);
}
