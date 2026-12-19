extends RefCounted

## A paired curtain along actual road splines. Leave the intersection and
## cross streets clear. Only a built course gets a first-person obstacle.
const STONE=preload("res://assets/painted/stone.webp")
const OCHRE:=Color("d9b78c")
const LIGHT:=Color("f1d8ac")
const SAND:=Color("dbbe97")
const SHADE:=Color("9e805e")
const BLUE:=Color("275a76")
const OAK:=Color("774124")
var masonry:Array=[]
var trim:Array=[]
var blocked:Dictionary={}
var atlas:=false

func box(p:Vector3,yaw:float,w:float,h:float,d:float,color:Color,rock:=true)->void:
	var group:=masonry if rock else trim
	group.append([Transform3D(Basis(Vector3.UP,yaw).scaled_local(Vector3(w,h,d)),p),color])

func install(parent:Node3D)->void:
	for group:Array in [masonry,trim]:
		if group.is_empty():continue
		var material:=StandardMaterial3D.new()
		material.vertex_color_use_as_albedo=true
		material.roughness=.94
		if not atlas and is_same(group,masonry):
			material.albedo_texture=STONE
			material.uv1_triplanar=true
			material.uv1_world_triplanar=true
			material.uv1_scale=Vector3.ONE*.28
		var mesh:=BoxMesh.new()
		mesh.material=material
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=mesh
		batch.instance_count=group.size()
		for i in group.size():
			batch.set_instance_transform(i,group[i][0])
			batch.set_instance_color(i,group[i][1])
		var node:=MultiMeshInstance3D.new()
		node.name="LongWalls" if is_same(group,masonry) else "GateTrim"
		node.multimesh=batch
		if not atlas:node.visibility_range_end=280.
		parent.add_child(node)
		group.clear()

func map_span(a:Vector3,b:Vector3,half_width:float,height:Callable)->void:
	atlas=true
	var axis:=(b-a).normalized()
	var normal:=Vector3(-axis.z,0,axis.x)
	var mid:=(a+b)*.5
	if a.distance_squared_to(b)<.00001:return
	for sign_x:float in [-1.,1.]:
		var place:=mid+normal*(half_width+.023)*sign_x
		place.y=float(height.call(place))+.031
		box(place,atan2(axis.x,axis.z),.023,.073,a.distance_to(b)+.006,OCHRE)

func remember(a:Vector2,b:Vector2,radius:float)->void:
	var start:=Vector2i(((a.min(b)-Vector2.ONE*radius)/8.).floor())
	var end:=Vector2i(((a.max(b)+Vector2.ONE*radius)/8.).floor())
	for x in range(start.x,end.x+1):
		for z in range(start.y,end.y+1):
			var key:=Vector2i(x,z)
			if not blocked.has(key):blocked[key]=[]
			blocked[key].append([a,b,radius*radius])

func obstructs(p:Vector2)->bool:
	for item:Array in blocked.get(Vector2i((p/8.).floor()),[]):
		if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,item[0],item[1]))<item[2]:return true
	return false

func tower(point:Vector3,yaw:float)->void:
	box(point+Vector3.UP*1.52,yaw,2.52,4.96,2.72,SAND)
	box(point+Vector3.UP*3.93,yaw,2.8,.29,2.98,LIGHT)
	box(point+Vector3.UP*4.15,yaw,2.68,.22,2.87,SHADE)
	var rot:=Basis(Vector3.UP,yaw)
	for sign_x:float in [-1.,1.]:
		for z in [-1.,0.,1.]:
			box(point+rot*Vector3(sign_x*1.07,4.53,z),yaw,.52,.65,.59,LIGHT)
		box(point+rot*Vector3(0,4.53,sign_x*1.12),yaw,.62,.65,.55,SAND)
		box(point+rot*Vector3(0,3.06,sign_x*1.38),yaw,.16,.68,.05,Color("2b211c"),false)
		box(point+rot*Vector3(sign_x*1.27,1.,0),yaw,.08,2.,.96,OAK,false)
	box(point+Vector3.UP*5.14,yaw,.095,2.1,.095,OAK,false)
	box(point+rot*Vector3(.57,5.83,0),yaw,1.08,.64,.06,BLUE,false)
	box(point+rot*Vector3(.84,5.83,0),yaw,.15,.65,.07,LIGHT,false)

func span(a:Vector2,b:Vector2,offset:Vector2,dist:float,width:float,height:Callable,obstacles:Array)->void:
	var length:=a.distance_to(b)
	if length<.1:return
	var center:=(a+b)*.5
	# Open the center of every tile for junctions, the terminal and gates.
	if center.length()<13.:return
	var axis:=(b-a)/length
	var outward:=Vector2(-axis.y,axis.x)
	var yaw:=atan2(axis.x,axis.y)
	var interval:=fposmod(dist,52.)
	if interval<5.5:return
	var is_tower:=interval<5.5+length
	for sign_x:float in [-1.,1.]:
		var p:=center+outward*(width+2.35)*sign_x
		var free:=true
		for ob:Array in obstacles:
			if absf(ob[0]-p.x)<float(ob[2])+2. and absf(ob[1]-p.y)<float(ob[3])+2.:
				free=false
				break
		if not free:continue
		p+=offset
		var ground:=float(height.call(p.x,p.y))
		if ground<=.14:continue
		var point:=Vector3(p.x,ground,p.y)
		var d:=length+.12
		if is_tower:
			tower(point,yaw)
			remember(p-axis*.5,p+axis*.5,1.66)
		else:
			box(point+Vector3.UP*.94,yaw,1.02,3.55,d,SAND)
			box(point+Vector3.UP*2.7,yaw,1.19,.25,d,LIGHT)
			for k:float in [-.25,.25]:
				var pos:=p+axis*k*length
				box(Vector3(pos.x,ground+3.06,pos.y),yaw,.87,.53,d*.29,OCHRE)
			remember(p-axis*length*.5,p+axis*length*.5,.81)

