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
const FLAME=14
const STONE=0
const CAP=3
const THATCH=10
const HIDE=12
const Profile=preload("res://scripts/fortification_profile.gd")

static func variation(seed:float) -> float:
	return fposmod(sin(seed*127.1+311.7)*43758.5453,1.0)

static func post(b,at:Vector3,height:float,radius:float,detail:bool,pointed:=false) -> void:
	if height<.02:return
	# Alumine ots on maas või talal ja teravatipulise palgi ülemine ots on tipu all peidus,
	# seega neid kaasi ei ehitata.
	var timber:=CylinderMesh.new();timber.radial_segments=7 if detail else 4;timber.rings=1
	timber.height=height;timber.top_radius=radius*.94;timber.bottom_radius=radius
	timber.cap_bottom=false;timber.cap_top=not pointed
	b.primitive(WOOD,timber,Transform3D(Basis.IDENTITY,at+Vector3(0,height*.5,0)))
	if pointed:
		var tip:=CylinderMesh.new();tip.radial_segments=timber.radial_segments;tip.rings=1;tip.cap_top=false;tip.cap_bottom=false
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

## Kariloomakolp ehk bukraanium (sarvedega kolp) kaitsemärgina ukse või värava kohal.
static func bucranium(b,at:Vector3,size:float) -> void:
	b.color=Color(1.08,1.04,.96)
	var skull:=SphereMesh.new();skull.radius=.13*size;skull.height=.3*size;skull.radial_segments=8;skull.rings=5
	b.primitive(CAP,skull,Transform3D(Basis.IDENTITY.scaled(Vector3(1.,1.15,.55)),at))
	var snout:=SphereMesh.new();snout.radius=.08*size;snout.height=.2*size;snout.radial_segments=7;snout.rings=4
	b.primitive(CAP,snout,Transform3D(Basis.IDENTITY.scaled(Vector3(.9,1.3,.6)),at+Vector3(0,-.17*size,.02)))
	b.color=Color(.16,.13,.1)
	for side in [-1,1]:b.box(DARK,at+Vector3(side*.055*size,.01*size,.075*size),Vector3(.05*size,.05*size,.02))
	b.color=Color(1.,.95,.84)
	for side in [-1,1]:
		var base:=at+Vector3(side*.11*size,.07*size,0)
		var mid:=base+Vector3(side*.2*size,.06*size,.03)
		b.bar(CAP,base,mid,.035*size,5)
		b.bar(CAP,mid,mid+Vector3(side*.08*size,.2*size,.02),.025*size,5)
	b.color=Color.WHITE

## Neljakandiline õlgkatus (kõrred jooksevad mööda katusekallet), paksu räästaga; tipus varras.
static func thatch_pyramid(b,half:Vector2,eave:float,rise:float,detail:bool,finial:=.8) -> void:
	var apex:=Vector3(0,eave+rise,0)
	var corners:=[Vector3(-half.x,eave,half.y),Vector3(half.x,eave,half.y),Vector3(half.x,eave,-half.y),Vector3(-half.x,eave,-half.y)]
	for i in 4:
		var p: Vector3=corners[i];var q: Vector3=corners[(i+1)%4]
		var span:=p.distance_to(q);var slope:=Vector2(Vector2(p.x,p.z).length(),rise).length()
		b.triangle(THATCH,p,q,apex,Vector2(0,0),Vector2(span*.5,0),Vector2(span*.25,slope*.62))
		# paks õlgserv
		var drop:=Vector3(0,-.28,0);var out:=Vector3(p.x,0,p.z).normalized()*.03
		b.quad(THATCH,p+drop+out,q+drop+out,q,p,Vector2(span*.5,.18))
		b.quad(THATCH,q+drop+out,p+drop+out,p*Vector3(.9,1,.9)+Vector3(0,.25,0),q*Vector3(.9,1,.9)+Vector3(0,.25,0),Vector2(span*.5,.2))
	if detail:
		b.bar(WOOD,apex-Vector3.UP*.3,apex+Vector3.UP*finial,.07,6)
		for k in 3:b.ring(ROPE,Vector2(.1+k*.04,.1+k*.04),apex.y-.15-k*.16,.022,8)

