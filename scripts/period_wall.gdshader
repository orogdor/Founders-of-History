shader_type spatial;
render_mode diffuse_burley;
#include "res://scripts/painted_relief.gdshaderinc"
#include "res://scripts/roof_weather.gdshaderinc"

uniform sampler2D relief : filter_linear_mipmap, repeat_enable;
uniform vec3 stone_wash = vec3(1.);
uniform vec3 wood_stain = vec3(1.);
uniform bool overview = false;
uniform vec2 courses = vec2(0.);
#include "res://scripts/curtain_cut.gdshaderinc"
uniform vec2 tile_courses = vec2(0.);
varying vec3 p;
varying vec3 n;
varying flat float medium;
varying flat float offset;
void vertex() {
	p = VERTEX;
	fit_curtain(VERTEX, NORMAL);
	n = NORMAL;
	medium = floor(COLOR.a * 255. + .5);
	offset = fract(dot(MODEL_MATRIX[3].xz + founders_origin, vec2(.167, .239)));
}

void fragment() {
	vec3 axis = abs(n);
	vec2 uv = axis.y > max(axis.x,axis.z) ? p.xz : (axis.x > axis.z ? p.zy : p.xy);
	bool wood = medium >= 1. && medium <= 3.;
	bool rock = medium < .5 || medium == 6.;
	bool metal = medium == 7.;
	if (medium == 1. || (medium == 3. && axis.y < .5)) uv = uv.yx;
	vec3 tint = wood ? wood_stain : (rock ? stone_wash : vec3(1.));
	vec3 pigment = COLOR.rgb * (wood ? .94 : .81);
	// The simplified Roman module bakes only the outer tile band. Carry
	// the same bond on the town side without adding distant triangles.
	if (overview && tile_courses.x > 0. && axis.y < .4 && p.z > .8) {
		float row = clamp(floor(p.y / tile_courses.x + .5), 1., tile_courses.y);
		float gap = abs(p.y - row * tile_courses.x);
		float band = 1. - smoothstep(.042,.104,gap);
		pigment = mix(pigment,vec3(.575,.27,.168),band);
		tint = mix(tint,vec3(1.),band);
	}
	if (!OUTPUT_IS_SRGB) {
		pigment = pow((pigment+vec3(.055))/1.055,vec3(2.4));
	}
	pigment *= tint;
	vec3 pos = ground_place((INV_VIEW_MATRIX * vec4(VERTEX,1.)).xyz);
	if (wood) {
		// Oak goes grey where sun and rain reach it and stays brown under cover. The far
		// model has no carving, so its boards and shingles are drawn here.
		float sun_side = clamp(axis.y * 1.1, 0., 1.);
		float stain = texture(relief, p.xz * .093 + vec2(p.y * .071, offset)).r;
		float grey = dot(pigment, vec3(.30, .58, .12));
		float bleached = clamp(.46 + .24 * sun_side + .55 * (stain - .5), 0., .82);
		pigment = mix(pigment, vec3(grey) * vec3(1.06, 1.02, .93), bleached);
		if (overview) {
			vec2 board = sun_side > .45 ? vec2(p.x / .27, p.z / .36) : vec2(uv.x / 1.9, uv.y / .24);
			float row = floor(board.y);
			board.x += .5 * mod(row, 2.) + offset;
			vec2 cell = vec2(floor(board.x), row);
			float tone = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.55);
			vec2 seam = abs(fract(board) - .5);
			float blur = 1. - smoothstep(.35, 1.1, max(fwidth(board.x) * .5, fwidth(board.y)));
			pigment *= mix(1., .74 + .46 * tone, .35 + .65 * blur);
			pigment *= 1. - .42 * blur * smoothstep(.40, .49, seam.y) - .22 * blur * smoothstep(.42, .49, seam.x);
			pigment *= .82 + .36 * texture(relief, uv * vec2(.51, .21) + offset).b;
		}
	}
	vec3 look = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).xyz;
	float up = look.y;
	float side_on = 1. - smoothstep(.45,.85,abs(up));
	// Weather in world metres, so that no two sections of a long wall look alike.
	vec2 face = vec2(pos.x + pos.z, p.y);
	float broad = weather_patch(face * vec2(.23,.31) + 3.7);
	float mid = weather_patch(face * vec2(1.7,1.3) + 9.1);
	float fine_patch = weather_patch(face * vec2(6.3,5.1));
	float rag = mid * .62 + fine_patch * .38;
	if (rock || medium == 4.) {
		pigment *= .84 + .30 * broad;
		// Every stone came from its own bed of the quarry.
		vec2 bond = courses.y > 0. ? uv / courses : uv / vec2(.6,.3);
		bond.x += .5 * mod(floor(bond.y),2.);
		float stone = weather_hash(floor(bond) + floor(offset * 97.));
		pigment *= mix(vec3(1.), mix(vec3(.80,.78,.77),vec3(1.13,1.09,1.0),stone), overview ? .55 : .42);
		// Rain washes soot and dust down from the coping.
		float run = weather_patch(vec2(face.x * 3.1, p.y * .23) + 21.);
		pigment *= mix(vec3(1.),vec3(.66,.65,.62), side_on * smoothstep(.55,.92,run + (rag - .5) * .3) * .62);
		// Pale and rust-coloured lichen on the sunny stones.
		float spots = smoothstep(.70,.80,weather_patch(face * 3.7 + 40.) * .55 + weather_patch(face * 11. - 7.) * .45);
		pigment = mix(pigment, mix(vec3(.42,.42,.31),vec3(.40,.27,.10),step(.62,weather_patch(face * .7 + 5.))) * (OUTPUT_IS_SRGB ? 1.35 : 1.), spots * .40);
	}
	if (!metal) {
		// Moss where it stays wet: the north face, ledges and the foot.
		float wet_side = .5 - .5 * look.z;
		float moss = smoothstep(.60,.88, rag * .62 + max(up,0.) * .20 + wet_side * .16 + (1. - smoothstep(0.,1.5,p.y)) * .24);
		float value = dot(pigment,vec3(.3,.59,.11));
		pigment = mix(pigment, vec3(.17,.20,.07) * (OUTPUT_IS_SRGB ? 1.55 : 1.) * (.42 + 1.15 * sqrt(value)), moss * (rock ? .58 : .38));
		// Earth thrown up by the rain ties the wall to its ground.
		float mud = side_on * smoothstep(.36,1.0, 1. - p.y / .95 + (rag - .5) * .75);
		pigment = mix(pigment, vec3(.20,.145,.092) * (OUTPUT_IS_SRGB ? 1.5 : 1.) * (.5 + .9 * sqrt(value)), mud * .70);
	}
	float dark = 1.-smoothstep(-.05, .86 + .18*sin(2.7*pos.x+pos.z),p.y);
	float texture_h = .5;
	if (!overview) {
		vec2 grain_uv = uv * (wood ? vec2(.51,.21) : vec2(.377,.39)) + vec2(offset);
		vec3 sample_h = texture(relief,grain_uv).rgb;
		vec3 fine = texture(relief,grain_uv*2.39+vec2(.21,.56)).rgb;
		vec3 detail = mix(sample_h,fine,.34);
		texture_h = wood ? detail.b : (medium == 6. ? detail.r : detail.g);
		float edge = smoothstep(.18,.84,texture_h);
		float patina = texture(relief,(p.xy+vec2(p.z*.71,offset))*.137).r;
		float gain = clamp(.625+.395*edge+.32*patina,.68,1.29);
		pigment *= OUTPUT_IS_SRGB ? gain : gain*gain;
		float fade = 1.-smoothstep(24.,46.,length(VERTEX));
		NORMAL = painted_relief(VERTEX,normalize(NORMAL),texture_h,(wood ? .012 : .021)*fade);
	} else if (courses.y>0. && axis.y<.4 && !wood && !metal) {
		vec2 block=vec2(uv.x/courses.x,uv.y/courses.y);
		block.x+=.5*mod(floor(block.y),2.);
		vec2 line=abs(fract(block)-.5);
		pigment*=1.-.24*smoothstep(.435,.49,max(line.x,line.y));
	}
	pigment *= mix(vec3(1.),vec3(.78,.80,.70),dark*.55);
	ALBEDO = roof_weather(pigment,texture_h,up,pos.xz - founders_origin);
	ROUGHNESS = metal ? .58 : .91 - .22*founders_rain*max(up,0.);
	METALLIC = metal ? .63 : 0.;
	SPECULAR = .21;
	AO = .84+.16*texture_h;
}
