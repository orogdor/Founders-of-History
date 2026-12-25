// Skin of orcs, goblins and trolls. COLOR: r hollows, g thin red skin, b mottling, a pale underside.
// UV: the human figure's own layout; UV2: place on the figure in human metres (x, y).
shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D relief_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D tone_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D paint_map : filter_linear_mipmap_anisotropic;
uniform sampler2DArray surface_maps : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_maps : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 uSkin = vec3(.30,.36,.16); uniform vec3 uShade = vec3(.17,.22,.10); uniform vec3 uPale = vec3(.46,.47,.27); uniform vec3 uRed = vec3(.36,.17,.11);
uniform vec3 uPaint = vec3(.42,.08,.05); uniform vec3 uInk = vec3(.05,.07,.06); uniform vec4 uMarks = vec4(0.); uniform float uTone = 2.2;
uniform float uGrain = 13.; uniform float uRough = 1.; uniform int uLayer = 3; uniform float uRelief = 1.; uniform float uMoss = 0.; uniform float uMud = 1.;
varying vec2 rest;
void vertex(){rest=UV2;}
void fragment(){
	vec3 s=texture(surface_maps,vec3(UV*uGrain,float(uLayer))).rgb;vec3 broad=texture(surface_maps,vec3(UV*uGrain*.17,13.)).rgb;
	vec3 n=texture(relief_map,UV).rgb;vec3 g=texture(normal_maps,vec3(UV*uGrain,float(uLayer))).rgb;
	float tone=dot(texture(tone_map,UV).rgb,vec3(.30,.55,.15))*uTone;
	float mottle=clamp(COLOR.b+.55*(broad.b-.5),0.,1.);
	vec3 c=mix(uShade,uSkin,smoothstep(.15,.75,mottle));c=mix(c,uPale,COLOR.a*.75);c=mix(c,uRed,COLOR.g*.62);
	c*=mix(1.,clamp(tone,.35,1.35),.75)*(.62+.62*s.r);
	vec4 p=texture(paint_map,UV);float worn=smoothstep(.18,.62,s.b*.6+broad.r*.7);
	float paint=clamp(dot(p.rgb,uMarks.xyz),0.,1.)*worn;c=mix(c,uPaint*(.55+.6*s.r),paint*.86);
	c=mix(c,uInk,clamp(p.a*uMarks.w,0.,1.)*.62);
	float up=clamp(NORMAL.y,0.,1.);
	float moss=uMoss*smoothstep(1.24,1.50,rest.y)*(1.-.75*smoothstep(1.56,1.66,rest.y))*smoothstep(.50,.72,broad.r+.35*(s.r-.5))*(1.-COLOR.a);c=mix(c,vec3(.075,.098,.036)*(.6+.9*s.r),moss*.8);
	float mud=uMud*(1.-smoothstep(.0,.42,rest.y+.18*(broad.b-.5)));c=mix(c,vec3(.10,.075,.05),mud*.55);
	c*=mix(.34,1.,COLOR.r)*1.72;c=mix(c,vec3(dot(c,vec3(.32,.56,.12)))*vec3(1.10,1.02,.84),.28);
	ALBEDO=c;ROUGHNESS=clamp((.50+.30*s.g+.12*moss-.10*COLOR.g)*uRough,.2,1.);SPECULAR=.38;AO=mix(.35,1.,COLOR.r);AO_LIGHT_AFFECT=.25;
	vec2 t=(n.xy*2.-1.)*uRelief+(g.xy*2.-1.)*.55;NORMAL_MAP=vec3(t*.5+.5,1.);NORMAL_MAP_DEPTH=1.;
	RIM=.18;RIM_TINT=.6;
}
