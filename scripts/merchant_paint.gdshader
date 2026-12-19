shader_type spatial;
render_mode cull_back;
uniform vec4 heraldry : source_color;
uniform sampler2D stroke_map : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 local_position;

// Per-ship values use simulation time (including pauses), deployment,
// load remaining, and rowing effort. UV channels are baked in hulls.py.
instance uniform vec4 rig = vec4(0., 1., 1., 0.);

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c,s), vec2(-s,c));
}

void vertex() {
	local_position = VERTEX;
	int part = int(round(UV.x));
	float anchor = UV.y;
	float t = rig.x;
	float reef = (1.0 - rig.y) * 0.91;
	if (part == 1) {
		// Draw the fabric up to each yard, retaining small gathered folds.
		float drop = anchor - VERTEX.y;
		float angle = UV.x - 1.0;
		vec2 wind = vec2(-sin(angle), cos(angle));
		float belly = dot(wind, VERTEX.xz-vec2(0., UV2.x)) - 0.14;
		float gust = sin(2.6*t + 1.3*VERTEX.x + 2.7*drop);
		float fold = sin(8.0*drop + 0.5*VERTEX.x);
		VERTEX.xz += wind * ((0.065*rig.y*gust + 0.055*reef*fold)*smoothstep(0.,0.6,drop) - reef*belly);
		VERTEX.y += reef*drop;
		NORMAL.yz = turn(0.1*gust + 0.32*reef*fold)*NORMAL.yz;
	} else if (part == 2) {
		VERTEX.y += reef*anchor;
	} else if (part == 3) {
		float end = max(0.,anchor - VERTEX.z);
		VERTEX.x += end * (0.17*sin(t*4.8-end*5.7)+0.04*sin(t*9.-end*6.));
		VERTEX.y += end * 0.048*cos(t*5.5-end*6.);
	} else if (part == 4 || part == 5) {
		// Every oar pivots at its own rowlock. Blades dip on the power
		// stroke and clear the water on the return.
		float side = sign(VERTEX.x);
		vec3 pivot = vec3(side*(part == 4 ? .818 : 1.39), part == 4 ? .488 : .52, anchor);
		float phase = t*(part == 4 ? 3.2 : 3.9);
		mat2 sweep = turn(-side * rig.w * .38*sin(phase));
		mat2 lift = turn(side * mix(.35,.07-.24*cos(phase),rig.w));
		VERTEX -= pivot;
		VERTEX.xy = lift * VERTEX.xy;
		VERTEX.xz = sweep * VERTEX.xz;
		VERTEX += pivot;
		NORMAL.xy = lift*NORMAL.xy;
		NORMAL.xz = sweep*NORMAL.xz;
	} else if (part == 9) {
		// Lean from the hips in time with the oar sweep.
		float lean = -.09 + rig.w*.31*sin(t*3.9);
		VERTEX.yz = turn(lean)*vec2(VERTEX.y-anchor,0.)+vec2(anchor,VERTEX.z);
		NORMAL.yz = turn(lean)*NORMAL.yz;
	} else if (part == 6) {
		// The lateen sail gathers along the sloping spar.
		float loose = max(0., -VERTEX.z - (1.35+1.37*(VERTEX.y-3.28)));
		VERTEX.z += loose*reef;
		VERTEX.x *= (1.-reef)*(1.+.15*sin(3.*t+VERTEX.z));
	} else if (part == 7 || part == 8) {
		// Each parcel has one threshold. Degenerate the whole parcel at
		// once, never slice across a barrel or an upper container.
		float visible = smoothstep(anchor, anchor+.035, rig.z);
		if (visible <= 0.) {
			VERTEX = vec3(0.);
		} else {
			VERTEX.y += .14*(1.-visible);
		}
	}
}

void fragment() {
	vec3 base = COLOR.rgb;
	// Only the cobalt pennants, canvas seams and containers carry team livery.
	float badge = smoothstep(.16, .40, base.b - max(base.r, base.g));
	base = mix(base, heraldry.rgb * (.62 + .61 * base.b), badge);
	vec2 uv = vec2(local_position.z + .42*local_position.x, local_position.y - .24*local_position.x);
	float grain = texture(stroke_map, uv * vec2(.52, 1.83)).g;
	ALBEDO = base * (.88 + .31*smoothstep(.02, .44, grain));
	ROUGHNESS = .78;
}
