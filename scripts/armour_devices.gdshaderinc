// The fitted wardrobe stores bind-pose (x,-y) in UV even for imported
// painted mail. This keeps the device on the chest throughout a walk cycle.
// site: 1 textile, 2 armour, 3 coat, 4 carrier, 5 helmet, 6 great helm, 7 hood, 8 cape, 9 cap.
// sites 10-12: optional precision gambeson, tunic and doublet sleeves.
// sites 13–14: plain camp jerkin and woven team belt.
uniform vec4 uDevice = vec4(0.0); // site, device, age, crest
uniform vec3 uLivery = vec3(.32,.43,.50);
// Sub-0.1: brow lift in metres. 1/2: hard/soft cuirass. 3/5/6: sash
// over cloth, plate or mail. 4: crossbelts. 7: tucked inner garment.
// Precision outfits only: 8 base cloth, 9 former smooth body, 10 sash.
// Stock camp fit only: 11 jerkin, 12 leggings, 13 belt.
uniform float uArmourFit=0.0;
uniform sampler2D armour_plates : filter_linear_mipmap,repeat_disable;

// Only military garments opt in. Shape the existing skinned surface,
// including its original distance levels; never animate an extra proxy.
vec3 fit_armour(vec3 point, vec2 uv) {
	if(uArmourFit>12.5) {
		point.x*=.886;
		point.z*=mix(.903,1.062,smoothstep(-.03,.115,point.z));
		point.y=mix(1.043,point.y,.746)+.030;
	} else if(uArmourFit>11.5) {
		// Tuck the upper leggings under the moving skirt.
		float hip=smoothstep(.70,.837,-uv.y);
		point.z*=1.-.49*hip;
		point.x*=1.-.085*hip;
	} else if(uArmourFit>10.5) {
		// Lift and ease the existing hem over a stride.
		float hem=1.-smoothstep(.555,1.015,-uv.y);
		point.y+=.171*hem;
		point.z+=.043*hem*smoothstep(-.02,.105,point.z);
		point.z*=1.-.084*(1.-smoothstep(.028,.12,abs(1.04+uv.y)));
		point.x*=1.-.102*hem;
	} else if(uArmourFit<.1) {
		float lift=uArmourFit*smoothstep(-.075,.143,point.z)*(1.-smoothstep(1.746,1.84,-uv.y));
		point.y+=lift; point.z-=lift*.11;
	} else if(uArmourFit<2.5) {
		float hem=1.-smoothstep(1.02,1.26,point.y);
		float side=smoothstep(.04,.18,abs(point.x));
		float soft=uArmourFit>1.5?.7:1.;
		point.z+=soft*(.012+.043*hem)*smoothstep(.0,.107,point.z);
		point.x*=1.+soft*side*(.015+.086*hem);
	} else if(uArmourFit<3.5) {
		// Take in the sash close to the waist, leaving the raised front.
		point.x*=.86;
		point.z*=mix(.85,.96,smoothstep(-.03,.12,point.z));
	} else {
		if(uArmourFit>9.5) {
			// The authored belt replaces the standard team sash.
			point.xz*=.70;
			point.y=mix(1.067,point.y,.073);
		} else if(uArmourFit>8.5) {
			// Do not expose the old shiny shoulder straps on a sleeveless
			// shell. The legacy mesh remains available when precision is off.
			point.xz*=vec2(.72,.67);
			point.y-=.094*smoothstep(1.30,1.56,point.y);
		} else if(uArmourFit>7.5) {
			// The editable shell and belt replace the old shoulder/chest
			// silhouette. Ease out to the free sleeve, cuff and visible tunic.
			float side=abs(point.x);
			float trunk=smoothstep(.845,.981,point.y)*(1.-smoothstep(.19,.297,side));
			float shoulder=smoothstep(1.34,1.51,point.y)*(1.-smoothstep(.205,.325,side));
			point.z=mix(point.z,-.016,trunk*.30+shoulder*.10);
			point.x*=1.-.094*trunk-.078*shoulder;
			point.y-=.036*shoulder;
		} else if(uArmourFit>6.5) {
			// A slight tuck in the hidden tunic keeps the folded hem below
			// the rigid surface. Do not move cuffs or exposed sleeves.
			float waist=smoothstep(.84,.966,point.y)*(1.-smoothstep(1.40,1.52,point.y));
			waist*=1.-smoothstep(.17,.24,abs(point.x));
			point.z*=1.-.23*waist;
			point.x*=1.-.065*waist;
		} else if(uArmourFit<4.5)point.z*=1.123;
		else {
			float front=smoothstep(-.062,.081,point.z);
			if(uArmourFit<5.5) {
				point.x*=1.01;
				point.z*=mix(.91,1.31,front);
			} else {
				point.x*=.935;
				point.z*=mix(.87,1.135,front);
			}
		}
	}
	return point;
}

