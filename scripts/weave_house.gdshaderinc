// Blender relief masters: RGB = tooled shadow, dyed recess, raised thread.
// Upper row: sun, wing, knot and yoke. Lower: four repeating woven borders.
// Filter inside each cell. Derive the mip level BEFORE wrapping the repeat,
// so the joined edge doesn't turn into a streak when the camera travels.
uniform sampler2D armour_plates : filter_linear_mipmap,repeat_disable;

vec3 house_sample(vec2 cell, vec2 st, float footprint) {
	float lod=clamp(log2(max(footprint*256.,1.)),0.,5.);
	float pad=exp2(ceil(lod))*(.5/256.);
	vec2 coord=(cell+clamp(st,vec2(pad),vec2(1.-pad)))*vec2(.25,.5);
	return textureLod(armour_plates,coord,lod).rgb;
}

vec3 device_plate(float tile, vec2 st) {
	float radius=max(abs(st.x-.5),abs(st.y-.5));
	vec2 span=fwidth(st);
	float within=1.-smoothstep(.465,.493,radius);
	if(within<=0.)return vec3(0.);
	return house_sample(vec2(tile,0.),st,max(span.x,span.y))*within;
}
