extends RefCounted
## Original modular timber geometry based on the player's visual reference.
## Material slots are shared with FortificationModels; keeping this helper
## independent avoids a circular preload of its MeshBuilder.
const WOOD=1
const EARTH=2
const IRON=4
const DARK=5
const ROOF=8
const ROPE=9
const THATCH=10
const BARK=11
const HIDE=12
const Profile=preload("res://scripts/fortification_profile.gd")

static func variation(seed:float) -> float:
	return fposmod(sin(seed*127.1+311.7)*43758.5453,1.0)

static func post(b,at:Vector3,height:float,radius:float,detail:bool,pointed:=false) -> void:
	if height<.02:return
	var timber:=CylinderMesh.new();timber.radial_segments=7 if detail else 4;timber.rings=1
	timber.height=height;timber.top_radius=radius*.94;timber.bottom_radius=radius
	b.primitive(WOOD,timber,Transform3D(Basis.IDENTITY,at+Vector3(0,height*.5,0)))
	if pointed:
		var tip:=CylinderMesh.new();tip.radial_segments=timber.radial_segments;tip.rings=1
		tip.height=radius*2.9;tip.top_radius=0;tip.bottom_radius=radius*.94
		b.primitive(WOOD,tip,Transform3D(Basis.IDENTITY,at+Vector3(0,height+tip.height*.5,0)))

static func panel(b,width:float,bottom:float,top:float,detail:bool,pointed:=false,holes:Array=[],spacing:=.34) -> void:
	# Cut the vertical logs around entrances; no painted-on black doorway.
	var count:=maxi(1,ceili(width/(spacing if detail else spacing*1.265)));var step:=width/count
	for i in count:
		var x:float=-width*.5+(i+.5)*step;var radius:=step*.53
		var end:=top+(variation(i*2.7)*.18-.09 if pointed else 0.0)
		var spans:Array[Vector2]=[Vector2(bottom,end)]
		for hole:Rect2 in holes:
			if x+radius<hole.position.x or x-radius>hole.end.x:continue
			var remaining:Array[Vector2]=[]
			for span:Vector2 in spans:
				if hole.position.y>=span.y or hole.end.y<=span.x:remaining.append(span);continue
				if hole.position.y>span.x:remaining.append(Vector2(span.x,hole.position.y))
				if hole.end.y<span.y:remaining.append(Vector2(hole.end.y,span.y))
			spans=remaining
		b.color=Color.WHITE*(.86+variation(i*3.1)*.23)
		for span:Vector2 in spans:post(b,Vector3(x,span.x,0),span.y-span.x,radius,detail,pointed and is_equal_approx(span.y,end))
	b.color=Color.WHITE
	for y in [.55,top*.65]:crossbeam(b,width,y,.18,holes,detail)

static func crossbeam(b,width:float,y:float,z:float,holes:Array,detail:bool) -> void:
	var spans:Array[Vector2]=[Vector2(-width*.5,width*.5)]
	for hole:Rect2 in holes:
		if y+.14<hole.position.y or y-.14>hole.end.y:continue
		var remaining:Array[Vector2]=[]
		for span:Vector2 in spans:
			if hole.position.x>=span.y or hole.end.x<=span.x:remaining.append(span);continue
			if hole.position.x>span.x:remaining.append(Vector2(span.x,hole.position.x))
			if hole.end.x<span.y:remaining.append(Vector2(hole.end.x,span.y))
		spans=remaining
	for span:Vector2 in spans:
		b.box(WOOD,Vector3((span.x+span.y)*.5,y,z),Vector3(span.y-span.x,.23,.22))
		if detail:
			for i in maxi(1,floori((span.y-span.x)/1.1)):
				var x:float=span.x+.25+i*1.1
				for dy in [-.065,.065]:b.box(ROPE,Vector3(x,y+dy,z+.125),Vector3(.32,.035,.035))