## Maakividest sokkel ümber puittorni jalami (kuivlaotud, eri suurusega kivid); ukse kohalt vaba.
static func stone_plinth(b,half:Vector2,door:float,detail:bool) -> void:
	if not detail:
		for side in 4:
			var basis:=Basis(Vector3.UP,side*PI*.5)
			var length:=(half.x if side%2==0 else half.y)*2.
			var depth:=half.y if side%2==0 else half.x
			if side==0:
				for sign_ in [-1,1]:b.box(STONE,basis*Vector3(sign_*(length*.25+door*.5),.12,depth),Vector3(length*.5-door,.42,.5),side*PI*.5)
			else:b.box(STONE,basis*Vector3(0,.12,depth),Vector3(length,.42,.5),side*PI*.5)
		return
	var saved:Transform3D=b.pose
	for side in 4:
		var length:float=(half.x if side%2==0 else half.y)*2.+.5
		var depth:float=(half.y if side%2==0 else half.x)+.12
		var x:=-length*.5;var i:=0
		while x<length*.5-.1:
			var w:=.42+variation(side*31.+i*7.3)*.42
			var right:=minf(x+w,length*.5)
			var mid:=(x+right)*.5
			if not (side==0 and absf(mid)<door+.25):
				var h:=.32+variation(side*13.+i*3.1)*.22
				b.pose=saved*Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)*Transform3D(Basis.IDENTITY,Vector3(mid,-.12,depth))
				b.color=Color.WHITE*(.76+variation(side*5.+i)*.34)
				var hw:=(right-x)*.5-.03
				b.stone(STONE,[Vector2(-hw,0),Vector2(hw,0),Vector2(hw*.86,h),Vector2(-hw*.9,h*.95)],.18+variation(i*2.2+side)*.12,.08,.07)
			x=right;i+=1
	b.pose=saved;b.color=Color.WHITE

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
		# The inner timber gallery meets the tower landings along this curtain.
		b.pose=saved*Transform3D(Basis.IDENTITY,Vector3(0,0,.33))
		deck(b,length,1.30,y,detail)
		b.pose=saved
		for fraction in [-.36,.36]:
			post(b,Vector3(fraction*length,-.2,.83),y+.24,.12,detail)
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

# Shape the shaft and the pointed gallery rail from the same continuous logs.
static func watch_floor(b,half: Vector2,hatch: Rect2,y: float,small_door: float,detail: bool) -> void:
	# Cut the real opening through the floor, decking and joists.
	var rows:=ceili(half.x*2.0/(0.245 if detail else 0.72))
	var edges:=PackedFloat32Array([hatch.position.x,hatch.end.x])
	for i in rows+1:edges.append(lerpf(-half.x,half.x,float(i)/rows))
	edges.sort()
	for i in edges.size()-1:
		var left:=edges[i]
		var right:=edges[i+1]
		if right-left<0.015:continue
		var middle:=(left+right)*0.5
		b.color=Color.WHITE*(0.81+variation(i*4.98)*0.25)
		var spans: Array[Vector2]=[Vector2(-half.y,half.y)]
		if middle>hatch.position.x and middle<hatch.end.x:
			spans=[Vector2(-half.y,hatch.position.y),Vector2(hatch.end.y,half.y)]
		for span in spans:
			if span.y-span.x<=0.01:continue
			b.box(WOOD,Vector3(middle,y-0.09,(span.x+span.y)*0.5),Vector3(right-left,0.18,span.y-span.x))
	b.color=Color.WHITE
	for x in [hatch.position.x-0.08,hatch.end.x+0.08]:
		b.box(WOOD,Vector3(x,y-0.23,hatch.get_center().y),Vector3(0.19,0.20,hatch.size.y+0.18))
	for z in [-half.y+0.11,half.y-0.11,hatch.position.y-0.07,hatch.end.y+0.07]:
		var edge: bool=absf(z)>half.y-0.18
		if edge and z>0.0 and small_door>0.0:
			for side in [-1,1]:
				b.box(WOOD,Vector3(side*(half.x+small_door)*0.5,y-0.26,z),Vector3(half.x-small_door,0.25,0.18))
		else:
			b.box(WOOD,Vector3(0,y-0.26,z),Vector3(half.x*2.0 if edge else hatch.size.x+0.29,0.25,0.18))

