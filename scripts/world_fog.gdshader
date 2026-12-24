shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled;
// Unknown land is an old chart: paper, a few drawings and a torn, hand-washed edge
// where the explored country begins.
uniform sampler2D seen_linear : filter_linear, repeat_disable;
uniform sampler2D symbols : filter_nearest, repeat_disable;
uniform vec4 paper : source_color = vec4(0.80,0.72,0.57,1.0);
uniform vec4 lit : source_color = vec4(1.0);
uniform float block = 5.0;
varying vec2 map_pos;
float fog_hash(vec2 p) { vec3 v=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));v+=dot(v,v.yzx+33.33);return fract((v.x+v.y)*v.z); }
float fog_noise(vec2 p) {
 vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(fog_hash(i),fog_hash(i+vec2(1.0,0.0)),f.x),mix(fog_hash(i+vec2(0.0,1.0)),fog_hash(i+vec2(1.0,1.0)),f.x),f.y);
}
float stroke(vec2 p,vec2 a,vec2 b,float w) {
 vec2 ab=b-a;float t=clamp(dot(p-a,ab)/dot(ab,ab),0.0,1.0);
 return 1.0-smoothstep(w*.45,w,length(p-(a+t*ab)));
}
float peak(vec2 p,vec2 top,float size,float w) {
 vec2 l=top+vec2(-.62,1.0)*size,r=top+vec2(.70,1.0)*size;
 float m=max(stroke(p,l,top,w),stroke(p,top,r,w*1.25));
 for(int i=1;i<5;i++){float t=float(i)*.2;vec2 s=mix(top,r,t);m=max(m,stroke(p,s,s+vec2(-.20*t-.05,.30*(1.0-t)+.12)*size,w*.62));}
 return m;
}
float tree(vec2 p,vec2 at,float size,float w) {
 vec2 q=p-at;
 float crown=abs(length(q*vec2(1.0,.86))-.34*size);
 float m=1.0-smoothstep(w*.45,w,crown);
 m=max(m,stroke(p,at+vec2(0.0,.38*size),at+vec2(0.0,.80*size),w));
 return max(m,stroke(p,at+vec2(.10,-.12)*size,at+vec2(.18,.16)*size,w*.7));
}
float drawing(vec2 p,float kind,float w) {
 if(kind<.375){
  float m=0.0;
  for(int i=0;i<3;i++){float y=.38+float(i)*.13;float x=p.x+float(i)*.07;
   m=max(m,(1.0-smoothstep(w*.45,w,abs(p.y-y-.030*sin(x*31.0))))*step(.20+float(i)*.06,p.x)*step(p.x,.78-float(i)*.05));}
  return m;
 }
 if(kind<.625)return max(max(peak(p,vec2(.40,.26),.40,w),peak(p,vec2(.66,.42),.27,w)),peak(p,vec2(.20,.46),.21,w));
 return max(max(tree(p,vec2(.30,.42),.30,w),tree(p,vec2(.52,.34),.36,w)),tree(p,vec2(.72,.48),.27,w));
}
void vertex() { map_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }
void fragment() {
 vec2 cells=vec2(textureSize(seen_linear,0));
 vec2 tile=(map_pos+cells)*.5;
 float grain=length(fwidth(tile));
 // Explored tiles have alpha 0. A round average hides their corners.
 vec2 torn=vec2(fog_noise(tile*1.05)-.5,fog_noise(tile*1.05+17.0)-.5)*.75+vec2(fog_noise(tile*3.7+3.0)-.5,fog_noise(tile*3.7+9.0)-.5)*.28;
 float seen=0.0;
 for(int i=0;i<8;i++){float a=float(i)*.785398;seen+=1.0-texture(seen_linear,(tile+torn+vec2(cos(a),sin(a))*(i%2==0?.55:.95))/cells).a;}
 seen=(seen+2.0*(1.0-texture(seen_linear,(tile+torn)/cells).a))*.1;
 float fibres=fog_noise(tile*vec2(.9,3.4))*.5+fog_noise(tile*vec2(5.1,1.7)+9.0)*.3+fog_noise(tile*.13+5.0)*.6;
 vec3 sheet=paper.rgb*(.74+.20*fibres);
 sheet=mix(sheet,sheet*vec3(.80,.68,.50),smoothstep(.55,.85,fog_noise(tile*.075+40.0))*.45);
 vec2 spot=tile/block;
 float kind=texelFetch(symbols,ivec2(clamp(floor(spot),vec2(0.0),vec2(textureSize(symbols,0))-1.0)),0).r;
 vec3 ink=vec3(.115,.070,.032);
 if(kind>.1)sheet=mix(sheet,ink,drawing(fract(spot),kind,max(.016,grain/block*1.3))*.62*(1.0-smoothstep(.02,.10,seen)));
 // Faint sailing lines and a ruled frame around the edge of the known world.
 vec2 bearing=vec2(dot(tile,vec2(.866,.5)),dot(tile,vec2(-.5,.866)))/22.0;
 vec2 rule=abs(fract(bearing)-.5);
 sheet=mix(sheet,ink,(1.0-smoothstep(0.0,.0030+grain*.05,min(.5-rule.x,.5-rule.y)))*.13);
 float rim=min(min(tile.x,tile.y),min(cells.x-tile.x,cells.y-tile.y));
 float frame=max((1.0-smoothstep(.10,.22+grain,abs(rim-1.2))),(1.0-smoothstep(.03,.10+grain,abs(rim-1.75)))*.8);
 sheet=mix(sheet,ink,frame*.70);
 // The wash darkens towards the torn edge and then clears.
 float edge=smoothstep(.10,.34,seen);
 sheet=mix(sheet,sheet*vec3(.62,.50,.36),smoothstep(.0,.26,seen)*.85);
 ALBEDO=sheet*lit.rgb;
 ALPHA=1.0-edge;
}