static func deck(b,width:float,depth:float,y:float,detail:bool,side_entries:=false) -> void:
	if not detail:b.box(WOOD,Vector3(0,y-.12,0),Vector3(width,.24,depth));return
	var count:=maxi(1,ceili(depth/.3));var step:=depth/count
	for i in count:
		b.color=Color.WHITE*(.86+variation(i+4.2)*.2)
		var z:float=-depth*.5+(i+.5)*step
		b.box(WOOD,Vector3(0,y-.1,z),Vector3(width-1.24 if side_entries and absf(z)<.9 else width,.2,step-.012))
	b.color=Color.WHITE

static func stairs(b,run:float,y:float,z:float,width:float,detail:bool) -> void:
	var count:=maxi(3,ceili(y/.23));var tread:=run/count
	for i in count:
		var top:float=(i+1)*y/count
		b.box(WOOD,Vector3(-run*.5+(i+.5)*tread,top-.075,z),Vector3(tread+.035,.15,width))
	for side in [-1,1]:
		var edge:float=z+side*(width*.5-.07)
		b.bar(WOOD,Vector3(-run*.5,.02,edge),Vector3(run*.5,y-.18,edge),.11,5 if detail else 4)
	# The outside handrail stays inside the building's existing footprint.
	var edge:=z+width*.5
	b.bar(WOOD,Vector3(-run*.5,.92,edge),Vector3(run*.5,y+.92,edge),.07,5 if detail else 4)
	for i in 5:
		var t:=float(i)/4;post(b,Vector3(lerpf(-run*.5,run*.5,t),y*t,edge),.96,.07,detail)

static func roof_face(b,half_width:float,depth:float,eave:float,peak:float,detail:bool) -> void:
	# Closed roof boarding stops sunlight leaking through shingle seams.
	b.color=Color.WHITE*.78 if detail else Color.WHITE
	b.triangle(ROOF,Vector3(-half_width,eave-.035,depth),Vector3(half_width,eave-.035,depth),Vector3(0,peak-.035,0))
	b.color=Color.WHITE
	if not detail:return
	# Overlapping wooden shingles have real lips and a staggered row rhythm.
	var rows:=10
	for row in rows:
		var lower:=float(row)/rows;var upper:=float(row+1)/rows
		var half0:=half_width*(1-lower);var half1:=half_width*(1-upper)
		var count:=maxi(1,ceili(half0*2/.47));var phase:=.5 if row%2 else 0.0
		for i in range(-1,count):
			var a:=maxf(0,(i+phase)/count);var c:=minf(1,(i+1+phase)/count)
			if c-a<.001:continue
			var p:=Vector3(lerpf(-half0,half0,a),lerpf(eave,peak,lower)+.03,depth*(1-lower)+.014)
			var q:=Vector3(lerpf(-half0,half0,c)-.008,p.y,p.z)
			var r:=Vector3(lerpf(-half1,half1,c),lerpf(eave,peak,upper),depth*(1-upper))
			var s:=Vector3(lerpf(-half1,half1,a),r.y,r.z)
			b.color=Color.WHITE*(.82+variation(row*19+i*2.3)*.29)
			if row==rows-1:b.triangle(ROOF,p,q,r)
			else:b.quad(ROOF,p,q,r,s)
			b.quad(ROOF,p-Vector3(0,.045,0),q-Vector3(0,.045,0),q,p)
	b.color=Color.WHITE

static func roof(b,half:Vector2,eave:float,peak:float,detail:bool) -> void:
	var saved:Transform3D=b.pose
	for side in 4:
		b.pose=saved*Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		roof_face(b,half.x if side%2==0 else half.y,half.y if side%2==0 else half.x,eave,peak,detail)
	b.pose=saved
	for z in [-half.y,half.y]:b.box(WOOD,Vector3(0,eave-.06,z),Vector3(half.x*2,.17,.13))
	for x in [-half.x,half.x]:b.box(WOOD,Vector3(x,eave-.06,0),Vector3(.13,.17,half.y*2))
	if detail:
		for x in [-half.x,half.x]:
			for z in [-half.y,half.y]:b.bar(WOOD,Vector3(x,eave+.025,z),Vector3(0,peak+.035,0),.055,5)

