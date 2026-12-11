extends RefCounted
## Puidust vahitornid ajaloolise eeskuju järgi. Mängu mõõdud tulevad Profile.timber_tower_layout'ist ja
## jäävad samaks: sein läheb jalamilt (base) põranda servani (rim) kergelt kaldu, uks on +Z küljel,
## luuk ja redel taga, kaitsjad seisavad platvormil (põrand y), suurel tornil on ±X küljel müürikäigu ava.
##
## Kiviaeg: postidest ja vitstest punutud, saviga kaetud vaatetorn. Postide jalamil on tugikivid,
## platvormil punutud rinnatis, peal väike õlgkatus ja sees köiega seotud pulkadega redel.
## Pronksiaeg ja hiljem: alumine korrus on rõhtsatest palkidest, nurkades ristuvate otstega (Blockbau).
## Rinnatis on lõhestatud laudadest. Pronksiajal on katus õlgedest, hiljem laastudest.
const Timber=preload("res://scripts/timber_fortifications.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const STONE=0
const WOOD=1
const IRON=4
const ROPE=9
const BARK=11
const HIDE=12
const WATTLE=16
const BRONZE=17

static func grain(seed:float) -> float:
	return fposmod(sin(seed*127.1+311.7)*43758.5453,1.0)

static func tower(b,y:float,small:bool,detail:bool,age:int) -> void:
	var layout:=Profile.timber_tower_layout(small)
	if age<=0:lookout(b,layout,y,small,detail)
	else:log_tower(b,layout,y,small,detail,age)
	b.pose=Transform3D.IDENTITY;b.color=Color.WHITE

## Külje raam: 0 = esikülg (+Z, uks), 1 = +X, 2 = -Z, 3 = -X. Raamis kulgeb u mööda seina ja w väljapoole.
static func side_pose(side:int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)

static func half_u(layout:Dictionary,side:int,t:float) -> float:
	var base:Vector2=layout.base;var rim:Vector2=layout.rim
	return lerpf(base.x,rim.x,t) if side%2==0 else lerpf(base.y,rim.y,t)

static func dist(layout:Dictionary,side:int,t:float) -> float:
	var base:Vector2=layout.base;var rim:Vector2=layout.rim
	return lerpf(base.y,rim.y,t) if side%2==0 else lerpf(base.x,rim.x,t)

## Tasapinnaline hulknurk 2D-punktidest (u, h); place teisendab punkti ruumi. Nõgus kuju on lubatud.
static func plane_polygon(b,kind:int,points:PackedVector2Array,place:Callable,uv_scale:=1.0) -> void:
	var area:=0.0
	for i in points.size():area+=points[i].cross(points[(i+1)%points.size()])
	if area<0.0:points.reverse()
	var triangles:=Geometry2D.triangulate_polygon(points)
	for i in range(0,triangles.size(),3):
		var p:=points[triangles[i]];var q:=points[triangles[i+1]];var r:=points[triangles[i+2]]
		if (q-p).cross(r-p)<0.0:var swap:=q;q=r;r=swap
		b.triangle(kind,place.call(p),place.call(q),place.call(r),p*uv_scale,q*uv_scale,r*uv_scale)

## Kaldus seina tükk: nurgad (u, h) vastupäeva väljast vaadates, sein w = plane(h) + out.
static func wall_piece(b,kind:int,corners:Array,plane:Callable,out:float,uv_scale:float) -> void:
	var points:=PackedVector2Array()
	for corner:Vector2 in corners:points.append(corner)
	plane_polygon(b,kind,points,func(p:Vector2)->Vector3:return Vector3(p.x,p.y,float(plane.call(p.y))+out),uv_scale)

## Postiaugu tugikivid ümber posti jala.
static func packing(b,at:Vector3,radius:float,seed:float) -> void:
	for i in 5:
		var a:=TAU*i/5.+grain(seed+i)*.6
		var size:=.13+grain(seed*3.+i)*.09
		var rock:=SphereMesh.new();rock.radius=size;rock.height=size*1.4;rock.radial_segments=6;rock.rings=3
		b.color=Color.WHITE*(.78+grain(seed+i*7.)*.3)
		var spot:=at+Vector3(cos(a)*(radius+size*.55),size*.25,sin(a)*(radius+size*.55))
		b.primitive(STONE,rock,Transform3D(Basis(Vector3.UP,a).scaled(Vector3(1.,.75,1.25)),spot))
	b.color=Color.WHITE

## Nahk raamil või rinnatisel (venitatud looma nahk, jalad nurkades).
static func hide_shape(size:Vector2,seed:float) -> PackedVector2Array:
	var outline:=[Vector2(-.5,.5),Vector2(-.3,.42),Vector2(0,.5),Vector2(.3,.42),Vector2(.5,.5),Vector2(.44,.1),Vector2(.48,-.32),
		Vector2(.3,-.5),Vector2(.1,-.38),Vector2(-.1,-.38),Vector2(-.3,-.5),Vector2(-.48,-.32),Vector2(-.44,.1)]
	var points:=PackedVector2Array()
	for i in outline.size():
		var p:Vector2=outline[i]
		points.append(Vector2(p.x*size.x,p.y*size.y)+Vector2(grain(seed+i)-.5,grain(seed+i*3.)-.5)*.05)
	return points

## Kiviaja redel: kaks koorega latti ja nende külge niiniköiega seotud pulgad (pulkade kõrgus ja
## asend nagu tavalisel redelil, et ronimistee ja luuk jääksid samaks).
static func pole_ladder(b,layout:Dictionary,y:float,detail:bool) -> void:
	var top_z:float=layout.ladder_z
	var bottom_z:=top_z+.31
	var half_width:float=layout.hatch.size.x*.34
	for side in [-1.,1.]:
		b.color=Color.WHITE*(.85+grain(side*3.)*.2)
		b.bar(BARK,Vector3(side*half_width,-.01,bottom_z),Vector3(side*half_width,y+.43,top_z-.037),.06,7 if detail else 4)
	b.color=Color.WHITE
	var rungs:=maxi(1,floori(y/.29))
	for i in rungs:
		var height:=(i+1)*y/(rungs+1)
		var z:=lerpf(bottom_z,top_z,height/y)+.04
		b.color=Color.WHITE*(.82+grain(i*2.9)*.22)
		b.bar(WOOD,Vector3(-half_width-.05,height,z),Vector3(half_width+.05,height+(grain(i*5.)-.5)*.03,z),.034,6 if detail else 4)
		if detail:
			for side in [-1.,1.]:b.ring(ROPE,Vector2(.075,.075),height,.014,6,Vector3(side*half_width,0,z-.04))
	b.color=Color.WHITE

## Kiviaja vaatetorn: kerge puitkarkass koorega postidest (köidetud sidemetega), jalamil madal
## vitsaaed, platvormil punutud rinnatis ja väike õlgkatus. Ainult puit, vits ja õled.
static func lookout(b,layout:Dictionary,y:float,small:bool,detail:bool) -> void:
	var saved:Transform3D=b.pose
	var base:Vector2=layout.base;var rim:Vector2=layout.rim;var door:float=layout.door
	var post_r:=.11 if small else .17
	var stud_r:=.07 if small else .1
	var parapet:=.85 if small else 1.0
	var fence:=1.0 if small else 1.35
	var eave:=y+(1.7 if small else 2.25)
	var rise:=.95 if small else 1.75
	var sides:=7 if detail else 4
	var corner:=func(sx:float,sz:float,h:float)->Vector3:
		var t:=clampf(h/y,0.,1.)
		return Vector3(sx*lerpf(base.x,rim.x,t),h,sz*lerpf(base.y,rim.y,t))
	# Nurgapostid (koorega tüved) jalamilt platvormini ja edasi räästani; jalamil tugikivid.
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			b.color=Color.WHITE*(.85+grain(sx*3.+sz)*.25)
			var foot:Vector3=corner.call(sx,sz,0.)
			var deck:Vector3=corner.call(sx,sz,y)
			b.bar(BARK,foot-Vector3(0,.35,0),deck,post_r,sides)
			b.bar(BARK,deck-Vector3(0,.1,0),Vector3(deck.x,eave+.04,deck.z),post_r*.85,sides)
			if detail:packing(b,foot,post_r,sx*11.+sz*5.)
	b.color=Color.WHITE
	# Iga külg: vahepostid, jalamil vitsaaed (esiküljel ukseava), kohal ristisidemed.
	for side in 4:
		b.pose=saved*side_pose(side)
		var bu:=half_u(layout,side,0.);var bd:=dist(layout,side,0.)
		var plane:=func(h:float)->float:return dist(layout,side,clampf(h/y,0.,1.))
		var width:=func(h:float)->float:return half_u(layout,side,clampf(h/y,0.,1.))
		var studs:Array=[-door-.1,door+.1] if side==0 else ([0.] if small else [-bu*.34,bu*.34])
		for u0 in studs:
			var u:float=u0
			b.color=Color.WHITE*(.82+grain(side*4.+u)*.25)
			b.bar(BARK,Vector3(u,-.25,bd+.02),Vector3(u*float(width.call(y))/bu,y-.12,float(plane.call(y))+.02),stud_r,sides)
		b.color=Color.WHITE
		var fences:Array=[[-bu,-door-.1],[door+.1,bu]] if side==0 else [[-bu,bu]]
		for span:Array in fences:
			var u0:float=span[0];var u1:float=span[1]
			var top_u0:=u0*float(width.call(fence))/bu if absf(u0)>=bu-.01 else u0
			var top_u1:=u1*float(width.call(fence))/bu if absf(u1)>=bu-.01 else u1
			b.color=Color.WHITE*(.88+grain(side*7.+u0)*.15)
			wall_piece(b,WATTLE,[Vector2(u0,.02),Vector2(u1,.02),Vector2(top_u1,fence),Vector2(top_u0,fence)],plane,.0,1.9)
			b.color=Color.WHITE
			b.bar(WOOD,Vector3(top_u0,fence,float(plane.call(fence))+.03),Vector3(top_u1,fence,float(plane.call(fence))+.03),.045,5 if detail else 4)
			if detail:
				var tips:=ceili(absf(u1-u0)/.22)
				for i in tips:
					var u:=lerpf(top_u0,top_u1,(i+.5)/tips)
					b.bar(WOOD,Vector3(u,fence-.06,float(plane.call(fence))),Vector3(u+(grain(i+side)-.5)*.03,fence+.07+grain(i*2.+side)*.06,float(plane.call(fence))),.02,4)
		if side!=0:
			# ristsidemed vitsaaia kohal (pikad latid, otsad seotud postidele)
			var lo:=fence+.05;var hi:=y-.3
			for sign_ in [-1.,1.]:
				var p0:=Vector3(sign_*float(width.call(lo))*.96,lo,float(plane.call(lo))+.05)
				var p1:=Vector3(-sign_*float(width.call(hi))*.96,hi,float(plane.call(hi))+.05)
				b.bar(WOOD,p0,p1,.045,5 if detail else 4)
		elif detail:
			# ukseava kohal (platvormi servapalgi all) üles keeratud nahkeesriie
			var roll:=CylinderMesh.new();roll.top_radius=.052;roll.bottom_radius=.056;roll.height=door*2.-.04;roll.radial_segments=8;roll.rings=1
			b.color=Color(.92,.86,.8)
			b.primitive(HIDE,roll,Transform3D(Basis(Vector3.FORWARD,PI*.5),Vector3(0,y-.22,float(plane.call(y-.22))-.02)))
			for u in [-door*.6,door*.6]:b.bar(ROPE,Vector3(u,y-.13,float(plane.call(y))-.0),Vector3(u,y-.26,float(plane.call(y-.26))-.04),.011,4)
			b.color=Color.WHITE
	b.pose=saved
	# Platvorm: servapalgid, poolitatud latid; luugi koht on lahti.
	var hatch:Rect2=layout.hatch
	var edge_r:=.09 if small else .13
	for sz in [-1.,1.]:b.bar(BARK,Vector3(-rim.x-.22,y-.11,sz*(rim.y+.02)),Vector3(rim.x+.22,y-.11,sz*(rim.y+.02)),edge_r,sides)
	for sx in [-1.,1.]:b.bar(BARK,Vector3(sx*(rim.x+.02),y-.2,-rim.y-.22),Vector3(sx*(rim.x+.02),y-.2,rim.y+.22),edge_r,sides)
	if detail:
		var count:=ceili(rim.y*2./.15)
		for i in count:
			var z:=-rim.y+(i+.5)*rim.y*2./count
			b.color=Color.WHITE*(.8+grain(i*3.7)*.28)
			var spans:Array=[Vector2(-rim.x,rim.x)]
			if z>hatch.position.y and z<hatch.end.y:spans=[Vector2(-rim.x,hatch.position.x),Vector2(hatch.end.x,rim.x)]
			for span:Vector2 in spans:b.bar(WOOD,Vector3(span.x,y-.078,z),Vector3(span.y,y-.078,z),.08,6)
		b.color=Color.WHITE
		for z in [hatch.position.y-.05,hatch.end.y+.05]:b.bar(WOOD,Vector3(hatch.position.x-.15,y-.1,z),Vector3(hatch.end.x+.15,y-.1,z),.055,5)
		for sx in [-1.,1.]:
			for sz in [-1.,1.]:
				var joint:Vector3=corner.call(sx,sz,y)
				b.ring(ROPE,Vector2(post_r+.02,post_r+.02),y-.15,.018,7,Vector3(joint.x,0,joint.z))
	else:Timber.watch_floor(b,rim,hatch,y,door if small else 0.,false)
	# Rinnatis: punutud vitsaaiad ja seotud ülemine latt; suurel tornil külgedel müürikäigu ava.
	for side in 4:
		b.pose=saved*side_pose(side)
		var ru:=half_u(layout,side,1.);var rd:=dist(layout,side,1.)
		var passage:=not small and side%2==1
		var spans:Array=[Vector2(-ru,-.76),Vector2(.76,ru)] if passage else [Vector2(-ru,ru)]
		for span:Vector2 in spans:
			var flat:=func(_h:float)->float:return rd+.03
			b.color=Color.WHITE*(.9+grain(side*9.)*.15)
			wall_piece(b,WATTLE,[Vector2(span.x,y-.06),Vector2(span.y,y-.06),Vector2(span.y,y+parapet),Vector2(span.x,y+parapet)],flat,0.,1.9)
			b.color=Color.WHITE
			b.bar(BARK,Vector3(span.x,y+parapet,rd+.05),Vector3(span.y,y+parapet,rd+.05),.045,5 if detail else 4)
			if detail:
				var tips:=ceili((span.y-span.x)/.2)
				for i in tips:
					var u:=span.x+(i+.5)*(span.y-span.x)/tips
					b.bar(WOOD,Vector3(u,y+parapet-.05,rd+.03),Vector3(u+(grain(i+side)-.5)*.03,y+parapet+.07+grain(i*2.+side)*.05,rd+.03),.019,4)
		if passage:
			for step in 3:
				b.box(WOOD,Vector3(0,y-.55+(step+1)*.55/3.-.058,rd+.27-step*.21),Vector3(1.62,.12,.25))
	b.pose=saved
	# Väike õlgkatus: räästalatid postide otsas, nurgasarikad.
	for sz in [-1.,1.]:b.bar(BARK,Vector3(-rim.x-.16,eave-.05,sz*(rim.y+.02)),Vector3(rim.x+.16,eave-.05,sz*(rim.y+.02)),.07,sides)
	for sx in [-1.,1.]:b.bar(BARK,Vector3(sx*(rim.x+.02),eave-.13,-rim.y-.16),Vector3(sx*(rim.x+.02),eave-.13,rim.y+.16),.07,sides)
	var roof_half:=rim+Vector2(.3,.3)
	if detail:
		for sx in [-1.,1.]:
			for sz in [-1.,1.]:b.bar(WOOD,Vector3(sx*roof_half.x*.97,eave-.04,sz*roof_half.y*.97),Vector3(0,eave+rise-.22,0),.045,5)
	Timber.thatch_pyramid(b,roof_half,eave,rise,detail,.35 if small else .6)
	# Kariloomakolp rinnatise esiküljel, kuivav nahk külje rinnatisel, tõrvikud esinurkades.
	if detail:
		Timber.bucranium(b,Vector3(0,y+.48,rim.y+.11),.8 if small else 1.)
		b.pose=saved*side_pose(3)
		var rd3:=dist(layout,3,1.)
		var skin:=hide_shape(Vector2(.85,.7) if small else Vector2(1.3,1.0),7.)
		b.color=Color(.95,.88,.8)
		plane_polygon(b,HIDE,skin,func(p:Vector2)->Vector3:return Vector3(p.x+.2,y+parapet-.4+p.y,rd3+.08+(.5-p.y)*.03),1.)
		b.color=Color.WHITE
		b.pose=saved
	for sx in [-1.,1.]:Timber.watch_torch(b,Vector3(sx*(rim.x+.14),y+1.0,rim.y+.14),detail)
	pole_ladder(b,layout,y,detail)
	b.pose=saved

## Pronksiaja (ja hilisem) torn: rõhtpalkidest alumine korrus, nurkades ristuvad palgiotsad, laudrinnatis.
static func log_tower(b,layout:Dictionary,y:float,small:bool,detail:bool,age:int) -> void:
	var saved:Transform3D=b.pose
	var base:Vector2=layout.base;var rim:Vector2=layout.rim;var door:float=layout.door
	var r:=.125 if small else .155
	var step:=r*1.84
	var over:=.24 if small else .3
	var door_top:=minf(1.86,y-.3) if small else 2.3
	var parapet:=1.0 if small else 1.1
	var eave:=y+(2.0 if small else 2.45)
	var rise:=1.5 if small else 2.15
	var sides:=7 if detail else 4
	# Rõhtpalgid: esi- ja tagaseina palgid ning külgede palgid on poole palgi võrra nihkes.
	var courses:=ceili(y/step)
	for k in courses:
		for axis in 2:
			var h:=r*.9+(k+axis*.5)*step
			if h>y-.2:continue
			var t:=h/y;var hx:=lerpf(base.x,rim.x,t);var hz:=lerpf(base.y,rim.y,t)
			for s in [-1.,1.]:
				b.color=Color.WHITE*(.78+grain(k*7.3+axis*3.1+s)*.3)
				var radius:=r*(.92+grain(k*2.1+axis+s*5.)*.16)
				if axis==0:
					var z:float=s*hz
					if s>0. and h<door_top+r*.5:
						b.bar(WOOD,Vector3(-hx-over,h,z),Vector3(-door-.1,h,z),radius,sides)
						b.bar(WOOD,Vector3(door+.1,h,z),Vector3(hx+over,h,z),radius,sides)
					else:b.bar(WOOD,Vector3(-hx-over-grain(k+s)*.08,h,z),Vector3(hx+over+grain(k*3.+s)*.08,h,z),radius,sides)
				else:
					var x:float=s*hx
					b.bar(WOOD,Vector3(x,h,-hz-over-grain(k*5.+s)*.08),Vector3(x,h,hz+over+grain(k*1.7+s)*.08),radius,sides)
	b.color=Color.WHITE
	# Ukse piidad (tahutud postid) ja paks sillus; ust hoiab lahti raudkonks, uks ise on sees seina ääres.
	var bd0:=base.y;var td0:=lerpf(base.y,rim.y,door_top/y)
	for sx in [-1.,1.]:
		b.bar(WOOD,Vector3(sx*(door+.06),-.05,bd0+.02),Vector3(sx*(door+.06),door_top+.08,td0+.02),.1,4)
	b.front_block(WOOD,Vector3(0,door_top+.12,td0+.04),Vector3(door*2.+.6,.24,.3),.03)
	if detail:
		for i in 4:
			b.color=Color.WHITE*(.82+grain(i*5.)*.2)
			b.box(WOOD,Vector3(-door-.08,door_top*.5,bd0-.25-i*door*.48),Vector3(.06,door_top-.08,door*.46))
		b.color=Color.WHITE
		b.box(IRON,Vector3(-door-.05,door_top*.5,bd0-.15),Vector3(.08,.06,.25))
	# Platvorm ja välja ulatuvad talaotsad.
	Timber.watch_floor(b,rim+Vector2(.07,.06),layout.hatch,y,door if small else 0.,detail)
	if detail:
		var beams:=maxi(2,roundi(rim.x*2./.9))
		for i in beams+1:
			var x:=lerpf(-rim.x+.2,rim.x-.2,float(i)/beams)
			for sz in [-1.,1.]:b.front_block(WOOD,Vector3(x,y-.3,sz*(rim.y+.16)),Vector3(.17,.17,.42),.02,0. if sz>0 else PI)
	# Rinnatis: lõhestatud lauad, ülal kattelatt; suurel tornil külgedel müürikäigu ava.
	for side in 4:
		b.pose=saved*side_pose(side)
		var ru:=half_u(layout,side,1.);var rd:=dist(layout,side,1.)
		var passage:=not small and side%2==1
		var spans:Array=[Vector2(-ru-.05,-.76),Vector2(.76,ru+.05)] if passage else [Vector2(-ru-.05,ru+.05)]
		for span:Vector2 in spans:
			var count:=maxi(1,ceili((span.y-span.x)/(.21 if detail else .6)))
			var width:=(span.y-span.x)/count
			for i in count:
				var u:=span.x+(i+.5)*width
				b.color=Color.WHITE*(.8+grain(i*3.3+side*7.)*.28)
				var top:=y+parapet+(grain(i*5.9+side)-.5)*.06
				b.box(WOOD,Vector3(u,(y-.12+top)*.5,rd+.05),Vector3(width-.012,top-y+.12,.07))
			b.color=Color.WHITE
			b.box(WOOD,Vector3((span.x+span.y)*.5,y+parapet+.02,rd+.05),Vector3(span.y-span.x+.06,.08,.16))
			if detail:b.box(WOOD,Vector3((span.x+span.y)*.5,y+parapet*.45,rd+.1),Vector3(span.y-span.x,.12,.06))
		if passage:
			for step_i in 3:
				b.box(WOOD,Vector3(0,y-.55+(step_i+1)*.55/3.-.058,rd+.27-step_i*.21),Vector3(1.62,.12,.25))
	b.pose=saved
	# Nurgapostid platvormilt räästani, räästapalgid, katus (pronksiajal õled, hiljem laastud).
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:
			b.color=Color.WHITE*(.85+grain(sx*2.+sz*3.)*.2)
			b.box(WOOD,Vector3(sx*(rim.x-.02),(y+eave)*.5,sz*(rim.y-.02)),Vector3(.2,eave-y+.1,.2))
			if detail:
				b.bar(WOOD,Vector3(sx*(rim.x-.02),eave-.7,sz*(rim.y-.02)),Vector3(sx*(rim.x-.55),eave-.12,sz*(rim.y-.02)),.05,5)
				b.bar(WOOD,Vector3(sx*(rim.x-.02),eave-.7,sz*(rim.y-.02)),Vector3(sx*(rim.x-.02),eave-.12,sz*(rim.y-.55)),.05,5)
	b.color=Color.WHITE
	for sz in [-1.,1.]:b.box(WOOD,Vector3(0,eave-.08,sz*(rim.y-.02)),Vector3(rim.x*2.+.3,.18,.18))
	for sx in [-1.,1.]:b.box(WOOD,Vector3(sx*(rim.x-.02),eave-.2,0),Vector3(.16,.16,rim.y*2.+.3))
	var roof_half:Vector2=layout.roof+Vector2(.22,.22)
	if age==1:
		if detail:
			for sx in [-1.,1.]:
				for sz in [-1.,1.]:b.bar(WOOD,Vector3(sx*roof_half.x*.98,eave-.05,sz*roof_half.y*.98),Vector3(0,eave+rise-.3,0),.06,5)
		Timber.thatch_pyramid(b,roof_half,eave,rise,detail)
	else:Timber.roof(b,roof_half,eave,eave+rise,detail)
	# Jalamil kivisokkel (palgid ei puutu maad), tõrvikud esinurkades; pronksiajal pronkskilbid rinnatisel.
	Timber.stone_plinth(b,base,door,detail)
	for sx in [-1.,1.]:Timber.watch_torch(b,Vector3(sx*(rim.x+.16),y+1.15,rim.y+.16),detail)
	if detail and age==1:
		for sx in [-1.,1.]:
			var at:=Vector3(sx*rim.x*.5,y+.55,rim.y+.13)
			var disc:=CylinderMesh.new();disc.top_radius=.3;disc.bottom_radius=.3;disc.height=.035;disc.radial_segments=14;disc.rings=1
			b.primitive(BRONZE,disc,Transform3D(Basis(Vector3.RIGHT,PI*.5),at))
			var boss:=SphereMesh.new();boss.radius=.075;boss.height=.1;boss.radial_segments=8;boss.rings=3
			b.primitive(BRONZE,boss,Transform3D(Basis.IDENTITY,at+Vector3(0,0,.03)))
			var saved_pose:Transform3D=b.pose
			b.pose=saved_pose*Transform3D(Basis(Vector3.RIGHT,PI*.5),at+Vector3(0,0,.02))
			for ring_r in [.14,.23]:b.ring(BRONZE,Vector2(ring_r,ring_r),0.,.012,16)
			b.pose=saved_pose
	Timber.watch_ladder(b,layout,y,detail)
	b.pose=saved
