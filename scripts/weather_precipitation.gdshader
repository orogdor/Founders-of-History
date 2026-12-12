shader_type spatial;
render_mode skip_vertex_transform, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float amount = 0.0;
uniform float snow = 0.0;
uniform float clock = 0.0;
uniform float daylight = 1.0;
global uniform vec4 founders_wind;

varying flat float flake;
varying flat float strength;
varying vec2 corner;

void vertex() {
	// Keep the falling paths anchored to the world when panning. A smaller
	// volume fills the foreground, even when walking between buildings.
	vec3 eye = INV_VIEW_MATRIX[3].xyz;
	float layer = COLOR.a;
	vec3 span = mix(vec3(23.,20.,23.), vec3(55.,46.,55.), layer);
	vec3 centre = eye - INV_VIEW_MATRIX[2].xyz * mix(9.5,26.,layer);
	vec3 low = centre - span * 0.5;
	float size_seed = UV2.x * UV2.x;
	float phase = COLOR.g * TAU;
	float gust = sin(clock * 0.87 + dot(VERTEX.xz,vec2(4.3,1.9)));
	// Sleet contains distinct flakes and raindrops. Never lerp velocities
	// multiplied by a long-running clock when temperature changes.
	float melt = snow - mix(0.035,0.965,COLOR.r);
	flake = step(0.,melt);
	float speed = mix(13. + 7. * COLOR.b, 0.72 + 0.89 * COLOR.b, flake);
	// Whole wraps every 1024 s protect sub-metre motion in older saves.
	float cycles = round(1024. * speed / span.y);
	vec3 p = VERTEX * span;
	p.y = low.y + mod(p.y - mod(clock,1024.) * (cycles / 1024.) * span.y - low.y, span.y);
	vec2 wind = founders_wind.xy;
	vec2 side = vec2(-wind.y,wind.x);
	float slope = mix(0.165 + 0.07 * COLOR.g, 0.39 + 0.24 * COLOR.b, flake);
	p.xz -= wind * slope * p.y;
	float roll = clock * (1.3 + COLOR.b * 1.8) + phase;
	if (flake > 0.5) {
		p.xz += wind * (gust * 0.94 + sin(roll) * 0.12) + side * (0.45 * sin(roll * 0.53) + 0.07 * cos(roll));
	} else {
		p.xz += wind * (gust * 0.46);
	}
	p.xz = low.xz + mod(p.xz - low.xz,span.xz);
	vec3 edge = abs(p - centre) / span;
	vec3 view = (VIEW_MATRIX * vec4(p,1.)).xyz;
	float depth = -view.z;
	float fade = 1. - smoothstep(0.405,0.50,max(edge.x,max(edge.y,edge.z)));
	fade *= smoothstep(1.6,4.6,depth) * (1. - smoothstep(34.,56.,depth));
	fade *= smoothstep(0.,0.033,abs(melt)) * smoothstep(0.,0.075,amount - UV2.y * 0.925);
	strength = fade * mix(0.69,1.,COLOR.b) * mix(1.,0.84,layer);
	corner = UV;
	float scale = clamp(depth / 16.,0.47,2.1);
	vec2 offset;
	if (flake > 0.5) {
		// The tilted outline tumbles; it remains round from above.
		float radius = (0.038 + 0.069 * size_seed) * scale;
		float cs = cos(roll);
		float sn = sin(roll);
		offset = mat2(vec2(cs,sn),vec2(-sn,cs)) * vec2(UV.x,UV.y * (0.84 + 0.16 * gust)) * radius;
		strength *= (0.91 + 0.09 * cs) * (0.83 + 0.17 * size_seed);
	} else {
		// Project gravity and wind together so streaks share a vanishing point.
		vec3 fall = mat3(VIEW_MATRIX) * vec3(wind.x*slope,-1.,wind.y*slope);
		vec2 trail = fall.xy + view.xy * (fall.z / max(depth,1.));
		vec2 across = vec2(-trail.y,trail.x) / max(length(trail),0.001);
		float width = (0.014 + 0.014 * size_seed) * scale;
		float half_length = (0.148 + 0.25 * UV2.x) * scale;
		offset = across * UV.x * width + trail * UV.y * half_length;
		strength *= 0.56 + 0.18 * size_seed;
	}
	VERTEX = view + vec3(offset * step(0.008,strength),0.);
}

void fragment() {
	float alpha;
	vec3 pigment;
	if (flake > 0.5) {
		// A broken, six-lobed rim around a softly lit ice crystal.
		float r2 = dot(corner,corner);
		float arms = abs(corner.x * (corner.x * corner.x - 3. * corner.y * corner.y));
		float crystal = r2 - arms * 0.48;
		float core = 1. - smoothstep(0.065,0.51,crystal);
		float halo = 1. - smoothstep(0.23,1.,r2);
		alpha = 0.54 * halo + 0.46 * core;
		pigment = mix(vec3(0.36,0.52,0.73),vec3(1.05,1.08,1.10),smoothstep(0.04,0.70,core));
	} else {
		float drop = corner.y * 0.5 + 0.5;
		float taper = 0.48 + 0.52 * drop;
		float edge = 1. - smoothstep(0.,taper,abs(corner.x));
		float bead = 1. - smoothstep(0.,0.12,abs(drop-0.8));
		alpha = edge * smoothstep(0.,0.55,drop) * (1. - smoothstep(0.8,1.,drop)) * (0.77 + 0.23 * bead);
		pigment = mix(vec3(0.64,0.76,0.90),vec3(0.89,0.94,1.),bead);
	}
	ALBEDO = pigment * mix(vec3(0.37,0.48,0.66),vec3(1.),daylight);
	ALPHA = alpha * strength;
}