static func wall(b,length:float,y:float,tier:int,detail:bool) -> void:
	var saved:Transform3D=b.pose
	if tier==Profile.TIMBER_SMALL:
		b.pose=saved*Transform3D(Basis.IDENTITY,Vector3(0,0,-.48))
		panel(b,length,-1.3,1.4,detail,true,[],.235)
		b.pose=saved
		for x in [-length*.36,length*.36]:
			post(b,Vector3(x,-.25,-.25),1.6,.105,detail)
			b.bar(WOOD,Vector3(x,.08,.56),Vector3(x,1.08,-.24),.075,5 if detail else 4)
		return
	var front:=-1.05 if tier==2 else -.48
	b.pose=saved*Transform3D(Basis.IDENTITY,Vector3(0,0,front))
	panel(b,length,-1.6,y+.94 if tier==2 else y+.22,detail,true)
	b.pose=saved
	if tier!=2:
		if detail:
			for x in [-length*.35,length*.35]:b.bar(WOOD,Vector3(x,.12,.65),Vector3(x,y*.7,-.26),.11,5)
		return
	deck(b,length,1.9,y,detail)
	# A low retained earth foot and timber braces support the wall walk.
	for z in [-.9,1.12]:b.box(WOOD,Vector3(0,y-.3,z),Vector3(length,.27,.25))
	b.color=Color(.67,.75,.60)
	b.quad(EARTH,Vector3(-length*.5,.85,-.9),Vector3(length*.5,.85,-.9),Vector3(length*.5,.85,.6),Vector3(-length*.5,.85,.6))
	b.quad(EARTH,Vector3(-length*.5,.85,.6),Vector3(length*.5,.85,.6),Vector3(length*.5,0,1.95),Vector3(-length*.5,0,1.95))
	for x in [-length*.5,length*.5]:
		b.quad(EARTH,Vector3(x,0,-.9),Vector3(x,.85,-.9),Vector3(x,.85,.6),Vector3(x,0,.6))
		b.triangle(EARTH,Vector3(x,0,.6),Vector3(x,.85,.6),Vector3(x,0,1.95))
	b.color=Color.WHITE
	for x in [-length*.36,length*.36]:
		post(b,Vector3(x,-.3,1.0),y+.35,.16,detail)
		b.bar(WOOD,Vector3(x,.25,1.8),Vector3(x,y-.22,.45),.12,5)
	if length>=6.0:
		var run:=minf(7.2,length-.8);stairs(b,run,y,1.68,1.14,detail)
		var rail_end:=run*.5-1.05
		b.box(WOOD,Vector3((-length*.5+rail_end)*.5,y+.88,1.02),Vector3(rail_end+length*.5,.14,.12))
		for x in [-length*.5+.15,rail_end]:post(b,Vector3(x,y,1.02),.95,.075,detail)
	else:
		b.box(WOOD,Vector3(0,y+.88,1.02),Vector3(length,.14,.12))
		for x in [-length*.4,length*.4]:post(b,Vector3(x,y,1.02),.95,.075,detail)

static func small_tower(b,y:float,detail:bool) -> void:
	var saved:Transform3D=b.pose
	# A small watch post: normal adult headroom, compact body, clear front door.
	for side in 4:
		var direction:=Basis(Vector3.UP,side*PI*.5)
		b.pose=saved*Transform3D(direction,direction*Vector3(0,0,1.55))
		var holes:Array=[]
		if side==0:holes=[Rect2(-.52,-1.2,1.04,3.22)]
		elif side==1:holes=[Rect2(-1.43,y-.12,.94,2.1)]
		panel(b,3.3,-1.1,y+.74,detail,false,holes,.26)
		for x in [-1.52,1.52]:post(b,Vector3(x,-.1,0),y+1.98,.12,detail)
		b.box(WOOD,Vector3(0,y+1.82,0),Vector3(3.3,.18,.19))
		crossbeam(b,3.2,y+.76,.02,holes,detail)
		for sign_ in [-1,1]:b.bar(WOOD,Vector3(sign_*1.1,y+1.8,0),Vector3(sign_*1.52,y+1.35,0),.055,5)
		b.pose=saved
	deck(b,3.5,3.5,y,detail)
	b.box(WOOD,Vector3(0,y-.3,-1.52),Vector3(3.5,.28,.22))
	b.box(WOOD,Vector3(0,y-.1,1.52),Vector3(3.5,.15,.22))
	# The entire stair is on the right, behind the wall line, not across the door.
	b.pose=saved*Transform3D(Basis(Vector3.UP,PI/2),Vector3(2.03,0,2.2))
	stairs(b,2.4,y,0,.9,detail);b.pose=saved
	roof(b,Vector2(1.98,1.98),y+1.85,y+2.7,detail)

