shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://scripts/character_palette.gdshaderinc"
#include "res://scripts/costume_brushwork.gdshaderinc"
uniform sampler2D armour_plates : filter_linear_mipmap,repeat_disable;
uniform vec3 face=vec3(.55,.61,.68);
uniform vec3 cloth=vec3(.19,.32,.26);
uniform vec3 edge=vec3(.89,.72,.44);
uniform int family=0; // steel, bronze, mail, hide, quilt
uniform int badge=0;
uniform int closure=0;
uniform int border=0;
uniform int lining=0;
uniform vec3 badge_drag=vec3(.5);
uniform bool mythic=false;
uniform float polish=.48;
uniform float wear=.12;

float ink_line(float d, float r, float px) {
	return 1.-smoothstep(max(0.,r-px),r+px,abs(d));
}

// A low-cost two-dimensional grain in the suit's bind coordinates.
float dapple(vec2 p) {
	vec3 v=fract(p.xyx*vec3(.1127,.1393,.1069));
	v+=dot(v,v.zxy+17.17);
	return fract((v.x+v.z)*v.y);
}
float patina(vec2 p) {
	vec2 uv=fract(p);
	uv*=uv*(3.-2.*uv);
	vec2 start=floor(p);
	return mix(mix(dapple(start),dapple(start+vec2(1.,0.)),uv.x),
		mix(dapple(start+vec2(0.,1.)),dapple(start+vec2(1.)),uv.x),uv.y)-.5;
}

// The same low-frequency knot or scroll follows a seam on the fitted
// material. y = 0 at the centre, +/- 1 at the two corded edges. Average the
// weave into a single dark stripe before its repeat falls below eight pixels.
float stroke(vec2 q, vec2 a, vec2 b) {
	vec2 da=q-a;
	vec2 dir=b-a;
	return length(da-dir*clamp(dot(da,dir)/max(.0001,dot(dir,dir)),0.,1.));
}
vec3 braid(vec3 ground, vec2 surface, float amount) {
	float y=surface.y;
	float soft=clamp(fwidth(y),.025,.55);
	float pixels=fwidth(surface.x);
	float visible=(1.-smoothstep(.20,.64,pixels))*amount;
	float cell=fract(surface.x)-.5;
	vec2 q=vec2(cell,y*.42);
	float thin=clamp(max(pixels,soft*.42),.016,.26);
	float full=1.-smoothstep(.07,.20,pixels);
	float path=2.;
	float shade=1.;
	if(border==1){
		float wave=.186*sin(cell*6.283185);
		float side=sign(cos(cell*6.283185));
		float under=abs(q.y+side*wave)+.077*(1.-smoothstep(.0,.14,abs(wave)));
		path=min(under,abs(q.y-side*wave));
		shade=1.-.39*step(under,path);
	}else if(border==2){
		// Inset meander; each end meets the next cell's return.
		vec2 m=abs(q);
		path=max(abs(m.y-.163),m.x-.30);
		path=min(path,max(abs(cell-.30),m.y-.163));
		path=min(path,max(abs(cell+.30),max(q.y-.163,-.043-q.y)));
		path=min(path,max(abs(q.y+.043),max(-cell-.30,cell-.086)));
		path=min(path,max(abs(q.y+.285),.215-m.x));
		path=min(path,max(abs(cell+.215),abs(q.y+.224)-.061));
	}else if(border==3){
		float curve=.13*sin(cell*6.283185);
		float stem=abs(q.y-curve);
		vec2 leaf=vec2(abs(cell)-.19,q.y*sign(cell)+.119);
		leaf.y+=leaf.x*.57;
		path=min(stem,max(0.,length(leaf*vec2(.55,1.))-.052));
		shade=.74+.26*step(0.,leaf.y);
	}else if(border==4){
		// A repeated fictional rune, split by a central notch.
		q.x=abs(q.x);
		float ray=stroke(q,vec2(.016,.195),vec2(.20,-.009));
		ray=min(ray,stroke(q,vec2(.016,-.195),vec2(.20,-.009)));
		ray=min(ray,stroke(q,vec2(.20,.0),vec2(.35,.15)));
		path=min(ray,stroke(q,vec2(.35,.15),vec2(.35,-.18)));
	}
	float field=1.-smoothstep(.93-soft,.93+soft,abs(y));
	float rim=ink_line(abs(y)-.84,.085,soft*.51);
	float line=1.-smoothstep(.045-thin*.65,.045+thin*.65,path);
	vec3 raised=edge*vec3(.95,.907,.86)*shade;
	vec3 glaze=mix(cloth*.50,ground*.56,.66);
	vec3 brocade=mix(glaze,raised,max(rim,mix(.27,line,full)));
	return mix(ground,brocade,visible*field*.93);
}