vec3 device_plate(float tile, vec2 p) {
	vec2 rim=clamp(.5*fwidth(p),vec2(.5/256.),vec2(.49));
	vec2 local=clamp(p,rim,1.-rim);
	float within=1.-smoothstep(.461,.493,max(abs(p.x-.5),abs(p.y-.5)));
	return texture(armour_plates,vec2((tile+local.x)*.25,local.y)).rgb*within;
}

// Distances run from the wrist seam, in the unposed cloth. Paint follows
// the rig through every pose, without binding a second sleeve or texture.
vec3 tailored_cuffs(vec3 base, vec2 p, int site, float detail, float px) {
	float x=abs(p.x);
	float y=p.y;
	float cloth=1.-.24*(1.-smoothstep(.59,.87,y));
	float grain=fabric_marks(3,p*vec2(23.,26.)).r-.5;
	float folds=sin(54.*y+4.*sin(21.*p.x))*.044+grain*.16;
	vec3 dyed=base*(cloth+folds);
	if(y>1.20 && x>.286) {
		float reach=site==11?.480:.727;
		float cuff=reach-x;
		float width=site==11?.064:.115;
		float seam=clamp(px,.001,.019);
		float leather=1.-smoothstep(width-seam,width+seam,cuff);
		float thread=abs(abs(cuff-width*.5)-width*.36);
		float rim=1.-smoothstep(.002,.0037+seam,thread);
		float score=1.-smoothstep(.005,.007+seam,thread);
		vec3 facing=vec3(.275,.148,.096)*(1.+grain*.51+.06*sin(cuff*178.));
		facing=mix(facing,facing*.42,score);
		facing=mix(facing,uLivery*.90,rim);
		float seam_at=abs(y-1.446-.08*cuff);
		float seam_line=1.-smoothstep(.002,.005+seam,seam_at);
		float dots=1.-smoothstep(.003,.005+seam,length(vec2(seam_at,mod(cuff,.029)-.0145)));
		facing=mix(facing,facing*.42,seam_line);
		facing=mix(facing,uLivery,dots);
		float shade=smoothstep(width,width+.043,cuff);
		dyed*=.77+.18*shade;
		dyed=mix(dyed,facing,leather);
	} else if(y<.90) {
		// Darken the lining under the metal without replacing the dye.
		float line=site==11?.607:.454;
		float hem=abs(y-line);
		float band=1.-smoothstep(.017,.024+px,hem);
		float rim=1.-smoothstep(.001,.0035+px,abs(hem-.011));
		dyed*=.88+.06*sin(y*37.+sin(11.*p.x));
		dyed=mix(dyed,dyed*.38+uLivery*.063,band);
		dyed=mix(dyed,uLivery*.72,rim);
	}
	return mix(base,dyed,detail);
}