static func tower(b,y:float,detail:bool) -> void:
	var saved:Transform3D=b.pose
	# Full-width lower walls seal the space clipped out of the palisade.
	for side in 4:
		var direction:=Basis(Vector3.UP,side*PI*.5)
		var offset:=2.7 if side%2==0 else 4.12
		b.pose=saved*Transform3D(direction,direction*Vector3(0,0,offset))
		var holes:Array=[]
		if side==0:holes=[Rect2(-.8,-1.7,1.6,4.15),Rect2(2.5,y-.12,1.55,2.3)]
		elif side%2==1:holes=[Rect2(-.96,y-.65,1.92,2.8)]
		panel(b,8.5 if side%2==0 else 5.4,-1.6,y+.88,detail,false,holes)
		# Upper gallery windows remain open between substantial timber posts.
		var half:=4.06 if side%2==0 else 2.58
		for x in [-half,half]:post(b,Vector3(x,-.1,0),y+2.38,.19,detail)
		for x in [-half*.5,half*.5]:post(b,Vector3(x,y+.88,0),1.42,.09,detail)
		b.box(WOOD,Vector3(0,y+2.18,0),Vector3(half*2,.24,.25))
		crossbeam(b,half*2,y+.9,.02,holes,detail)
		for side_sign in [-1,1]:b.bar(WOOD,Vector3(side_sign*(half-.8),y+2.15,0),Vector3(side_sign*half,y+1.4,0),.075,5)
		b.pose=saved
	deck(b,8.7,5.9,y,detail,true)
	for z in [-2.7,2.7]:b.box(WOOD,Vector3(0,y-.31,z),Vector3(8.7,.32,.28))
	stairs(b,7.15,y,3.53,1.25,detail)
	# Three shallow steps connect the higher tower deck to the high palisade.
	for side in [-1,1]:
		for step in 3:b.box(WOOD,Vector3(side*(4.23-step*.23),y-.55+(step+1)*.55/3-.06,0),Vector3(.27,.12,1.7))
	roof(b,Vector2(4.68,3.53),y+2.38,y+5.0,detail)

static func gate(b,y:float,detail:bool) -> void:
	var saved:Transform3D=b.pose
	for side in [-1,1]:
		b.pose=saved*Transform3D(Basis.IDENTITY,Vector3(side*2.7,0,0))
		panel(b,1.6,-1.6,y-.14,detail,false)
		var pier:Transform3D=b.pose
		for z in [-.81,.81]:
			b.pose=pier*Transform3D(Basis.IDENTITY,Vector3(0,0,z));panel(b,1.6,y,y+.72,detail,false)
		b.pose=pier
		for x in [-.7,.7]:post(b,Vector3(x,0,-.7),y+2.29,.16,detail)
		for x in [-.7,.7]:post(b,Vector3(x,0,.7),y+2.29,.16,detail)
		for z in [-.73,.73]:b.box(WOOD,Vector3(0,y+1.68,z),Vector3(1.7,.18,.16))
		for z in [-.73,.73]:b.box(WOOD,Vector3(0,y+2.19,z),Vector3(1.72,.22,.19))
		b.pose=saved
	deck(b,7.0,1.8,y,detail)
	b.box(WOOD,Vector3(0,y-.25,-.68),Vector3(7,.28,.24))
	b.pose=saved*Transform3D(Basis.IDENTITY,Vector3(0,y,-.92));panel(b,3.85,-.03,.82,detail,true);b.pose=saved
	for x in [-1.77,1.77]:
		# Open leaves preserve the existing traversable central passage.
		b.box(WOOD,Vector3(x,1.28,.6),Vector3(.16,2.56,1.48))
		for h in [.42,2.1]:b.box(IRON,Vector3(x-signf(x)*.1,h,.6),Vector3(.06,.12,1.5))

