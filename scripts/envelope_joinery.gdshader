shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://scripts/painted_relief.gdshaderinc"

// Independent UV islands sit inside the sixteen swatches. Alpha holds
// relief at the same scale as the baked grain, tooling and plaiting.
uniform sampler2D joinery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 timber_tone : source_color = vec3(1.);
uniform vec3 paint_tone : source_color = vec3(1.);

void fragment() {
	vec4 paint = texture(joinery, UV);
	vec2 cell = floor(UV * 4.);
	bool metal = cell.y == 2.;
	bool stained = cell.y == 0. && cell.x < 3.;
	bool lacquer = (cell.y == 0. || cell.y == 3.) && cell.x == 3.;
	vec3 tone = stained ? timber_tone : (lacquer ? paint_tone : vec3(1.));
	float weight = 1. - smoothstep(8., 33., length(VERTEX));
	float depth = metal ? 0.0025 : (cell.y == 1. ? 0.012 : 0.006);
	NORMAL = painted_relief(VERTEX, normalize(NORMAL), paint.a, depth * weight);
	ALBEDO = paint.rgb * tone;
	AO = 1. - (1. - paint.a) * .19 * weight;
	ROUGHNESS = (metal ? .51 : .85) + .1 * (.5 - paint.a);
	METALLIC = metal ? .48 : .0;
	SPECULAR = metal ? .45 : .18;
}