// A broad shoulder yoke, a single sewn strap and a rolled hem. Draw
// on bind-space fabric, so these follow the coat both front and back.
vec3 camp_hide(vec3 base,vec2 p,float px,float detail) {
	float x=abs(p.x);
	float y=p.y;
	float soft=clamp(px,.002,.025);
	float grain=fabric_marks(3,p*vec2(9.,6.)).r-.5;
	float fall=y-1.355-.35*x+grain*.058;
	vec3 fur=vec3(.486,.367,.247)*(.87+grain*.87);
	vec3 seam=vec3(.155,.094,.069);
	vec3 raised=vec3(.75,.567,.346);
	vec3 hide=base*(.93+.13*grain+.07*sin(p.y*44.+6.*p.x));
	hide=mix(hide,seam,smoothstep(-.032-soft,-.014+soft,fall));
	hide=mix(hide,fur,smoothstep(-soft,soft,fall));
	float sleeve=smoothstep(.252,.325,x);
	float strap=abs(p.x-(y-1.309)*.60);
	float band=1.-smoothstep(.030-soft,.033+soft,strap);
	float pipe=1.-smoothstep(.002,.005+soft,abs(strap-.022));
	vec3 dyed=mix(seam,uLivery,.46)*(1.+grain*.51);
	hide=mix(hide,dyed+raised*.35*pipe*detail,band*(1.-sleeve)*smoothstep(1.036,1.09,y));
	float cuff=abs(x-.436);
	float hem=abs(y-.624-.023*x);
	float rim=min(hem,cuff);
	hide=mix(hide,seam,1.-smoothstep(.018-soft,.023+soft,rim));
	float edge=1.-smoothstep(.004,.006+soft,rim);
	return mix(hide,raised,.75*edge*detail);
}