## Kiviaja vahitorn: koorega tüvepostid, palkidest laud, punutud vitstest rinnatis, kiviaja onnidega sama
## õlgkatus (koonusjas, astmeliste kihtidega), nahad ja sälkudega tüvi redeliks.
## Mõõdud (põhi, laua kõrgus y, palisaadi tihendus, külgavad, valvurite ruum) on samad mis tower()/small_tower() puhul.
static func rough_post(b,at:Vector3,height:float,radius:float,detail:bool,lean:=Vector3.ZERO,seed:=0.0) -> void:
	var top:=at+Vector3(0,height,0)+lean
	b.color=Color.WHITE*(.8+variation(seed)*.2)
	b.bar(BARK,at,top,radius,8 if detail else 4)
	b.color=Color.WHITE
	if detail:
		# lõigatud oksatüükad
		for k in 2:
			var h:=height*(.3+.3*k+variation(seed+k)*.1);var a:=variation(seed*3.1+k)*TAU
			var p:=at.lerp(top,h/height)
			b.bar(BARK,p,p+Vector3(cos(a),.35,sin(a))*radius*2.0,radius*.3,5)

static func lash(b,at:Vector3,radius:float,detail:bool) -> void:
	if not detail:return
	for k in 3:b.ring(ROPE,Vector2(radius+.03,radius+.03),at.y-.08+k*.08,.022,8,Vector3(at.x,0,at.z))

static func log_deck(b,width:float,depth:float,y:float,detail:bool) -> void:
	if not detail:b.box(WOOD,Vector3(0,y-.12,0),Vector3(width,.24,depth));return
	# ümarpalgid risti talade peal, otsad ebaühtlased
	var count:=maxi(2,ceili(depth/.26));var step:=depth/count
	for i in count:
		var z:float=-depth*.5+(i+.5)*step;var over:=variation(i*1.7)*.3
		b.color=Color.WHITE*(.78+variation(i+9.1)*.22)
		b.bar(WOOD,Vector3(-width*.5-over,y-.12,z),Vector3(width*.5+over*.6,y-.12,z),step*.52,6)
	b.color=Color.WHITE
	# kandvad talad ainult servades: ukse kohal jääb täiskasvanule ruumi
	for x in [-width*.5+.25,width*.5-.25]:b.bar(BARK,Vector3(x,y-.36,-depth*.5-.2),Vector3(x,y-.36,depth*.5+.2),.17,6)

static func wattle(b,width:float,y:float,height:float,detail:bool,gap:=Vector2.ZERO) -> void:
	# punutud vitsaaed: püstvaiad ja nende vahel siksakis vitsad
	var stakes:=maxi(2,ceili(width/.42));var step:=width/stakes
	for i in stakes+1:
		var x:=-width*.5+i*step
		if gap!=Vector2.ZERO and x>gap.x and x<gap.y:continue
		post(b,Vector3(x,y-.05,0),height+.12,.045,detail,detail)
	if not detail:
		var spans:Array=[Vector2(-width*.5,width*.5)] if gap==Vector2.ZERO else [Vector2(-width*.5,gap.x),Vector2(gap.y,width*.5)]
		for sp:Vector2 in spans:
			if sp.y-sp.x>.05:b.box(WOOD,Vector3((sp.x+sp.y)*.5,y+height*.5,0),Vector3(sp.y-sp.x,height,.08))
		return
	var rows:=int(height/.11)
	for r in rows:
		var h:=y+.08+r*height/rows
		b.color=Color(.95,.9,.78)*(.8+variation(r*2.3+width)*.25)
		for i in stakes:
			var x0:=-width*.5+i*step;var x1:=x0+step
			if gap!=Vector2.ZERO and x1>gap.x and x0<gap.y:continue
			var z:=.045 if (i+r)%2==0 else -.045
			b.bar(WOOD,Vector3(x0,h,z),Vector3(x1,h,-z),.03,4)
	b.color=Color.WHITE

