// All artist swatches and saved tailor dyes are expressed in display RGB.
vec3 pigment_to_renderer(vec3 colour) {
	vec3 c=clamp(colour,vec3(0.),vec3(1.));
	return OUTPUT_IS_SRGB?c:mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(vec3(.04045),c));
}
