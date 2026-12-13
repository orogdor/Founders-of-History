shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/character_palette.gdshaderinc"
uniform vec3 fibres=vec3(.75,.49,.21);
uniform vec3 cloth=vec3(.60,.17,.12);
uniform vec3 edging=vec3(.88,.70,.41);
uniform vec3 facing=vec3(.53,.60,.68);
uniform float sheen=.64;
uniform float wear=.25;

// Seamless, object-anchored working marks. Use filtered rather than binary
// scratches so that the detail fades away at battle camera distances.
float fleck(vec3 v) {
	v=fract(v*vec3(.1031,.11369,.13787));
	v+=dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float grain(vec3 v) {
	vec3 i=floor(v);
	vec3 t=fract(v);
	t=t*t*(3.-2.*t);
	vec3 x=vec3(1.,0.,0.);
	vec3 y=x.zxy;
	vec3 z=x.yzx;
	return mix(mix(mix(fleck(i),fleck(i+x),t.x),mix(fleck(i+y),fleck(i+x+y),t.x),t.y),
			mix(mix(fleck(i+z),fleck(i+x+z),t.x),mix(fleck(i+y+z),fleck(i+x+y+z),t.x),t.y),t.z);
}
// Alternate rows of rings. The regular pattern filters to the dark lining
// before it can sparkle at unit scale; no texture asset or extra draw.
float link_row(vec2 q,float width) {
	vec2 uv=fract(q)-.5;
	float radius=length(uv*vec2(1.,.86));
	float ring=1.-smoothstep(.069,.084+width,abs(radius-.323));
	return ring*clamp(.65+uv.y+uv.x*.38,0.,1.15);
}
void fragment() {
	vec3 p=vec3(UV,UV2.x);
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.)n=-n;
	NORMAL=n;
	vec3 w=COLOR.rgb;
	float horn=min(w.r,w.g);
	float leather=min(w.r,w.b);
	float crest=step(.02,min(min(w.r,w.g),w.b));
	float mail=step(.02,min(w.g,w.b))*(1.-crest);
	vec3 pigment=(w.r-horn-leather)*cloth+(w.g-horn)*edging+(w.b-leather)*facing;
	pigment+=horn*vec3(.98,.85,.66)+leather*vec3(.43,.24,.14);
	pigment=mix(pigment,fibres*w.r,crest);
	float metal=step(.02,w.g+w.b)*(1.-step(.01,w.r));
	float pixel=max(length(dFdx(p)),length(dFdy(p)));
	float close=1.-smoothstep(.0007,.0056,pixel);
	float patina=grain(p*vec3(16.,21.,17.))-.5;
	float mark=grain(p*vec3(60.,78.,67.))-.5;
	float dry=grain(p*vec3(122.,414.,153.))-.5;
	float scratch=sin((p.x+p.z)*220.+p.y*510.+mark*1.63);
	float hammered=(mark*.16+dry*.14+scratch*.011)*close+patina*.15;
	float pit=smoothstep(.35,.76,patina+.42*mark+dry*.34+.21*wear);
	float stroke=pow(max(0.,scratch),17.)*smoothstep(.08,.30,dry)*close;
	float ribbon=dot(n,normalize(vec3(-.72,.44,.53)));
	float roll=dot(n,normalize(vec3(.26,.26,.88)));
	float edge=pow(1.-clamp(dot(n,VIEW),0.,1.),2.);
	vec3 sky=mix(vec3(.64,.62,.62),vec3(.99,1.04,1.10),smoothstep(-.32,.68,n.y));
	vec3 warm=vec3(1.,.79,.52)*pow(max(0.,ribbon+hammered*.14),13.);
	vec3 soft=vec3(.66,.80,1.)*pow(max(0.,roll+hammered*.14),17.);
	// Shape the shine into two broad, hand-painted studio reflections rather
	// than adding white to every upward-facing surface.
	float belt=smoothstep(-.25,.04,n.y)*(1.-smoothstep(.04,.28,n.y));
	float cut=1.-smoothstep(.012,.036,abs(n.y-.20-mark*.07));
	float dark=1.-.21*belt+.09*cut;
	pigment*=1.+hammered*(.55+1.15*wear);
	vec3 painted=pigment*(sky+.085)*dark;
	painted+=(.094+.194*sheen)*(warm+soft*.72)+vec3(.13,.14,.155)*edge;
	painted+=vec3(.86,.95,1.)*stroke*(.025+.19*wear);
	painted=mix(painted,painted*vec3(.69,.78,.85),wear*smoothstep(-.30,.22,patina));
	painted*=1.-.52*wear*pit;
	pigment=mix(pigment,painted,metal);
	if(crest>.5) {
		float hair=sin(1375.*(p.x+p.z*.49)+10.*mark);
		pigment*=.97+.08*hair*close+.13*(roll-.15);
	}
	if(mail>.5) {
		vec2 q=vec2(atan(p.x,p.z)*11.45916,p.y*79.);
		float links=max(link_row(q,pixel*40.),link_row(q+.5,pixel*40.));
		pigment=facing*mix(.48,.23+.86*links,close)+vec3(.02,.025,.038);
	}
	ALBEDO=pigment_to_renderer(clamp(pigment,0.,1.));
	METALLIC=.26*metal;
	ROUGHNESS=mix(.76,clamp(.58-.29*sheen+.14*wear+.08*pit,.24,.84),metal);
	SPECULAR=mix(.24,.56,metal);
}