# Connect the local end of a district corridor to the working harbor.
# Sit the two guard towers outside the cart lane, with a walk above it.
func terminal(view:Node3D,parent:Node3D,link:Dictionary,buildings:Array)->void:
	var path:Array=link.get("access",[])
	if path.size()<8 or link.get("closed",false):return
	var points:=PackedVector2Array()
	for step:Dictionary in path:points.append(Vector2(step.x,step.z))
	for i in range(1,points.size()):
		var p:Vector2=(points[i-1]+points[i])*.5
		var forward:Vector2=points[i]-points[i-1]
		var y:=float(view.display_height(p.x,p.y))
		if y<=0:continue
		var yaw:=atan2(forward.x,forward.y)
		var stone:Color=SAND if i%3 else LIGHT
		box(Vector3(p.x,y-.06,p.y),yaw,2.88,.21,forward.length()+.045,stone)
	if link.get("stage",0)!=2:
		install(parent)
		return
	for i in range(6,mini(24,points.size()-3)):
		var p:Vector2=points[i]
		var forward:Vector2=(points[i+3]-points[i-3]).normalized()
		var lateral:=Vector2(forward.y,-forward.x)
		var free:=true
		var levels:=[]
		for side:float in [-1.,1.]:
			var foot:=p+lateral*3.6*side
			var y:=float(view.display_height(foot.x,foot.y))
			if y<=.1:free=false
			levels.append(y)
			for site:Dictionary in buildings:
				if site.get("virtual",false) or float(site.get("hp",0))<=0.:continue
				if foot.distance_to(Vector2(site.x,site.z))<8.:free=false;break
		if not free or absf(levels[0]-levels[1])>.48:continue
		var yaw:=atan2(forward.x,forward.y)
		var high:=maxf(levels[0],levels[1])
		for side:float in [-1.,1.]:
			var foot:=p+lateral*3.6*side
			tower(Vector3(foot.x,high,foot.y),yaw)
			remember(foot-forward*.42,foot+forward*.42,1.66)
		approach_walls(view,points,i,buildings)
		var deck:=Vector3(p.x,high+3.99,p.y)
		box(deck,yaw,4.92,.49,2.23,SAND)
		for edge:float in [-1.,1.]:
			var offset:=Vector3(forward.x,0,forward.y)*edge
			box(deck+offset+Vector3.UP*.43,yaw,5.,.53,.32,LIGHT)
			for j in 5:
				box(deck+offset+Vector3.UP*.87+Vector3(lateral.x,0,lateral.y)*(j-2),yaw,.52,.45,.37,OCHRE)
		break
	install(parent)

# Follow the district access as far as the crossroads. A small moving
# average removes the stair steps of the metre-wide local navigation map.
# Project each shared joint once so curved sections meet with no daylight.
func approach_walls(view:Node3D,points:PackedVector2Array,start:int,buildings:Array)->void:
	var chain:=PackedVector2Array()
	for i in range(start,points.size()-3,2):
		if points[i].length()<=14.:break
		var point:=Vector2.ZERO
		for j in range(-3,4):point+=points[i+j]
		chain.append(point/7. if i>start else points[i])
	if chain.size()<3:return
	for side:float in [-1.,1.]:
		var last:=Vector2.ZERO
		var length:=0.
		for i in chain.size():
			var tangent:Vector2=(chain[mini(i+2,chain.size()-1)]-chain[maxi(i-2,0)]).normalized()
			var joint:=chain[i]+Vector2(tangent.y,-tangent.x)*(3.6*side)
			var a:=last
			last=joint
			if i==0:continue
			var d:=a.distance_to(joint)
			if d<.24 or d>4.65:continue
			var p:Vector2=(a+joint)*.5
			length+=d
			# Leave cross passages every 40 m, even on an empty shore.
			if length>40. and fposmod(length,40.)<5.:continue
			var y:=float(view.display_height(p.x,p.y))
			if y<.14:continue
			var clear:=true
			for ob:Dictionary in buildings:
				if ob.get("virtual",false) or float(ob.get("hp",0))<=0.:continue
				var center:=Vector2(ob.x,ob.z)
				if center.distance_squared_to(p)<64.:
					clear=false
					break
				if ob.has("landEntry") and Vector2(ob.landEntry.x,ob.landEntry.z).distance_squared_to(p)<16.:
					clear=false
					break
			if not clear:continue
			for center:Vector2 in points:
				if center.distance_squared_to(Geometry2D.get_closest_point_to_segment(center,a,joint))<5.29:
					clear=false
					break
			if not clear:continue
			var axis:=(joint-a)/d
			var yaw:=atan2(axis.x,axis.y)
			var point:=Vector3(p.x,y,p.y)
			box(point+Vector3.UP*.85,yaw,.92,3.21,d+.22,SAND)
			box(point+Vector3.UP*2.52,yaw,1.08,.24,d+.22,LIGHT)
			for k in maxi(1,roundi(d/1.26)):
				var pos:=a.lerp(joint,(k+.5)/maxi(1,roundi(d/1.26)))
				box(Vector3(pos.x,y+2.86,pos.y),yaw,.81,.52,minf(.68,d*.68),OCHRE)
			remember(a,joint,.76)