static func gapped_rail(b,width:float,h:float,gap:Vector2) -> void:
	var spans:Array=[Vector2(-width*.5,width*.5)]
	if gap!=Vector2.ZERO:spans=[Vector2(-width*.5,gap.x),Vector2(gap.y,width*.5)]
	for sp:Vector2 in spans:
		if sp.y-sp.x>.05:b.bar(BARK,Vector3(sp.x,h,0),Vector3(sp.y,h,0),.06,5)

static func uv_tri(b,kind:int,a:Vector3,c:Vector3,d:Vector3,ua:Vector2,uc:Vector2,ud:Vector2,outward:Vector3) -> void:
	# MeshBuilder.triangle arvutab normaali (c-a)x(d-a); keera kolmnurk nii, et normaal on väljapoole
	if (c-a).cross(d-a).dot(outward)<0:b.triangle(kind,a,d,c,ua,ud,uc)
	else:b.triangle(kind,a,c,d,ua,uc,ud)

static func thatch_cone(b,r:Vector2,eave:float,peak:float,detail:bool,tiers:=4,tuft:=.3) -> void:
	# Ovaalne koonus nagu kiviaja onni katus: astmelised õlekihid, iga kihi alumine serv paksem ja veidi
	# väljas, räästas narmad. UV: u mööda räästast, v mööda kallet (õlekõrred jooksevad alla).
	var n:=30 if detail else 10;var tile:=1.35
	var slope_len:=sqrt(pow(maxf(r.x,r.y),2)+pow(peak-eave,2))
	var pt:=func(sv:float,th:float,push:float) -> Vector3:
		return Vector3(cos(th)*(r.x*sv+push),peak-(peak-eave)*sv-push*.35,sin(th)*(r.y*sv+push))
	var layers:=tiers if detail else 1
	for k in layers:
		var s0:=maxf(0.0,float(k)/layers-(.06 if k>0 else 0.0));var s1:=float(k+1)/layers
		var push:=.06+.05*k
		b.color=Color.WHITE*(.84+variation(k*5.3)*.16)
		for i in n:
			var t0:=TAU*i/n;var t1:=TAU*(i+1)/n
			var a:Vector3=pt.call(s0,t0,0.0 if k==0 else push*.4);var c:Vector3=pt.call(s0,t1,0.0 if k==0 else push*.4)
			var d:Vector3=pt.call(s1,t1,push);var e:Vector3=pt.call(s1,t0,push)
			var out:=Vector3(cos((t0+t1)*.5),.6,sin((t0+t1)*.5))
			var circ0:=TAU*maxf(r.x,r.y)*s0/tile;var circ1:=TAU*maxf(r.x,r.y)*s1/tile
			var ua:=Vector2(circ0*i/n,s0*slope_len/tile);var uc:=Vector2(circ0*(i+1)/n,s0*slope_len/tile)
			var ud:=Vector2(circ1*(i+1)/n,s1*slope_len/tile);var ue:=Vector2(circ1*i/n,s1*slope_len/tile)
			if s0<=0.001:uv_tri(b,THATCH,a,d,e,Vector2((ud.x+ue.x)*.5,0),ud,ue,out)
			else:
				uv_tri(b,THATCH,a,c,d,ua,uc,ud,out);uv_tri(b,THATCH,a,d,e,ua,ud,ue,out)
			if detail:
				# kihi paks alumine serv (alt nähtav "huul")
				var di:Vector3=pt.call(s1-.035,t1,0.0);var ei:Vector3=pt.call(s1-.035,t0,0.0)
				di.y=d.y-.16;ei.y=e.y-.16
				uv_tri(b,THATCH,e,d,di,Vector2(0,0),Vector2(.6,0),Vector2(.6,.12),Vector3(cos(t0),-1,sin(t0)));uv_tri(b,THATCH,e,di,ei,Vector2(0,0),Vector2(.6,.12),Vector2(0,.12),Vector3(cos(t0),-1,sin(t0)))
				if k==layers-1:
					# narmendav räästas
					for j in 3:
						var f0:=e.lerp(d,j/3.0);var f1:=e.lerp(d,(j+1)/3.0);var mid:=(f0+f1)*.5
						var drop:=.14+variation(i*3.7+j*1.3)*.16
						uv_tri(b,THATCH,f0,f1,mid+Vector3(0,-drop,0)+Vector3(cos(t0),0,sin(t0))*.04,Vector2(0,.7),Vector2(.3,.7),Vector2(.15,1),out)
	b.color=Color.WHITE
	if detail and tuft>0:
		# tipus seotud õlenutt ja kaks risti latti
		b.bar(THATCH,Vector3(0,peak-.25,0),Vector3(0,peak+tuft*.55,0),.16,8)
		b.ring(ROPE,Vector2(.17,.17),peak+.02,.03,8)
		for a in [PI*.25,PI*.75]:
			var dd:=Vector3(cos(a),0,sin(a))*tuft*.6
			b.bar(BARK,Vector3(0,peak-.1,0)-dd,Vector3(0,peak+tuft,0)+dd,.04,5)

