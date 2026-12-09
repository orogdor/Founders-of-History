#ifndef FOUNDERS_MICRO_PATCH
#define FOUNDERS_MICRO_PATCH
// R grass crowns, G loose earth, B gravel. Linear heights, not color.
uniform sampler2D ground_micro_height : hint_default_white, repeat_enable, filter_linear_mipmap;
vec2 alternate_micro_frame(vec2 q){
    // A non-axis angle and different scale remove the one-tile repeat of
    // the dominant projection. Derivatives transform identically.
    return vec2(dot(q,vec2(.521,.854)),dot(q,vec2(-.854,.521)))*.824;
}
float micro_frame_weight(vec2 brush_point,vec2 pasture) {
    return smoothstep(.34,.66,pasture_noise(brush_point*.091+pasture*1.18));
}
vec3 sample_micro_fields(vec2 uv,vec2 dx,vec2 dy,float blend){
    vec2 offset=vec2(.375,.718);
    if(blend<=.001)
        return textureGrad(ground_micro_height,uv,dx,dy).rgb;
    vec3 b=textureGrad(ground_micro_height,alternate_micro_frame(uv)+offset,
                       alternate_micro_frame(dx),alternate_micro_frame(dy)).rgb;
    if(blend>=.999)
        return b;
    vec3 a=textureGrad(ground_micro_height,uv,dx,dy).rgb;
    return mix(a,b,blend);
}
#endif
