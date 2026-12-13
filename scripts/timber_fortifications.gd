extends RefCounted
## Original modular timber geometry based on the player's visual reference.
## Material slots are shared with FortificationModels; keeping this helper
## independent avoids a circular preload of its MeshBuilder.
const STONE=0
const WOOD=1
const EARTH=2
const IRON=4
const DARK=5
const ROOF=8
const ROPE=9
const FLAME=14
const BLUE_WOOD=15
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
static func watch_log(b,foot: Vector3,top: Vector3,radius: float,band: Vector2,detail: bool,seed: float) -> void:
	var sides:=8 if detail else 4
	var color:=Color.WHITE*(0.78+variation(seed)*0.32)
	var cut:=[foot.y,band.x-0.04,band.x,band.y,band.y+0.04,top.y] if detail else [foot.y,band.x,band.y,top.y]
	var rings: Array[PackedVector3Array]=[]
	for height: float in cut:
		var ratio:=inverse_lerp(foot.y,top.y,height)
		var center:=foot.lerp(top,ratio)
		var ring:=PackedVector3Array()
		for i in sides:
			var angle:=TAU*float(i)/sides+seed
			var width:=radius*lerpf(1.0,0.84,ratio)*(0.94+variation(seed+i*11.7)*0.16)
			ring.append(center+Vector3(cos(angle)*width,0.0,sin(angle)*width))
		rings.append(ring)
	b.color=color
	for j in rings.size()-1:
		var painted:=j==(2 if detail else 1)
		var center_z:=lerpf(foot.z,top.z,inverse_lerp(foot.y,top.y,cut[j]))
		for i in sides:
			var n:=(i+1)%sides
			var outside: bool=(rings[j][n].z+rings[j][i].z)*0.5>center_z
			b.quad(BLUE_WOOD if painted and outside else WOOD,rings[j][n],rings[j][i],rings[j+1][i],rings[j+1][n])
	var point:=top+Vector3(0.025,radius*(2.1+variation(seed)),0.012)
	for i in sides:
		b.triangle(WOOD,rings[-1][(i+1)%sides],rings[-1][i],point)
	b.color=Color.WHITE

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

static func watch_canopy(b,half: Vector2,y: float,small: bool,detail: bool) -> void:
	var slope:=0.08 if small else 0.165
	var count:=ceili(half.x*2.0/(0.24 if detail else 0.70))
	var width:=half.x*2.0/count
	b.pose=Transform3D(Basis(Vector3.RIGHT,slope),Vector3(0,y,0))
	b.box(DARK,Vector3(0,-0.062,0),Vector3(half.x*2.0-0.045,0.11,half.y*2.0-0.10))
	for i in count:
		b.color=Color.WHITE*(0.75+variation(i*3.79)*0.31)
		var depth:=half.y+((variation(i+4.0)-0.5)*0.10 if detail else 0.0)
		var x: float=-half.x+(i+0.5)*width
		var irregularity:=(variation(i*8.01)-0.5)*0.017 if detail else 0.0
		var front_shift:=(variation(i*6.37)-0.5)*0.085 if small and detail else 0.0
		var thickness:=lerpf(0.13,0.185,variation(i*7.9)) if small else 0.11
		b.box(ROOF,Vector3(x,irregularity,front_shift),Vector3(width-0.012,thickness,depth*2.0))
		if small and detail:
			b.front_block(WOOD,Vector3(x,irregularity,front_shift+depth),Vector3(width-0.023,thickness*0.91,0.026),0.015)
	b.color=Color.WHITE
	for z in [-half.y,half.y]:
		b.box(WOOD,Vector3(0,-0.075,z),Vector3(half.x*2.0+0.16,0.18,0.16))
	for x in [-half.x+0.02,half.x-0.02]:
		b.box(WOOD,Vector3(x,-0.06,0),Vector3(0.15,0.21,half.y*2.0))
	b.pose=Transform3D.IDENTITY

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

# Surface detailing from the approved drawing. Leave the walk, walls and ladder
# coordinates unchanged so the existing navigation and saved towers still work.
static func village_watch_details(b,layout:Dictionary,y:float,roof_y:float,detail:bool) -> void:
	var base:Vector2=layout.base
	var rim:Vector2=layout.rim
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]:
			b.color=Color.WHITE*(0.78+variation(x*4.7+z*2.8)*0.27)
			b.front_block(STONE,Vector3(x*(base.x-0.09),0.047,z*(base.y-0.09)),Vector3(0.49,0.22,0.47),0.07,x*z*0.22)
			b.color=Color.WHITE
			var pivot:=Vector3(x*rim.x,roof_y-z*rim.y*0.08,z*rim.y)
			for axis:Vector3 in [Vector3(-x,0,0),Vector3(0,0,-z)]:
				b.bar(ROOF,pivot-Vector3.UP*0.78,pivot+axis*0.56-Vector3.UP*0.16,0.090,7 if detail else 4)
			if detail:
				var tie:=pivot-Vector3.UP*0.75
				for dy in [-0.065,0.0,0.065]:
					b.ring(ROPE,Vector2(0.196,0.196),tie.y+dy,0.019,7,Vector3(tie.x,0,tie.z))
	# Keep the entrance light beside the clear opening.
	watch_torch(b,Vector3(-float(layout.door)-0.23,y-0.55,base.y+0.12),detail)