vec3 emblem(vec3 base, vec2 p, float visibility) {
	// Restrict the outer range as the device grows, so it remains on
	// the upper breast at every width, height and emblem size.
	float size=mix(.53,1.47,badge_drag.z);
	vec2 center=vec2(0.,1.326)+(badge_drag.xy-.5)*mix(vec2(.20,.204),vec2(.111,.084),badge_drag.z);
	vec2 st=vec2(.5)+(p-center)*vec2(5.35,-4.53)/size;
	float scale=length(st-.5);
	if(badge<=0 && mythic){
		vec2 uv=st-.5;
		float ray=atan(uv.y,uv.x);
		// An eight-point compass rose in two inlaid tones. A personal
		// device, when chosen, replaces only this central engraving.
		float spoke=abs(cos(ray*4.));
		float len=.126+pow(spoke,5.)*(.178+.05*cos(ray*4.));
		float aa=clamp(fwidth(scale),.002,.06);
		float field=1.-smoothstep(.295-aa,.295+aa,scale);
		float circle=ink_line(scale-.283,.009,aa)+ink_line(scale-.249,.005,aa);
		float star=1.-smoothstep(len-aa,len+aa,scale);
		float jewel=1.-smoothstep(.041-aa,.041+aa,scale);
		vec3 rose=mix(base,cloth*.66,field*.78);
		rose=mix(rose,edge*.90,circle);
		rose=mix(rose,edge*mix(.56,1.3,step(0.,sin(ray*8.))),star);
		return mix(base,mix(rose,cloth,jewel),visibility);
	}
	vec2 at=clamp(st,vec2(.012),vec2(.988));
	vec3 cuts=texture(armour_plates,vec2((at.x+float(badge-1))*.25,at.y)).rgb;
	float mask=1.-smoothstep(.465,.493,max(abs(st.x-.5),abs(st.y-.5)));
	vec3 col=mix(base,base*.29,cuts.r);
	col=mix(col,cloth*1.1,cuts.g);
	col=mix(col,edge*1.1,cuts.b);
	return mix(base,col,visibility*mask);
}