vec3 armour_device(vec3 ground, vec2 uv, float across, float px,
		float range_weight, inout float spec) {
	int site=int(uDevice.x);
	float age=uDevice.z;
	float localized=range_weight*(1.-smoothstep(.006,.021,px));
	if(uDevice.w<-.5) {
		// Rank and file: no gilded brow, ornamental tab or embossed yoke.
		// Keep the original material, painted detail, folds and team sash.
		spec=min(spec,.34);
		if(site==13)return mix(ground,camp_hide(ground,vec2(uv.x,-uv.y),px,localized),range_weight);
		if(site==14)return mix(ground*ground*.71,vec3(.18,.094,.049),.25);
		float lip=abs(-uv.y-(site==7?1.77:(site==6?1.741:1.739)));
		float seam=site>=5 && site!=8 && age<4.5 ?
			1.-smoothstep(.004,.006+px,lip) : 0.;
		return ground*(1.-.36*seam*localized);
	}
	float front=smoothstep(.45,.87,across);
	vec3 dye=mix(vec3(.09,.08,.105),uLivery,.82);
	vec3 trim=age<.5?vec3(.86,.715,.49):vec3(.90,.68,.335);
	if(age>5.5) trim=vec3(.77,.78,.62);
	vec3 cut=vec3(0.);
	vec2 point=vec2(uv.x,-uv.y);
	if(site>=10 && site<=12 && uArmourFit>7.5 && uArmourFit<8.5){
		return tailored_cuffs(ground,point,site,localized,px);
	}
	if(site<=4 || site==8) {
		// The frontal yoke is part of the armour itself. Unmarked gear
		// retains the original palette and has no extra geometry.
		if(site==2 && age<4.5) {
			vec2 local=vec2(.5+point.x/.48,(1.555-point.y)/.464);
			if(age>2.5)local.y*=1.045;
			cut=device_plate(3.,local);
			cut*=mix(.17,1.,front)*localized;
			if(age<.5 || uArmourFit>1.5) {
				// Leather: just a stitched, dyed edge against the hide.
				cut*=smoothstep(1.372,1.476,point.y)*.70;
				cut.gb=cut.bg*vec2(.94,.48);
				trim=mix(vec3(.79,.66,.48),dye,.22);
			} else if(uArmourFit<.5) {
				// Mail is weighted with an embroidered tab, not a cuirass.
				float tab=max(abs(point.x)-.111,max(1.17+.62*abs(point.x)-point.y,point.y-1.446));
				float rim=1.-smoothstep(.0,.006+px,abs(tab+.010));
				float edge=1.-smoothstep(.0,.004+px,tab);
				cut=vec3(.85*edge,.83*edge,.69*rim)*front*localized;
				trim=vec3(.78,.68,.48);
			} else if(age>2.5) {
				// Steel: cool tooling and a quieter fluted edge.
				cut*=.73;
				cut.r*=1.27;
				cut.b*=.81;
				cut.g*=.65;
				trim=vec3(.78,.86,.93);
			}
		}
		if(uDevice.y>.5) {
			vec2 size=vec2(.268,.237);
			vec2 anchor=vec2(0.,1.320);
			if(site==2) {
				size=vec2(.213,.18);
				if(age<.5)size=vec2(.184,.164);
				else if(uArmourFit<.5)size=vec2(.206,.188);
			}
			if(site==8) {
				// Keep the full device below a retained Stone Age shoulder cape.
				size=vec2(.165,.139);
				anchor=vec2(0.,1.183);
			}
			if(site==3 || site==4) {
				// Compact unit patch, clear of the crossed belts.
				size=vec2(.095,.089);
				anchor=vec2(.113,1.305);
			}
			vec2 local=.5+(point-anchor)*vec2(1.,-1.)/size;
			vec3 mark=device_plate(uDevice.y-1.,local);
			float stamped=clamp(dot(mark,vec3(2.)),0.,1.)*front;
			if(site==2 && age>2.5 && uArmourFit>.5 && uArmourFit<1.5) {
				trim=mix(trim,vec3(.94,.77,.44),stamped);
			}
			cut=mix(cut,mark,stamped);
		}
	} else {
		// A contrasting brow and raised edging make the silhouette hold
		// when small in the workshop. Leave an open hood's face clear.
		float brow=site==7?1.77:(site==6?1.741:1.739);
		if(age>4.5)brow=1.748;
		float h=point.y-brow;
		float width=max(.001,px*.62);
		float edge=abs(h);
		float border=1.-smoothstep(.011,.013+width,edge);
		float lip=1.-smoothstep(.0012,.003+width,abs(edge-.01));
		float seam=1.-smoothstep(.012,.017+width,edge);
		float studs=1.-smoothstep(.0022,.004+width,length(vec2(abs(fract(uv.x/.047+.5)-.5)*.047,h)));
		cut=vec3(.80*seam,border*.94,max(lip,studs)*.94)*localized;
		if(age<.5 || age>4.5){cut.b*=.60;cut.g*=.81;}
		if(site==6) {
			float ridge=abs(point.x)-.007;
			cut.b=max(cut.b,.76*(1.-smoothstep(.0,.004+width,abs(ridge)))*front*localized);
		}
		if(uDevice.w>.5 && age<4.5) {
			vec2 local=.5+(point-vec2(0.,brow+.024))*vec2(1.,-1.)/.073;
			vec3 badge=device_plate(uDevice.w-1.,local);
			cut=mix(cut,badge,clamp(dot(badge,vec3(2.)),0.,1.)*front);
		}
	}
	// Dark engraved outlines and two tones of raised metal use the same
	// paint treatment as the cloth, rather than a self-lit decal.
	vec3 result=mix(ground,ground*vec3(.23,.20,.27),cut.r*.89);
	result=mix(result,dye*(.58+cut.g*.51),cut.g*.96);
	result=mix(result,trim*(.48+.61*cut.b),clamp(cut.b*1.6,0.,1.));
	if(age>.5 && age<5.5)spec=max(spec,.69*cut.b);
	float tone=clamp(dot(ground,vec3(.24,.61,.15)),.07,.91);
	result*=1.+.32*(tone-.44)*clamp(cut.g+cut.b,0.,1.);
	return mix(ground,result,range_weight);
}