static func watch_tower(b,y: float,small: bool,detail: bool) -> void:
	var layout:=Profile.timber_tower_layout(small)
	var base: Vector2=layout.base
	var rim: Vector2=layout.rim
	var band:=Vector2(y*0.47,y*0.57)
	var roof_y:=y+2.28 if small else y+2.59
	var parapet:=0.68 if small else 0.87
	var door: float=layout.door
	for side in 4:
		var rotation:=Basis(Vector3.UP,side*PI*0.5)
		b.pose=Transform3D(rotation,Vector3.ZERO)
		var foot_width:=base.x if side%2==0 else base.y
		var foot_depth:=base.y if side%2==0 else base.x
		var top_width:=rim.x if side%2==0 else rim.y
		var top_depth:=rim.y if side%2==0 else rim.x
		# Side doorways on the large tower meet the existing elevated wall walk.
		var wall_passage:=not small and side%2==1
		var counts:=ceili(foot_width*2.0/(0.30 if small else 0.36 if detail else 0.45))
		var gap_count:=maxi(1,ceili(door/(foot_width*2.0/counts)))
		for i in counts:
			var position:=(i+0.5)/counts*2.0-1.0
			var x: float=position*foot_width
			var lean: float=position*top_width
			var radius:=foot_width/counts*1.22
			var top:=y+parapet+(variation(i*6.7+side*19.0)-0.5)*0.18
			if side==0 and absf(x)<door+radius*0.8:continue
			if wall_passage and absf(lean)<0.99:top=y-0.58
			watch_log(b,Vector3(x,-1.05,foot_depth),Vector3(lean,top,top_depth),radius,band,detail,i*2.31+side*11.2)
		for height in [0.18,y-0.12]:
			var fraction:=clampf(height/y,0,1)
			var depth:=lerpf(foot_depth,top_depth,fraction)+0.135
			var half:=lerpf(foot_width,top_width,fraction)+0.14
			if side==0 and height<2.22:
				for sign_ in [-1,1]:
					b.front_block(ROOF,Vector3(sign_*(half+door)*0.5,height,depth),Vector3(half-door,0.15,0.17),0.022)
			else:
				b.front_block(ROOF,Vector3(0,height,depth),Vector3(2.0*half,0.16,0.18),0.022)
		if side==0:
			var lintel_height:=minf(2.25,y-0.11)
			var door_depth:=lerpf(foot_depth,top_depth,lintel_height/y)
			b.front_block(WOOD,Vector3(0,lintel_height,door_depth),Vector3(door*2.0+0.48,0.18,0.30),0.035)
			for sign_ in [-1,1]:
				b.bar(WOOD,Vector3(sign_*(door+0.13),-0.70,foot_depth),Vector3(sign_*(door+0.09),lintel_height,door_depth),0.14,8 if detail else 4)
			for line in maxi(0,roundi((y-lintel_height-0.23)/0.25)):
				b.box(WOOD,Vector3(0,lintel_height+0.22+line*0.25,door_depth-0.06-line*0.009),Vector3(door*2.0+0.26,0.253,0.16))
			for i in gap_count*2:
				var x:=lerpf(-door,door,(i+0.5)/(gap_count*2))
				post(b,Vector3(x,y-0.03,top_depth),parapet-0.18,door/gap_count*0.59,detail,true)
		if wall_passage:
			for step in 3:
				b.box(WOOD,Vector3(0,y-0.55+(step+1)*0.55/3.0-0.058,top_depth+0.27-step*0.21),Vector3(1.74,0.12,0.25))
	b.pose=Transform3D.IDENTITY
	for x in [-1.0,1.0]:
		for z in [-1.0,1.0]:
			var foot:=Vector3(x*base.x,-0.86,z*base.y)
			var top:=Vector3(x*rim.x,roof_y-z*rim.y*(0.08 if small else 0.165),z*rim.y)
			b.bar(WOOD,foot,top,0.193 if small else 0.258,8 if detail else 5)
			for offset in [Vector3(-x*0.53,0,0),Vector3(0,0,-z*0.53)]:
				b.bar(WOOD,top-Vector3.UP*0.62,top+offset-Vector3.UP*0.11,0.066 if small else 0.087,6 if detail else 4)
	watch_floor(b,rim+Vector2(0.07,0.06),layout.hatch,y,door if small else 0.0,detail)
	watch_ladder(b,layout,y,detail)
	# Body floor and a shallow threshold instead of a stair against the door.
	b.box(WOOD,Vector3(0,-0.035,0),Vector3(base.x*2.0-0.14,0.095,base.y*2.0-0.12))
	b.front_block(WOOD,Vector3(0,-0.012,base.y+0.11),Vector3(door*2.0+0.21,0.12,0.39),0.026)
	watch_canopy(b,layout.roof,roof_y,small,detail)
	if small:village_watch_details(b,layout,y,roof_y,detail)
	for point in [Vector2(-rim.x,-rim.y),Vector2(rim.x,-rim.y)]:
		watch_torch(b,Vector3(point.x,roof_y-point.y*(0.08 if small else 0.165)+0.45,point.y),detail)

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
