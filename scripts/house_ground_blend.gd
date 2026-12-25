extends RefCounted
## Lets a house grow out of its ground: bare earth under the eaves, a trodden patch at the
## door, and what nobody mows along a wall (rank grass, nettles, ferns, mallows, stones).
## Appearance only. Collected during the building pass, planted in cells of the tile.
const Meadow=preload("res://scripts/near_meadow.gd")
const Shades=preload("res://scripts/detail_contact_shades.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Fence=preload("res://scripts/house_fence.gd")
const Yard=preload("res://scripts/house_domestic_yard.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Fittings=preload("res://scripts/heritage_fittings.gd")
const CELL:=28.
const REACH:=105.
## How far the plants of the wall foot stand out from it.
const STRIP:=.52
const MALLOWS:=[Color("d8798f"),Color("efe6da"),Color("a8324a"),Color("e2b04a")]
static var meshes:={}
static var earth:ShaderMaterial
var view:Node3D
var age:=0
var habit:Array
var cells:={}
var soil_at:=PackedVector3Array()
var soil_uv:=PackedVector2Array()
var soil_tint:=PackedColorArray()
var r:=RandomNumberGenerator.new()
## Extra height of the ground under a plant, set while a bank is being planted.
var rise:=Callable()

func _init(view_:Node3D,age_:int)->void:
	view=view_
	age=age_
	habit=Meadow.habit(view.ground_cover.biome if is_instance_valid(view.ground_cover) else "grassland")

## Outer wall lines on the tile: [a, b, outward, foot height].
func lines(model:Node3D,design:Dictionary)->Array:
	var pose:Transform3D=model.transform*(model.get_child(0) as Node3D).transform
	var result:=[]
	for edge:Array in Shades.building_edges(design):
		var a:=pose*Vector3(edge[0].x,0.,edge[0].y)
		var b:=pose*Vector3(edge[1].x,0.,edge[1].y)
		var out:=pose.basis*Vector3(edge[2].x,0.,edge[2].y)
		result.append([Vector2(a.x,a.z),Vector2(b.x,b.z),Vector2(out.x,out.z).normalized(),(a.y+b.y)*.5])
	return result

## Every new building raises the whole town again; what stood before keeps its plants.
func add(model:Node3D,building:Dictionary,design:Dictionary)->void:
	if not building.get("ready",true) or building.type in ["field","bridge","dock","harbor","quay","breakwater","harborcrane"]:return
	var known:Dictionary=view.get_meta("wall_foot",{})
	view.set_meta("wall_foot",known)
	var key:=hash([building.x,building.z,building.type,age,model.transform,building.get("wallAngle",0),design.hash()])
	if not known.has(key):
		var part:=apart(survey.bind(model,building,design))
		if known.size()>400:known.clear()
		known[key]=part
	merge(known[key])

## What one piece of work plants and spreads, kept for the next time.
func apart(work:Callable)->Array:
	var kept:=[cells,soil_at,soil_uv,soil_tint]
	cells={};soil_at=PackedVector3Array();soil_uv=PackedVector2Array();soil_tint=PackedColorArray()
	work.call()
	var part:=[cells,soil_at,soil_uv,soil_tint]
	cells=kept[0];soil_at=kept[1];soil_uv=kept[2];soil_tint=kept[3]
	return part

func merge(part:Array)->void:
	for cell:Vector2i in part[0]:
		if not cells.has(cell):cells[cell]={}
		for kind:String in part[0][cell]:
			if not cells[cell].has(kind):cells[cell][kind]=PackedFloat32Array()
			cells[cell][kind].append_array(part[0][cell][kind])
	soil_at.append_array(part[1]);soil_uv.append_array(part[2]);soil_tint.append_array(part[3])

func survey(model:Node3D,building:Dictionary,design:Dictionary)->void:
	r.seed=hash([roundi(float(building.x)*4.),roundi(float(building.z)*4.),str(building.type)])
	if building.type in Profile.WALLS:
		var at:=Vector2(building.x,building.z)
		var axis:=Vector2.from_angle(-Profile.angle(building))
		var half:=Profile.span(building)*.5
		for side:float in [-1.,1.]:
			var out:=axis.orthogonal()*side
			var edge:=at+out*(.42 if building.type=="palisade" else .85)
			if building.type!="palisade" or side<0. or age>=5:plant(edge-axis*half,edge+axis*half,out,.8,[],false)
		return
	if design.is_empty() or model.get_child_count()==0 or not model.get_child(0) is Node3D:return
	if design.get("pier") is Dictionary:return
	var doors:=[]
	var origin:=Collision.origin(design)
	var pose:Transform3D=model.transform*(model.get_child(0) as Node3D).transform
	for opening in design.get("openings",[]):
		if opening.type!="door" or opening.group!="outer":continue
		var p:Vector2=(Plan.point(opening.point)-origin)/Plan.PX_PER_M
		var at:=pose*Vector3(p.x,0.,p.y)
		doors.append(Vector2(at.x,at.z))
	var walls:=lines(model,design)
	for w:Array in walls:
		if absf(float(w[3])-float(view.display_height((w[0].x+w[1].x)*.5,(w[0].y+w[1].y)*.5)))>.85:continue
		var front:=doors.any(func(d):return Geometry2D.get_closest_point_to_segment(d,w[0],w[1]).distance_to(d)<.7)
		var worn:=.92 if front else r.randf_range(.45,.78)
		band(w[0],w[1],w[2],1.25 if front else r.randf_range(.75,1.05),worn)
		plant(w[0],w[1],w[2],.55 if front else 1.,doors,building.type in ["house","hall","inn","farm"])
	for d:Vector2 in doors:
		var best:Array=[];var near:=1.5
		for w:Array in walls:
			var gap:=Geometry2D.get_closest_point_to_segment(d,w[0],w[1]).distance_to(d)
			if gap<near:near=gap;best=w
		if not best.is_empty():threshold(d,best[2])
	if design.get("yard") is Array:
		for wall:Dictionary in Fence.layout(design):
			if wall.kind=="gateLine":continue
			var ends:=[]
			for p:Vector2 in [Plan.point(wall.a),Plan.point(wall.b)]:
				var q:Vector2=(p-origin)/Plan.PX_PER_M
				var at:=pose*Vector3(q.x,0.,q.y)
				ends.append(Vector2(at.x,at.z))
			if ends[0].distance_to(ends[1])<.5:continue
			var out:Vector2=(ends[1]-ends[0]).normalized().orthogonal()
			var thick:=.34 if "tone" in str(wall.kind).to_lower() else .12
			for side:float in [-1.,1.]:plant(ends[0]+out*side*thick,ends[1]+out*side*thick,out*side,.62,doors,false)

func soil_vertex(at:Vector3,alpha:float,shade:float)->void:
	soil_uv.append(Vector2(at.x,at.z)*.47)
	soil_tint.append(Color(shade,shade,shade,alpha))
	soil_at.append(at)

## `trodden` earth is dry and pale, like the ways it leads to; soil at a wall stays dark.
func corner(p:Vector2,alpha:float,shade:float,trodden:=0.)->void:
	soil_uv.append(p*.47)
	soil_tint.append(Color(shade,shade+trodden*.5,shade,alpha))
	soil_at.append(Vector3(p.x,float(view.display_height(p.x,p.y))+.026,p.y))

## Earth bared by the drip of the eaves, closed round the corners of the house.
func band(a:Vector2,b:Vector2,out:Vector2,wide:float,worn:float)->void:
	var length:=a.distance_to(b)
	if length<.2:return
	var axis:=(b-a)/length
	var steps:=maxi(1,ceili(length/.7))
	var rows:=[-.10,.30,.68,1.]
	var tint:=[worn,worn*.95,worn*.52,0.]
	for i in steps:
		for k in 3:
			var q:=[]
			for c:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var s:=length*(i+c.x)/steps
				var reach:=wide*(1.+.22*sin(a.x+a.y*1.7+s*1.9))
				q.append([a+axis*s+out*float(rows[k+c.y])*reach,tint[k+c.y]])
			for j:int in [0,1,2,0,2,3]:corner(q[j][0],q[j][1],.42)
	for end in 2:
		var at:=a if end==0 else b
		var side:=-axis if end==0 else axis
		for i in 4:
			var u:=out*cos(PI*.5*i/4.)+side*sin(PI*.5*i/4.)
			var v:=out*cos(PI*.5*(i+1)/4.)+side*sin(PI*.5*(i+1)/4.)
			for t:Array in [[at,worn,at+u*wide*.5,worn*.7,at+v*wide*.5,worn*.7],[at+u*wide*.5,worn*.7,at+u*wide,0.,at+v*wide*.5,worn*.7],[at+v*wide*.5,worn*.7,at+u*wide,0.,at+v*wide,0.]]:
				for j in 3:corner(t[j*2],t[j*2+1],.42)

## Where feet leave the doorstep the earth is bare and runs out into the grass.
func threshold(d:Vector2,out:Vector2,wide:=1.15,reach:=0.)->void:
	var side:=out.orthogonal()
	var far:=reach if reach>0. else r.randf_range(2.3,3.1)
	var n:=9 if reach>0. else 6
	var narrow:=.35 if reach<=0. else wide*.55
	for i in n:
		for j in 4:
			var q:=[]
			for c:Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var t:=float(i+c.x)/n
				var x:=float(j+c.y)/2.-1.
				q.append([d+out*(t*far-.1)+side*x*(wide-narrow*t+.12*sin(t*7.+d.x)),.95*(1.-pow(absf(x),2.2))*(1.-smoothstep(.45,1.,t))])
			for k:int in [0,1,2,0,2,3]:corner(q[k][0],q[k][1],.5,.35 if reach<=0. else 1.)

func put(kind:String,at:Vector2,turn:float,size:float,high:float,tone:Color,sink:=.015)->void:
	var key:=Vector2i((at/CELL).floor())
	if not cells.has(key):cells[key]={}
	var lists:Dictionary=cells[key]
	if not lists.has(kind):lists[kind]=PackedFloat32Array()
	var origin:=Vector2(key)*CELL
	var cs:=cos(turn)*size;var sn:=sin(turn)*size
	var y:=float(view.display_height(at.x,at.y))-sink+(float(rise.call(at)) if rise.is_valid() else 0.)
	lists[kind].append_array(PackedFloat32Array([cs,0.,sn,at.x-origin.x,0.,high,0.,y,-sn,0.,cs,at.y-origin.y,tone.r,tone.g,tone.b,1.]))

func plant(a:Vector2,b:Vector2,out:Vector2,lush:float,doors:Array,garden:bool)->void:
	var length:=a.distance_to(b)
	if length<.3:return
	var axis:=(b-a)/length
	var green:=float(habit[0])*lush
	var tone:Color=habit[2]
	var cover:Node=view.ground_cover
	var phase:=r.randf()*TAU
	for i in int(length*(13. if green>0. else 2.)):
		var s:=r.randf()*length
		var away:=pow(r.randf(),1.5)
		var p:=a+axis*s+out*(.03+away*STRIP)
		var roll:=r.randf();var big:=r.randf();var turn:=r.randf()*TAU
		if doors.any(func(d):return absf((p-d).dot(axis))<.85 and p.distance_to(d)<1.9):continue
		if absf(p.x)>112. or absf(p.y)>97.:continue
		if is_instance_valid(cover) and (cover.on_road(p,.05) or cover.on_local_trail(p,.05)):continue
		# Clumps, with bare stretches between them; corners are never mown.
		var ends:=1.-smoothstep(.2,1.1,minf(s,length-s))
		var clump:=.5+.5*sin(s*1.35+phase)*cos(s*.61-phase*1.7)
		var rank:=clampf(clump*.85+ends*.45,0.,1.)
		if roll<.055:
			var size:=lerpf(.35,1.15,big*big)
			put("stone",p,turn,size,size*.8,Color(.86,.84,.78)*r.randf_range(.75,1.1),.05*size)
			continue
		if green<=0. or r.randf()>green*(.22+.95*rank):continue
		var warm:=r.randf_range(.78,1.08)
		var hue:=Color(tone.r*warm,tone.g*warm,tone.b*warm)
		if roll<.13 and rank>.5 and away<.75:put("nettle",p,turn,lerpf(.8,1.25,big),lerpf(.7,1.35,big)*(.7+.5*rank),hue)
		elif roll<.185 and rank>.42:put("fern",p,turn,lerpf(.7,1.3,big),lerpf(.7,1.2,big),hue)
		elif garden and age>0 and roll<.205 and rank>.35 and away<.6 and out.y>-.4:put("mallow%d"%posmod(int(a.x+a.y*3.+s*.4),MALLOWS.size()),p,turn,lerpf(.85,1.1,big),lerpf(.8,1.25,big),hue)
		elif roll<.25:put("bloom",p,turn,.62,.85,Meadow.BLOOMS[int(r.randf()*4.99)])
		elif roll<.42:put("tall_lite",p,turn,.75+.4*big,.55+.55*rank,hue)
		elif roll<.55:put("herb",p,turn,1.1+.7*big,1.2+.8*big,hue)
		else:put("sward",p,turn,.72+.4*big,.62+.55*rank,hue)

func install(parent:Node3D)->void:
	if not soil_at.is_empty():
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		var up:=PackedVector3Array();up.resize(soil_at.size());up.fill(Vector3.UP)
		arrays[Mesh.ARRAY_VERTEX]=soil_at;arrays[Mesh.ARRAY_NORMAL]=up
		arrays[Mesh.ARRAY_TEX_UV]=soil_uv;arrays[Mesh.ARRAY_COLOR]=soil_tint
		var bare:=ArrayMesh.new();bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var node:=MeshInstance3D.new()
		node.name="HouseEarth"
		node.mesh=bare
		node.material_override=soil()
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	for key:Vector2i in cells:
		for kind:String in cells[key]:
			var data:PackedFloat32Array=cells[key][kind]
			var many:=MultiMesh.new()
			many.transform_format=MultiMesh.TRANSFORM_3D
			many.use_colors=true
			many.mesh=mesh(kind)
			many.instance_count=data.size()/16
			many.buffer=data
			var node:=MultiMeshInstance3D.new()
			node.name="WallFoot_%s_%d_%d"%[kind,key.x,key.y]
			node.multimesh=many
			if kind!="stone":node.material_override=Meadow.paint(REACH)
			node.position=Vector3(key.x*CELL,0.,key.y*CELL)
			node.visibility_range_end=REACH+CELL
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)

static func soil()->ShaderMaterial:
	if earth==null:
		earth=Yard.soil_material(false).duplicate() as ShaderMaterial
		earth.set_shader_parameter("soil",Color("a08560"))
		earth.set_shader_parameter("earth_tone",.62)
		earth.render_priority=2
	return earth

static func mesh(kind:String)->ArrayMesh:
	if kind=="stone":return Fittings.mesh("foot")
	if meshes.has(kind):return meshes[kind]
	if kind=="nettle":meshes[kind]=stalks(5,.55,.10,6,Color("55762f"),Color.BLACK)
	elif kind=="fern":meshes[kind]=fern()
	elif kind.begins_with("mallow"):meshes[kind]=stalks(3,1.35,.12,7,Color("5f7d3a"),MALLOWS[int(kind.right(1))])
	else:return Meadow.mesh(kind)
	return meshes[kind]

class Leafage:
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray()
	func tri(p:Vector3,q:Vector3,s:Vector3,tone:Color,up:Vector3)->void:
		for x:Vector3 in [p,q,s]:
			var t:=tone.srgb_to_linear();t.a=clampf(x.y/1.1,0.,1.)
			v.append(x);n.append(up);c.append(t)
	func done()->ArrayMesh:
		var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=c
		var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return result

## Upright stalks with leaves in pairs; blossoms along the upper half when given a colour.
static func stalks(count:int,high:float,leaf:float,pairs:int,green:Color,blossom:Color)->ArrayMesh:
	var k:=Leafage.new()
	var rnd:=RandomNumberGenerator.new();rnd.seed=hash([count,high,blossom])
	for i in count:
		var root:=Vector3(rnd.randf_range(-.13,.13),0,rnd.randf_range(-.13,.13))
		var tall:=high*rnd.randf_range(.72,1.05)
		var top:=root+Vector3(rnd.randf_range(-.10,.10),tall,rnd.randf_range(-.10,.10))
		k.tri(root-Vector3(.007,0,0),root+Vector3(.007,0,0),top,green.darkened(.15),Vector3.UP)
		for j in pairs:
			var t:=(j+.7)/pairs
			var at:=root.lerp(top,t*.97)
			var turn:=j*PI*.5+i*1.1+rnd.randf_range(-.2,.2)
			var size:=leaf*(1.25-.75*t)*rnd.randf_range(.85,1.15)
			for side in 2:
				var ray:=Vector3(cos(turn+PI*side),0,sin(turn+PI*side))
				var wing:=Vector3(-ray.z,0,ray.x)*size*.36
				var mid:=at+ray*size*.5+Vector3.UP*size*.16
				var tip:=at+ray*size*1.15+Vector3.DOWN*size*.22
				var tone:=green.lightened(rnd.randf_range(0.,.16))
				k.tri(at,mid+wing,tip,tone,(Vector3.UP+ray*.4).normalized())
				k.tri(at,tip,mid-wing,tone.darkened(.07),(Vector3.UP+ray*.4).normalized())
			if blossom!=Color.BLACK and t>.42:
				var out:=Vector3(cos(turn+.8),.25,sin(turn+.8)).normalized()
				var c:=at+out*.035;var wide:=.050*(1.4-t*.7)
				var x:=out.cross(Vector3.UP).normalized()*wide;var y:=x.normalized().cross(out)*wide
				for p in 5:
					var a:=TAU*p/5.;var b:=TAU*(p+1)/5.
					k.tri(c,c+x*cos(a)+y*sin(a)+out*.018,c+x*cos(b)+y*sin(b)+out*.018,blossom.darkened(.12*(p%2)),out)
	return k.done()

static func fern()->ArrayMesh:
	var k:=Leafage.new()
	var rnd:=RandomNumberGenerator.new();rnd.seed=77
	for i in 9:
		var a:=TAU*i*.382+rnd.randf()*.4
		var ray:=Vector3(cos(a),0,sin(a));var side:=Vector3(-ray.z,0,ray.x)
		var long:=rnd.randf_range(.34,.52);var rise:=rnd.randf_range(.26,.44)
		var last:=Vector3.ZERO
		for j in range(1,7):
			var t:=j/6.
			var p:=ray*long*t+Vector3.UP*rise*sin(t*2.1)
			var w:=side*.085*sin(PI*minf(1.,t*.86+.12))
			var tone:=Color("4f7430").lerp(Color("7f9a45"),t*.7+rnd.randf()*.2)
			var up:=(Vector3.UP-ray*(t-.4)*.7).normalized()
			k.tri(last,p,p+w-ray*.03,tone,up)
			k.tri(last,p-w-ray*.03,p,tone.darkened(.08),up)
			last=p
	return k.done()
