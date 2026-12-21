shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scripts/close_surface.gdshaderinc"

#include "res://scripts/painted_relief.gdshaderinc"

// Independent UV islands sit inside the sixteen swatches. Alpha holds
// relief at the same scale as the baked grain, tooling and plaiting.
uniform sampler2D joinery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 timber_tone : source_color = vec3(1.);
uniform vec3 paint_tone : source_color = vec3(1.);

// Measure each assembled part after stretching the Blender module. The
// original atlas supplies its pigment. The second layer uses metre UVs.
varying vec2 part_coord;
void vertex() {
	vec3 axis = abs(NORMAL);
	vec2 side = vec2(NORMAL.z,-NORMAL.x);
	side *= inversesqrt(max(.00001,dot(side,side)));
	part_coord = axis.y>.76 ? VERTEX.xz : vec2(VERTEX.y,dot(VERTEX.xz,side));
}

void fragment() {
	vec4 paint = texture(joinery, UV);
	vec2 cell = floor(UV * 4.);
	bool metal = cell.y == 2.;
	bool stained = cell.y == 0. && cell.x < 3.;
	bool lacquer = (cell.y == 0. || cell.y == 3.) && cell.x == 3.;
	vec3 tone = stained ? timber_tone : (lacquer ? paint_tone : vec3(1.));
	float metres = length(VERTEX);
	float weight = 1. - smoothstep(8., 33., metres);
	// The pigment swatch can span a 2 m door or a 5 cm moulding.
	// Retain the stain but replace stretched lines with metre-scale fibres.
	if ((stained || lacquer) && metres < 10.) {
		vec2 safe_uv = (cell+clamp(fract(UV*4.),vec2(.09),vec2(.91)))*.25;
		vec4 pigment = textureLod(joinery,safe_uv,4.);
		paint = mix(paint,pigment,.78*(1.-smoothstep(3.,10.,metres)));
	}
	float depth = metal ? 0.0025 : (cell.y == 1. ? 0.012 : 0.006);
	NORMAL = painted_relief(VERTEX, normalize(NORMAL), paint.a, depth * weight);
	ALBEDO = paint.rgb * tone;
	AO = 1. - (1. - paint.a) * .19 * weight;
	ROUGHNESS = (metal ? .51 : .85) + .1 * (.5 - paint.a);
	METALLIC = metal ? .48 : .0;
	SPECULAR = metal ? .45 : .18;
	float timber = (stained || lacquer) ? 1. : 0.;
	vec4 field = mix(MINERAL_FIELD,TIMBER_FIELD,timber);
	// Rails use the horizontal oak swatch, door boards rotate its UVs.
	vec2 across = cell.x==1. || lacquer ? vec2(1.,0.) : vec2(0.,1.);
	float transverse = dot(UV,across);
	vec2 grain_axis = dFdx(part_coord)*dFdy(transverse) - dFdy(part_coord)*dFdx(transverse);
	vec2 coord = timber>.5 && abs(grain_axis.y)>abs(grain_axis.x) ? part_coord.yx : part_coord;
	float tooth = close_grain(coord*vec2(1.04,1.26)+cell*.37,field,metres);
	float pits = max(.0,-tooth);
	// A worn pigment on high fibres, darker iron at hammer marks.
	ALBEDO = worn_tint(ALBEDO,tooth,metal ? 1.02 : 1.95);
	ALBEDO += vec3(.059,.034,.013) * max(.0,tooth) * timber;
	NORMAL = close_normal(VERTEX,NORMAL,tooth*(metal ? .00092 : .00195));
	AO *= 1.-pits*.48;
	ROUGHNESS = clamp(ROUGHNESS-tooth*.42-(lacquer ? .12 : .0),.32,.97);
	SPECULAR += timber*.12;
}
