// The fitted wardrobe stores bind-pose (x,-y) in UV even for imported
// painted mail. This keeps the device on the chest throughout a walk cycle.
// site: 1 textile, 2 armour, 3 coat, 4 carrier, 5 helmet, 6 great helm, 7 hood, 8 cape, 9 cap.
uniform vec4 uDevice = vec4(0.0); // site, device, age, crest
uniform vec3 uLivery = vec3(.32,.43,.50);
// Sub-0.1: brow lift in metres. 1/2: hard/soft cuirass. 3/5/6: sash
// over cloth, plate or mail. 4: crossbelts. 7: tucked inner garment.
uniform float uArmourFit=0.0;
uniform sampler2D armour_plates : filter_linear_mipmap,repeat_disable;

// Only military garments opt in. Shape the existing skinned surface,
// including its original distance levels; never animate an extra proxy.
vec3 fit_armour(vec3 point, vec2 uv) {
	if(uArmourFit<.1) {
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
		if(uArmourFit>6.5) {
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

vec3 armour_device(vec3 ground, vec2 uv, float across, float px,
		float range_weight, inout float spec) {
	int site=int(uDevice.x);
	float age=uDevice.z;
	float localized=range_weight*(1.-smoothstep(.006,.021,px));
	float front=smoothstep(.45,.87,across);
	vec3 dye=mix(vec3(.09,.08,.105),uLivery,.82);
	vec3 trim=age<.5?vec3(.86,.715,.49):vec3(.90,.68,.335);
	if(age>5.5) trim=vec3(.77,.78,.62);
	vec3 cut=vec3(0.);
	vec2 point=vec2(uv.x,-uv.y);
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
