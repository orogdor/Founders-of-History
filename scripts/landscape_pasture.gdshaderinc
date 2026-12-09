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
// More than one scale of coverage: bent damp runs crossing broad open
// grass, and thinner areas where the soil shows on a dry shoulder.
// Both renderers evaluate the same field in atlas coordinates.
vec3 pasture_cover_zones(vec2 atlas, vec2 pasture) {
    vec2 p = vec2(dot(atlas, vec2(.531,.847)), dot(atlas, vec2(-.847,.531)));
    vec2 seed = vec2(founders_coast_phase*.74, -founders_coast_phase*.38);
    p = p*vec2(.056,.097) + seed + (pasture-.5)*vec2(1.31,1.58);
    float catchment = pasture_noise(p + vec2(7.21,21.9));
    float shoulders = pasture_noise(p*vec2(1.73,1.27)+vec2(38.2,12.7));
    float breaks = pasture_noise(p*vec2(3.21,2.77)+vec2(15.6,4.7));
    float field = catchment*.58+shoulders*.29+breaks*.13;
    float damp = (1.-smoothstep(.24,.48,field));
    float dry = smoothstep(.49,.74,field)*(1.-damp);
    float soil = smoothstep(.49,.71,breaks*.57+shoulders*.43)*dry;
    return vec3(damp,dry,soil);
}

vec3 pasture_paint_patches(vec3 pigment, vec3 cover, float weight) {
    vec3 damp_ink=pigment*vec3(.69,.90,1.015)+vec3(.003,.010,.007);
    vec3 dried_ink=pigment*vec3(1.29,1.13,.77)+vec3(.047,.031,.009);
    vec3 soil_ink=pigment*vec3(.65,.57,.45)+vec3(.148,.087,.038);
    vec3 col=mix(pigment,damp_ink,cover.x*weight*.82);
    col=mix(col,dried_ink,cover.y*weight*.86);
    return mix(col,soil_ink,cover.z*weight*.83);
}
#endif
