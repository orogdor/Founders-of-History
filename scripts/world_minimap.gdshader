shader_type canvas_item;
// The chart under the glass of the map corner: relief and coast where the realm has been,
// bare parchment beyond, and the borders of the realms drawn along the tiles.
uniform sampler2D land : filter_linear, repeat_disable;   // colour of the ground, alpha: 1 on land
uniform sampler2D water : filter_linear, repeat_disable;  // colour of the sea
uniform sampler2D veil : filter_linear, repeat_disable;   // 1 where explored
uniform sampler2D realm : filter_nearest, repeat_disable; // banner colour, alpha: 1 town land, less in the county
uniform vec4 view = vec4(0.0, 0.0, 1.0, 1.0);             // origin and size in tiles
uniform vec2 cells = vec2(220.0, 165.0);
uniform bool glass = true;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float grain(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec4 owner(vec2 tile) { return texelFetch(realm, clamp(ivec2(tile), ivec2(0), ivec2(cells) - ivec2(1)), 0); }

void fragment() {
	vec2 at = view.xy + UV * view.zw;
	float px = max(length(vec2(dFdx(at.x), dFdy(at.x))), 0.0001);   // tiles per pixel
	float speck = 0.6 * grain(at * 1.9) + 0.4 * grain(at * 5.1);
	vec2 wobble = (vec2(grain(at * 1.4), grain(at * 1.4 + 17.0)) - 0.5) * 0.7;
	vec4 ground = texture(land, at / cells);
	float shore = texture(land, (at + wobble) / cells).a;
	float isle = smoothstep(0.44, 0.56, shore);
	vec3 sea = texture(water, at / cells).rgb * (0.93 + 0.12 * speck);
	sea = mix(sea, vec3(0.46, 0.73, 0.75), smoothstep(0.02, 0.46, shore) * 0.55);
	vec3 c = mix(sea, ground.rgb * (0.88 + 0.24 * speck), isle);
	float line = abs(shore - 0.5) / max(fwidth(shore), 0.0001);
	c = mix(c, vec3(0.13, 0.17, 0.18), (1.0 - smoothstep(0.4, 1.5, line)) * 0.72);

	vec2 tile = floor(at); vec2 f = at - tile;
	vec4 own = owner(tile);
	float edge = 10.0;
	vec4 near = owner(tile + vec2(1.0, 0.0)); if (distance(near.rgb * step(0.1, near.a), own.rgb) > 0.02) edge = min(edge, 1.0 - f.x);
	near = owner(tile - vec2(1.0, 0.0)); if (distance(near.rgb * step(0.1, near.a), own.rgb) > 0.02) edge = min(edge, f.x);
	near = owner(tile + vec2(0.0, 1.0)); if (distance(near.rgb * step(0.1, near.a), own.rgb) > 0.02) edge = min(edge, 1.0 - f.y);
	near = owner(tile - vec2(0.0, 1.0)); if (distance(near.rgb * step(0.1, near.a), own.rgb) > 0.02) edge = min(edge, f.y);
	if (own.a > 0.1) {
		c = mix(c, own.rgb, own.a > 0.9 ? 0.46 : 0.26);
		float band = edge / px;
		c = mix(c, own.rgb * 0.45, 1.0 - smoothstep(2.6, 3.8, band));
		c = mix(c, min(own.rgb * 1.22 + 0.06, vec3(1.0)), 1.0 - smoothstep(1.5, 2.5, band));
	}

	float seen = smoothstep(0.34, 0.64, texture(veil, (at + wobble) / cells).r);
	vec3 paper = vec3(0.79, 0.70, 0.53) * (0.92 + 0.13 * speck + 0.05 * grain(at * vec2(0.35, 6.0)));
	c = mix(paper, c, seen);
	c *= 1.0 - 0.30 * (1.0 - abs(seen * 2.0 - 1.0));
	float d = distance(UV, vec2(0.5));
	if (glass) {
		c *= 1.0 - 0.50 * smoothstep(0.33, 0.5, d);
		c += vec3(0.10, 0.10, 0.09) * smoothstep(0.42, 0.0, distance(UV, vec2(0.33, 0.25)));
		COLOR = vec4(c, 1.0 - smoothstep(0.5 - fwidth(d) * 1.4, 0.5, d));
	} else COLOR = vec4(c, 1.0);
}
