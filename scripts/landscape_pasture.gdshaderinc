#ifndef FOUNDERS_LANDSCAPE_PASTURE
#define FOUNDERS_LANDSCAPE_PASTURE

// A shared map-space underpainting. One atlas unit spans 4.5 x 3.9 local
// metres. Both projections see the same broad patches, including across tiles.
float pasture_hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}
float pasture_noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(pasture_hash(i), pasture_hash(i + vec2(1., 0.)), f.x),
               mix(pasture_hash(i + vec2(0., 1.)), pasture_hash(i + 1.), f.x), f.y);
}
vec2 pasture_fields(vec2 atlas) {
    vec2 p = vec2(dot(atlas, vec2(.816, .578)), dot(atlas, vec2(-.578, .816)));
    p += vec2(sin(p.y * .043 + founders_coast_phase), cos(p.x * .034 - founders_coast_phase)) * 6.;
    // An open patch is tens of metres across, not a speckled mixture on every pixel.
    return vec2(pasture_noise(p * vec2(.052, .083) + 13.7),
                pasture_noise(p * vec2(.147, .095) + 39.4));
}
// Linear-light multipliers. Keep the range modest: units must still read on top.
// Keeping hue and value tied together avoids isolated yellow or near-black dots.
vec3 pasture_sunlight(float field_value) {
    return mix(vec3(.82, .98, 1.07), vec3(1.055, 1.015, .93), smoothstep(.19, .81, field_value));
}
// Ground colour follows the landform: a thin warm skin over the crest and a
// cooler, richer grass in the sheltered hollows. Applied after the painted
// textures so camera distance doesn't erase the transitions. Neither channel
// adds light or changes the existing biome's intrinsic palette.
vec3 pasture_drainage(vec3 pigment, float crest, float hollow, float grass) {
    vec3 drained = mix(vec3(1.), vec3(1.16, 1.035, .835), crest * grass);
    vec3 sheltered = mix(vec3(1.), vec3(.73, .90, .875), hollow * grass);
    return pigment * drained * sheltered;
}
#endif