static func hide_skin(b,at:Vector3,yaw:float,size:Vector2,seed:float) -> void:
	# venitatud loomanahk rinnatisel (ebakorrapärane viisnurk)
	var basis:=Basis(Vector3.UP,yaw);var w:=size.x*.5;var h:=size.y
	var j:=func(k:float) -> float:return (variation(seed+k)-.5)*.12
	var pts:=[Vector3(-w+j.call(1),0,0),Vector3(w+j.call(2),0,0),Vector3(w*.8+j.call(3),-h*.7,0),Vector3(j.call(4),-h,0),Vector3(-w*.8+j.call(5),-h*.65,0)]
	var uvs:=[Vector2(0,0),Vector2(1,0),Vector2(.9,.7),Vector2(.5,1),Vector2(.1,.65)]
	var out:=basis*Vector3(0,0,1)
	for i in [1,2,3]:
		uv_tri(b,HIDE,at+basis*pts[0],at+basis*pts[i],at+basis*pts[i+1],uvs[0],uvs[i],uvs[i+1],out)
	for x in [-w,w]:b.bar(ROPE,at+basis*Vector3(x,0,0),at+basis*Vector3(x*.9,.12,-.06),.015,4)

static func notched_ladder(b,from:Vector3,to:Vector3,detail:bool) -> void:
	# üks jäme tüvi, millesse on raiutud astmed (kiviaja redel)
	b.color=Color.WHITE*.9
	b.bar(BARK,from,to,.17,7 if detail else 4)
	b.color=Color.WHITE
	if not detail:return
	var steps:=maxi(3,int(from.distance_to(to)/.42));var dir:=(to-from).normalized()
	var side:=dir.cross(Vector3.UP).normalized()
	for i in steps:
		var p:=from.lerp(to,(i+.6)/steps)+dir.cross(side).normalized()*-.12
		b.box(DARK,p,Vector3(.26,.06,.14),atan2(side.x,side.z))