static func watch_ladder(b,layout: Dictionary,y: float,detail: bool) -> void:
	var top_z: float=layout.ladder_z
	var bottom_z:=top_z+0.31
	var half_width: float=layout.hatch.size.x*0.34
	for side in [-1,1]:
		b.bar(WOOD,Vector3(side*half_width,-0.01,bottom_z),Vector3(side*half_width,y+0.43,top_z-0.037),0.065,7 if detail else 4)
	var rungs:=maxi(1,floori(y/0.29))
	for i in rungs:
		var height:=(i+1)*y/(rungs+1)
		var z:=lerpf(bottom_z,top_z,height/y)+0.04
		b.front_block(ROOF,Vector3(0,height,z),Vector3(half_width*2.0+0.09,0.072,0.12),0.014)
		if detail:
			for side in [-1,1]:
				b.bar(ROOF,Vector3(side*half_width,height,z),Vector3(side*half_width,height,z+0.075),0.022,5)

static func watch_torch(b,at: Vector3,detail: bool) -> void:
	b.bar(WOOD,at-Vector3.UP*0.45,at+Vector3.UP*0.16,0.066,6 if detail else 4)
	b.bar(DARK,at+Vector3.UP*0.05,at+Vector3.UP*0.16,0.099,6 if detail else 4)
	if not detail:return
	for i in 2:
		var side:=Vector3.RIGHT if i==0 else Vector3.BACK
		var bottom:=at+Vector3.UP*0.135
		var top:=bottom+Vector3.UP*0.50
		# Flame shader uses the V axis from the tip down to the wick.
		b.quad(FLAME,top-side*0.16,top+side*0.16,bottom+side*0.16,bottom-side*0.16)

static func gate(b,y:float,detail:bool,age:=0) -> void:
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
		if not detail:
			b.box(WOOD,Vector3(x,1.28,.6),Vector3(.16,2.56,1.48));continue
		var side:=signf(x)
		for i in 6:
			var z:=.6-.74+(i+.5)*1.48/6.
			b.color=Color.WHITE*(.8+variation(i*4.1+x)*.26)
			b.box(WOOD,Vector3(x,1.28,z),Vector3(.11,2.56-variation(i*7.7)*.1,.235))
		b.color=Color.WHITE*.85
		for h in [.42,2.1]:b.box(WOOD,Vector3(x-side*.09,h,.6),Vector3(.07,.17,1.42))
		b.bar(WOOD,Vector3(x-side*.09,.5,.6-.6),Vector3(x-side*.09,2.02,.6+.6),.06,5)
		b.color=Color.WHITE
	# Väravapostid: kõrged nikerdatud postid läbikäigu ees (rõngad ja nupp); kiviajal kolp sillusel.
	for side in [-1,1]:
		var at:=Vector3(side*1.98,0,-1.05)
		b.color=Color.WHITE*.92
		post(b,at,y+1.85,.2,detail)
		if detail:
			for k in 4:
				var ring_y:=y*.35+k*(y+1.2-y*.35)/4.
				b.ring(ROPE,Vector2(.215,.215),ring_y,.035,8,at)
			var knob:=SphereMesh.new();knob.radius=.23;knob.height=.4;knob.radial_segments=8;knob.rings=4
			b.primitive(WOOD,knob,Transform3D(Basis.IDENTITY,at+Vector3(0,y+2.0,0)))
		b.color=Color.WHITE
	if detail:
		for side in [-1,1]:
			b.pose=saved*Transform3D(Basis.IDENTITY,Vector3(side*2.7,0,0))
			stone_plinth(b,Vector2(.86,.86),-1.0,detail)
		b.pose=saved
		if age==0:bucranium(b,Vector3(0,y+.42,-1.12),1.1)