void fragment() {
	// Stable coordinates in the original outfit, never projected from the
	// screen: brush marks travel with the wearer and the moving arms.
	vec2 p=UV2;
	int zone=int(floor(COLOR.r*16.+.5));
	int part=zone==15?1:(zone>13?4:(zone>=9?0:zone));
	vec2 st=UV;
	float x=abs(p.x);
	float front=COLOR.b;
	float px=clamp(max(fwidth(p.x),fwidth(p.y)),.00045,.05);
	float detail=1.-smoothstep(.003,.017,px);
	float metal=family<=2?1.:0.;
	float tone=COLOR.g;
	vec2 sheet=part==1?vec2(st.x*.532,abs(p.x)):vec2(st.x*1.41,p.y);
	vec3 grain=fabric_marks(family<=2?4:(family==3?3:1),sheet*vec2(4.86,5.67));
	vec3 bloom=fabric_marks(3,(sheet*mat2(vec2(.86,.5),vec2(-.5,.86)))*vec2(8.43,6.42));
	float brush=grain.r-.5;
	float speck=grain.g;
	vec3 ink=face;
	if(zone==13){
		// Studded jack: a fitted textile face over the original cut.
		// Seams coincide with staggered rows of actual raised bosses.
		vec2 quilting=vec2(st.x*8.,(p.y-1.165)/.116);
		vec2 cross_line=abs(fract(vec2(quilting.x+quilting.y,quilting.x-quilting.y)+.5)-.5);
		float stitch=ink_line(min(cross_line.x,cross_line.y),.016,px*8.);
		ink=mix(face*.68,cloth*1.22,.84)*(1.-.44*stitch*detail);
		ink*=1.+.09*(cos(quilting.y*6.28318)*cos(quilting.x*6.28318));
		metal=.02;
	}else if(zone==15){
		ink=cloth*1.19;
		metal=.0;
	}
	if(zone==11){
		float ray=st.x*8.;
		float flute=abs(fract(ray)-.5);
		float fade=smoothstep(1.09,1.18,p.y)*(1.-smoothstep(1.414,1.50,p.y));
		float shadow=ink_line(flute,.050,fwidth(ray));
		float crest=ink_line(flute-.46,.028,fwidth(ray));
		ink*=1.+(.16*cos(ray*6.28318)-.44*shadow+.18*crest)*fade*detail;
	}
	if(zone==10) {
		// A recessed pair of dark holes above a coloured lacing knot.
		vec2 knot=vec2(abs(st.x-.5)-.20,st.y-.53);
		float hole=1.-smoothstep(.028,.075,length(knot));
		float lace=ink_line(knot.y,.020,fwidth(st.y))*(1.-smoothstep(.186,.23,abs(st.x-.5)));
		ink*=1.-hole*.75*detail;
		ink=mix(ink,edge,lace*.93*detail);
		ink*=1.-.30*smoothstep(.33,.51,abs(st.x-.5));
	}
	if(part<=2) {
		// Subtle reflected colours at the shoulders and sky-facing lip.
		float flow=sin(st.x*14.+st.y*2.7+brush*.5);
		ink*=.90+.04*flow+.032*sin(37.*p.y+10.*p.x);
		// Cool tempered steel, warmer copper, oiled hide and dyed linen.
		if(zone!=13 && zone!=15){
			if(family==0)ink*=vec3(.56,.60,.665);
			if(family==1)ink*=vec3(.92,.825,.73);
			if(family==3)ink*=vec3(.81,.76,.76);
			if(family==4)ink*=.80;
		}
		if(family==2 && zone<9) {
			// A staggered linked pattern rather than polished steel panels.
			vec2 cells=sheet*vec2(72.,95.);
			float resolved=detail*(1.-smoothstep(.15,.43,max(fwidth(cells.x),fwidth(cells.y))));
			cells.x+=mod(floor(cells.y),2.)*.5;
			vec2 q=fract(cells)-.5;
			q.x+=q.y*.21;
			float ring=length(q*vec2(1.05,.81))-.36;
			float loop=ink_line(ring,.090,.079);
			vec3 link=face*(.28+loop*(.83-q.y*.75));
			ink=mix(ink*.67,link,.9*resolved);
		}
		if(family==4) {
			// Quilting shadows are broad enough to read in the unit portrait.
			vec2 diamonds=fract(vec2(sheet.x+sheet.y,sheet.x-sheet.y)*13.);
			float seam=min(min(diamonds.x,1.-diamonds.x),min(diamonds.y,1.-diamonds.y));
			ink*=1.-.25*detail*ink_line(seam,.039,px*9.);
		}
		if(part==0) {
			float seam=ink_line(x,.00145,px);
			float lip=ink_line(x-.0027,.00085,px);
			ink=mix(ink,ink*.33,seam*front*detail);
			ink+=edge*.28*lip*front*detail;
			float yoke=p.y-(1.423+min(x*x*2.7,.087));
			float armhole=abs(st.x-.5)-(.20-.104*smoothstep(1.204,1.54,p.y));
			float edge_fall=zone==10?0.:smoothstep(1.207,1.28,p.y)*(1.-smoothstep(-.004,0.,yoke));
			float inset=ink_line(armhole,.0019,max(.001,fwidth(st.x)));
			ink*=1.-.52*inset*edge_fall*detail;
			ink+=edge*.36*ink_line(armhole-.0035,.0013,max(.001,fwidth(st.x)))*edge_fall*detail;
			float shadow=ink_line(yoke,.0022,px);
			float piping=ink_line(yoke+.0034,.0012,px);
			ink*=1.-shadow*.54*front*detail;
			ink+=edge*.23*piping*front*detail;
			// A gold-to-shadow rolled line under the plates. Its spacing
			// follows the actual V or band, never a horizontal decal.
			if(zone==12 || zone==9){
				ink*=1.-.49*ink_line(st.y-.075,.029,fwidth(st.y))*detail;
				ink+=edge*.37*ink_line(st.y-.133,.021,fwidth(st.y))*detail;
			}
			if(border>0 && (zone==12 || zone==9)){
				ink=braid(ink,vec2(st.x*22.,(st.y-.32)*6.67),front*detail*.82);
			}
			// The standard outfit may already have a paid closure. Carry
			// these details onto the new face rather than hiding the choice.
			if(closure>0){
				vec2 uv=vec2(p.x,p.y-1.451);
				float mask=front*detail;
				if(closure==3){
					float size=length(uv);
					ink=mix(ink,edge,mask*ink_line(size,.013,px));
					ink=mix(ink,cloth*1.25,mask*ink_line(size,.007,px));
				}else{
					float row=mod(max(.0,1.47-p.y),.071)-.033;
					float area=step(1.128,p.y)*step(p.y,1.47)*mask;
					if(closure==4){
						float radius=length(vec2(x-.009,row));
						ink=mix(ink,edge*.61,ink_line(radius,.006,px)*area);
						ink=mix(ink,edge,ink_line(radius,.0035,px)*area);
					}else if(closure==2){
						float toggle=length(vec2(max(0.,x-.014),row-p.x*.18));
						ink=mix(ink,vec3(.39,.212,.118),ink_line(toggle,.006,px)*area);
						ink=mix(ink,edge,ink_line(toggle,.0016,px)*area);
					}else if(closure==1){
						float knot=ink_line(abs(row)-x*.72,.0023,px)*(1.-smoothstep(.015,.02,x));
						ink=mix(ink,edge,knot*area);
					}
				}
			}
			if(badge>0 || mythic)ink=emblem(ink,p,front*detail);
		}else if(part==1) {
			float width_band=abs(st.x-.5);
			float recess=ink_line(width_band-.451,.009,fwidth(st.x));
			ink*=1.-.48*recess*detail;
			ink*=1.-.49*detail*ink_line(1.-st.y,.025,fwidth(st.y));
			// Inset lip, glint and shadow resolve separately at portrait
			// range, merging into a readable line from the map camera.
			ink+=edge*.43*detail*ink_line(st.y-.918,.012,fwidth(st.y));
			ink*=1.-.34*detail*ink_line(st.y-.886,.020,fwidth(st.y));
			if(border>0 && front>.8)ink=braid(ink,vec2(st.x*8.,(st.y-.59)*9.21),detail);
		}else if(part==2) {
			float vent=ink_line(abs(st.x-.5)-.0018,.0016,fwidth(st.x));
			ink=mix(ink,ink*.34,vent*detail);
			ink*=1.-.62*detail*ink_line(1.-st.y,.022,fwidth(st.y));
			ink*=1.-.35*detail*ink_line(st.y-.905,.017,fwidth(st.y));
			ink+=edge*.41*detail*ink_line(st.y-.946,.011,fwidth(st.y));
			if(border>0 && front>.8)ink=braid(ink,vec2(st.x*28.,(st.y-.736)*9.63),detail);
		}
	}else if(part==3 || part==6 || part==8) {
		ink=edge*vec3(1.,.945,.905);
		metal=family<=2?1.:.09;
		if(part==6)ink=mix(ink,vec3(1.,.905,.71),.27);
		if(part==8) {
			ink*=1.11;
			if(st.y>.00001){
				// Feather veins branch from a polished quill. UV.y is zero
				// on every vertex of a compass badge, so it remains solid.
				float width=abs(st.x-.5);
				float line=ink_line(width,.045,min(.054,fwidth(st.x)));
				float rim=ink_line(width-.458,.042,min(.055,fwidth(st.x)));
				float quill=abs(fract(st.y*6.-width*1.78)-.5);
				float vein=ink_line(quill,.092,fwidth(st.y)*4.);
				vec3 graphite=mix(face*.59,edge*.51,.20);
				ink=mix(graphite,ink,max(line,rim));
				ink*=1.-.36*vein*detail;
				metal=.67;
			}
		}
	}else if(zone==14 && p.y<1.07) {
		// Belt-mounted panels have a wider woven field and a directional
		// border. The same UV seam survives the lower detail level.
		float side=abs(st.x-.5);
		float cut=min(.5-side,.74*(1.-st.y));
		float seam=clamp(fwidth(cut),.004,.095);
		ink=cloth*vec3(.76,.81,.82)*(.89+.17*cos(st.x*12.566));
		ink*=1.-.43*ink_line(cut-.054,.021,seam);
		ink=mix(ink,edge*.85,ink_line(cut-.039,.010,seam)*detail);
		ink=mix(ink,edge*.63,ink_line(cut-.083,.005,seam)*detail);
		if(border>0)ink=braid(ink,vec2(st.x*3.,(st.y-.78)*9.1),detail);
		metal=.0;
	}else if(zone==14) {
		ink=cloth*vec3(1.13,1.21,1.17);
		float stripe=abs(st.y-.5);
		ink*=1.-detail*.42*ink_line(stripe-.428,.018,fwidth(st.y));
		if(border>0)ink=braid(ink,vec2(st.x*21.,(st.y-.5)*3.54),detail);
		if(badge>0 || mythic)ink=emblem(ink,p,front*detail);
		metal=.0;
	}else if(zone==16) {
		ink=face*vec3(.49,.54,.61);
		float shift=sin(st.x*50.26548);
		ink*=1.+shift*.06;
		ink*=1.-.65*ink_line(st.y-.125,.031,fwidth(st.y))*detail;
		ink+=edge*.71*ink_line(st.y-.08,.018,fwidth(st.y))*detail;
		if(border>0)ink=braid(ink,vec2(st.x*17.,(st.y-.328)*6.95),detail);
	}else if(part==4) {
		ink=cloth*.98;
		if(p.y>1.38 && border>0)ink=braid(ink,vec2(st.x*17.,(st.y-.37)*5.31),detail);
		if(lining>0 && p.y>1.38){
			if(lining==1)ink=vec3(.51,.397,.30)*(1.02+brush*1.2);
			if(lining==2)ink=mix(vec3(.79,.705,.57),cloth,.13);
			if(lining==3)ink=mix(vec3(.42,.371,.342),cloth,.35);
			if(lining==4)ink=cloth*1.34;
			if(lining==5)ink=cloth*(.83+.18*cos(p.x*200.));
		}
		metal=0.;
	}else if(part==5) {
		ink=face*.235;
		metal=.12;
	}else {
		float seam=ink_line(abs(st.y-.5)-.30,.025,max(.006,fwidth(st.y)));
		float stitch=step(.51,fract(st.x*91.));
		ink=mix(vec3(.24,.134,.084),cloth,.10);
		ink=mix(ink,edge,.49*detail*seam*stitch);
		metal=0.;
	}
	// The paint atlas is shared with the wardrobe. Keep the shading warm on
	// ridges and cool in recesses, even in the flat town-map lighting.
	vec2 dust_map=p+vec2(.34,.19)*(COLOR.a-.5);
	float near_grain=1.-smoothstep(.0012,.0057,px);
	float age=patina(dust_map*vec2(27.,35.));
	float scuff=patina(dust_map*vec2(215.,348.));
	float scratch=(brush*.25+speck*.108+.18*(bloom.r-.5)+.10*(bloom.b-.64))*detail;
	scratch+=metal*(age*.11*detail+scuff*.18*near_grain);
	ink*=tone+.038+scratch*(.69+wear*1.36);
	vec3 n=normalize(NORMAL);
	if(dot(n,VIEW)<0.)n=-n;
	NORMAL=n;
	float rim=1.-abs(dot(n,VIEW));
	float band=dot(n,normalize(vec3(-.72,.6,.35)));
	float glow=exp(-30.*pow(abs(band-.46+brush*.19),2.));
	vec3 sky=mix(vec3(.81,.8,.78),vec3(1.,1.07,1.13),smoothstep(-.31,.72,n.y));
	float facing=dot(n,normalize(vec3(.26,.26,.88)));
	float light=pow(max(0.,facing+scratch*.11),20.);
	ink*=mix(vec3(1.),sky,metal);
	ink+=vec3(.72,.80,.99)*(.046+.092*polish)*light*metal;
	ink+=vec3(.9,.72,.54)*(.029+.102*polish)*glow*metal;
	ink+=vec3(.65,.73,.92)*rim*rim*(.024+.133*metal);
	// Broken reflections are painted from the view normal, not a second
	// environment texture. The borders catch a warmer, narrower glint
	// than the plate. Keep cloth and leather matte.
	vec3 sweep=reflect(-VIEW,n);
	float sky_band=sweep.y+.055*sweep.x+scratch*.27;
	float lit_edge=1.-smoothstep(.0,.21,abs(sky_band-.43));
	float low_edge=1.-smoothstep(.0,.17,abs(sky_band+.39));
	float silk=smoothstep(-.03,.15,sky_band);
	float power=metal*(.38+.62*polish);
	ink*=1.+power*(.26*silk-.176);
	vec3 high=family==1||part==3||part==6?vec3(1.,.84,.52):vec3(.65,.85,1.);
	ink+=high*power*(.113*lit_edge+.059*low_edge);
	ink+=vec3(.37,.52,.76)*pow(rim,2.)*.13*power;
	ink*=mix(.87,1.03,polish);
	ALBEDO=pigment_to_renderer(ink);
	METALLIC=.30*metal;
	ROUGHNESS=clamp(mix(.89,mix(.64,.36,polish),metal)-scratch*.24,.25,1.);
	SPECULAR=mix(.14,.26+.19*polish,metal);
}
