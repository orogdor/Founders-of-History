#ifndef FOUNDERS_MICRO_PATCH
#define FOUNDERS_MICRO_PATCH
// R grass crowns, G loose earth, B gravel. Linear heights, not color.
uniform sampler2D ground_micro_height : hint_default_white, repeat_enable, filter_linear_mipmap;

// A world-space triangle has three neighbouring brush impressions. Its vertices
// choose their own direction, size, UV phase and painted variant. Both adjacent
// triangles agree on the two impressions on each shared edge, even across chunks.
struct GroundStamps {
    vec3 weights;
    vec4 a;
    vec4 b;
    vec4 c;
};

vec4 micro_stamp(vec2 cell) {
    vec3 q=fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
    q+=dot(q,q.yxz+33.33);
    vec3 seed=fract((q.xxy+q.yzz)*q.zyx);
    float angle=6.2831853*seed.x;
    return vec4(vec2(cos(angle),sin(angle))*mix(.79,1.22,seed.y),
                seed.z,fract(seed.x*11.37+seed.y*7.13));
}

GroundStamps micro_stamps(vec2 world_brush) {
    // About 3 metres between neighbours: a recognisable tuft or stone should
    // change before its 4–7 m source image has repeated, not 30 metres later.
    vec2 grid=vec2(world_brush.x-.57735027*world_brush.y,
                   world_brush.y*1.15470054)*.32;
    vec2 origin=floor(grid), f=fract(grid);
    float upper=step(1.,f.x+f.y);
    vec3 bary=mix(vec3(1.-f.x-f.y,f.x,f.y),vec3(f.x+f.y-1.,1.-f.y,1.-f.x),upper);
    // Concentrate the blend so most pixels keep a crisp single impression.
    vec3 w=max(bary-vec3(.065),vec3(0.));
    w=w*w*w;
    GroundStamps s;
    s.weights=w/max(dot(w,vec3(1.)),.00001);
    s.a=micro_stamp(origin+vec2(upper));
    s.b=micro_stamp(origin+vec2(1.,0.));
    s.c=micro_stamp(origin+vec2(0.,1.));
    return s;
}

vec2 micro_turn(vec2 v,vec2 axis) {
    return vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
}

// Keep linear heights distinct from the source_color samplers: Godot
// Compatibility requires identical hints at every call to a sampler function.
vec3 micro_height_tap(vec2 uv,vec2 dx,vec2 dy,vec4 stamp) {
    return textureGrad(ground_micro_height,micro_turn(uv,stamp.xy)+stamp.zw,
        micro_turn(dx,stamp.xy),micro_turn(dy,stamp.xy)).rgb;
}
vec3 micro_height(vec2 uv,vec2 dx,vec2 dy,GroundStamps s) {
    vec3 col=vec3(0.);
    if(s.weights.x>0.) col+=s.weights.x*micro_height_tap(uv,dx,dy,s.a);
    if(s.weights.y>0.) col+=s.weights.y*micro_height_tap(uv,dx,dy,s.b);
    if(s.weights.z>0.) col+=s.weights.z*micro_height_tap(uv,dx,dy,s.c);
    return col;
}
vec4 micro_texture_tap(sampler2D art,vec2 uv,vec2 dx,vec2 dy,vec4 stamp) {
    return textureGrad(art,micro_turn(uv,stamp.xy)+stamp.zw,
        micro_turn(dx,stamp.xy),micro_turn(dy,stamp.xy));
}

vec4 micro_texture(sampler2D art,vec2 uv,vec2 dx,vec2 dy,GroundStamps s) {
    vec4 col=vec4(0.);
    if(s.weights.x>0.) col+=s.weights.x*micro_texture_tap(art,uv,dx,dy,s.a);
    if(s.weights.y>0.) col+=s.weights.y*micro_texture_tap(art,uv,dx,dy,s.b);
    if(s.weights.z>0.) col+=s.weights.z*micro_texture_tap(art,uv,dx,dy,s.c);
    return col;
}
#endif