static func stone_age_tower(b,y:float,detail:bool) -> void:
	var saved:Transform3D=b.pose
	# Alumine osa: tihe teravatipuline palkaed palisaadi mõõtudes (sulgeb palisaadist välja lõigatud koha).
	for side in 4:
		var direction:=Basis(Vector3.UP,side*PI*.5)
		var offset:=2.7 if side%2==0 else 4.12
		b.pose=saved*Transform3D(direction,direction*Vector3(0,0,offset))
		var holes:Array=[Rect2(-.75,-1.7,1.5,4.25)] if side==0 else []
		panel(b,8.5 if side%2==0 else 5.4,-1.6,y-.35,detail,true,holes,.4)
		if detail and side==0:
			# ukse kohal põiktala sarvedega ja rippuv nahk
			b.bar(BARK,Vector3(-1.05,2.65,.22),Vector3(1.05,2.65,.22),.12,6)
			for s in [-1,1]:b.bar(DARK,Vector3(s*.12,2.75,.3),Vector3(s*.6,3.3,.38),.045,4)
		b.pose=saved
	# Neli jämedat koorega nurgatüve kannavad lauda ja katust.
	var corners:=[Vector2(-3.6,-2.25),Vector2(3.6,-2.25),Vector2(3.6,2.25),Vector2(-3.6,2.25)]
	for i in 4:
		var c:Vector2=corners[i]
		rough_post(b,Vector3(c.x,-.2,c.y),y+2.55,.26,detail,Vector3.ZERO,i*3.3)
		lash(b,Vector3(c.x,y-.32,c.y),.26,detail)
		lash(b,Vector3(c.x,y+2.2,c.y),.24,detail)
	log_deck(b,8.6,5.6,y,detail)
	# Vitsapunutud rinnatis; külgedel ava palisaadi käigule, ees ava redelile.
	for side in 4:
		var direction:=Basis(Vector3.UP,side*PI*.5)
		var half_w:=3.55 if side%2==0 else 2.2;var dist:=2.2 if side%2==0 else 3.55
		var gap:=Vector2(2.45,3.5) if side==0 else Vector2(-1.0,1.0) if side%2==1 else Vector2.ZERO
		b.pose=saved*Transform3D(direction,direction*Vector3(0,0,dist))
		wattle(b,half_w*2,y,1.0,detail,gap)
		gapped_rail(b,half_w*2,y+1.12,gap)
		if detail and side%2==0:hide_skin(b,Vector3(-1.6 if side==0 else .9,y+1.05,.12),0.0,Vector2(1.15,1.0),side*7.0)
		b.pose=saved
	# Linnapoolsele küljele (ukse kõrvale) laua servale toetuv sälkudega tüvi
	notched_ladder(b,Vector3(3.0,-.1,4.45),Vector3(3.0,y+.45,2.35),detail)
	# palisaadi käiguga ühendavad astmed külgedel
	for side in [-1,1]:
		for step in 3:b.box(WOOD,Vector3(side*(4.23-step*.23),y-.55+(step+1)*.55/3-.06,0),Vector3(.27,.12,1.7))
	thatch_cone(b,Vector2(4.85,3.45),y+2.3,y+5.0,detail,4,.4)

static func stone_age_small_tower(b,y:float,detail:bool) -> void:
	var saved:Transform3D=b.pose
	# Väike vahipost: alt suletud teravatipuline palkaed (tihendab palisaadi), neli koorega tüve,
	# palklaud, vitsarinnatis, onniga sama õlgkatus ja kõrval sälkudega tüvi.
	for side in 4:
		var direction:=Basis(Vector3.UP,side*PI*.5)
		b.pose=saved*Transform3D(direction,direction*Vector3(0,0,1.55))
		var holes:Array=[Rect2(-.52,-1.2,1.04,3.35)] if side==0 else []
		panel(b,3.3,-1.1,y-.25,detail,true,holes,.3)
		b.pose=saved
	var corners:=[Vector2(-1.52,-1.52),Vector2(1.52,-1.52),Vector2(1.52,1.52),Vector2(-1.52,1.52)]
	for i in 4:
		var c:Vector2=corners[i]
		rough_post(b,Vector3(c.x,-.2,c.y),y+1.75,.17,detail,Vector3.ZERO,i*5.1+1)
		lash(b,Vector3(c.x,y-.28,c.y),.17,detail)
	log_deck(b,3.3,3.3,y,detail)
	for side in 4:
		var direction:=Basis(Vector3.UP,side*PI*.5)
		# paremal küljel (side 1) ava redeli juures: maailma z 0.45..1.55 -> kohalik x -1.55..-0.45
		var gap:=Vector2(-1.6,-.4) if side==1 else Vector2.ZERO
		b.pose=saved*Transform3D(direction,direction*Vector3(0,0,1.56))
		wattle(b,3.0,y,.95,detail,gap)
		gapped_rail(b,3.0,y+1.05,gap)
		if detail and side==2:hide_skin(b,Vector3(.4,y+1.0,.1),0.0,Vector2(.9,.8),3.0)
		b.pose=saved
	notched_ladder(b,Vector3(2.0,-.1,3.35),Vector3(1.75,y+.4,1.05),detail)
	thatch_cone(b,Vector2(2.02,2.02),y+1.74,y+2.62,detail,3,.16)
