extends Node3D
## The two leaves of a town gate. They stand open by day, close for the night and when an
## enemy is on the way, and are opened for people of the town who come up to them.
## Appearance only: routes, sieges and raids keep their own rules for gates.
const Mesh_=preload("res://scripts/heritage_mesh.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const JAMB:=1.72
const HIGH:=2.46
const OPEN:=deg_to_rad(97.)
## Seconds a pair of heavy leaves needs from shut to open.
const SWING:=2.6
static var shapes:={}

# The cache owns off-tree templates. Only their duplicates enter the scene.
static func release_templates()->void:
	for holder:Node3D in shapes.values():
		if is_instance_valid(holder):holder.free()
	shapes.clear()

var share:=1.          # 1 open, 0 shut
var goal:=1.
var pair:Array[Node3D]=[]

static func hang(root:Node3D,building:Dictionary,era:int,finish:int)->Node3D:
	var node=new()
	node.name="GateLeaves"
	node.set_meta("wall_sculpt",0)   # swinging leaves do not widen the parcel
	var stretch:=Profile.span(building)/7. if building.get("extendedPalisadeV166",false) else 1.
	var wide:=JAMB*stretch
	for side:float in [-1.,1.]:
		var pivot:=Node3D.new()
		pivot.position=Vector3(side*wide,0,-.14)
		pivot.scale.x=-side
		pivot.add_child(leaf(wide-.03,era,finish,building.type=="gatehouse"))
		node.add_child(pivot)
		node.pair.append(pivot)
	node.pose(1.)
	node.set_process(false)
	root.add_child(node)
	return node

func pose(amount:float)->void:
	share=amount
	# Heavy timber starts and stops slowly.
	var turn:=smoothstep(0.,1.,amount)*OPEN
	for pivot in pair:pivot.rotation.y=turn*signf(pivot.position.x) if pivot.scale.x<0. else -turn
	# The mirrored right leaf turns the other way round.

func want(open:bool)->void:
	goal=1. if open else 0.
	set_process(not is_equal_approx(goal,share))

func _process(delta:float)->void:
	pose(move_toward(share,goal,delta/SWING))
	if is_equal_approx(goal,share):set_process(false)

## One leaf from the hinge at x=0 towards the middle of the gate, seen from both sides.
static func leaf(width:float,era:int,finish:int,strong:bool)->Node3D:
	var key:=[snappedf(width,.01),era,finish,strong]
	if not shapes.has(key):
		var m:=Mesh_.new()
		m.group="marks"
		var wood:Color=[Color("c9b08c"),Color("9b7f63"),Color("b9bbb2")][posmod(finish,3)]
		var iron:=Color("4a4644")
		var n:=maxi(4,roundi(width/.23))
		for i in n:
			var x:=(i+.5)*width/n
			var tone:=wood*(.90+.17*fposmod(sin(i*12.9898+era)*43758.5,1.))
			var top:=HIGH-.03*fposmod(sin(i*7.7)*913.,1.)
			if era==0:m.pole(Vector3(x,.05,0),Vector3(x,top,0),width/n*.52,width/n*.46,"timber",tone,8)
			else:m.box(Vector3(x,.05+top*.5-.025,0),Vector3(width/n-.012,top-.05,.075),"boards",tone)
		# Ledges and a brace on the town side.
		for y:float in [.42,HIGH*.5,HIGH-.34]:
			m.hewn(Vector3(.03,y,.04),Vector3(width-.03,y,.04),Vector3.BACK,.17,.075,wood.darkened(.12),.0,true,int(y*9.))
			if era<2:
				for i in n:m.place("lash" if era==0 else "peg",Mesh_.seat(Vector3((i+.5)*width/n,y,.115),Vector3.BACK,Vector3.UP,Vector3.ONE*(1.2 if era==0 else 1.6)),Color(1.05,.98,.84))
		m.hewn(Vector3(.10,.56,.045),Vector3(width-.14,HIGH-.50,.045),Vector3.BACK,.14,.055,wood.darkened(.18))
		m.pole(Vector3(.0,-.02,0),Vector3(.0,HIGH+.10,0),.075,.07,"timber",wood.darkened(.2),9)
		if era>=2:
			for y:float in [.42,HIGH-.34]:
				var at:=Mesh_.seat(Vector3(.02,y,-.045),Vector3.FORWARD)
				at.basis=Basis(Vector3.RIGHT*width*.86,Vector3.DOWN*1.5,Vector3.FORWARD*1.3)
				m.place("hinge",at,iron)
			for row in 5:
				for i in n:
					if row in [0,4] and not strong:continue
					m.place("stud",Mesh_.seat(Vector3((i+.5)*width/n,.42+row*(HIGH-.76)/4.,-.04),Vector3.FORWARD,Vector3.UP,Vector3.ONE*1.5),iron)
			m.place("ring",Mesh_.seat(Vector3(width-.2,1.12,-.045),Vector3.FORWARD,Vector3.UP,Vector3.ONE*1.5),iron)
			if strong:
				for y:float in [.10,HIGH-.06]:m.box(Vector3(width*.5,y,0),Vector3(width,.09,.10),"iron",iron)
		# The bar that holds the pair shut rests in its brackets.
		m.box(Vector3(width*.5,1.18,.135),Vector3(.16,.22,.10),"iron" if era>=2 else "timber",iron if era>=2 else wood.darkened(.3))
		var holder:=Node3D.new()
		m.grounded=true
		m.install(holder,1.)
		shapes[key]=holder
	return shapes[key].duplicate() as Node3D

## The authored early gates carry a fixed open pair; take those loose pieces out.
static func without_leaves(arrays:Array)->Array:
	var at:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var index:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	if index.is_empty():
		index.resize(at.size())
		for i in at.size():index[i]=i
	var known:={};var owner:=PackedInt32Array();owner.resize(at.size())
	for i in at.size():
		var key:=Vector3i((at[i]*2000.).round())
		if not known.has(key):known[key]=i
		owner[i]=known[key]
	var root:=owner.duplicate()
	var find:=func(i:int)->int:
		while root[i]!=i:
			root[i]=root[root[i]]
			i=root[i]
		return i
	for t in range(0,index.size(),3):
		var a:int=find.call(owner[index[t]])
		for k in [1,2]:root[find.call(owner[index[t+k]])]=a
	var boxes:={}
	for t in index.size():
		var r:int=find.call(owner[index[t]])
		boxes[r]=boxes[r].expand(at[index[t]]) if boxes.has(r) else AABB(at[index[t]],Vector3.ZERO)
	var kept:=PackedInt32Array()
	for t in range(0,index.size(),3):
		var box:AABB=boxes[find.call(owner[index[t]])]
		var inner:=minf(absf(box.position.x),absf(box.end.x));var outer:=maxf(absf(box.position.x),absf(box.end.x))
		if inner>1.45 and outer<1.90 and box.end.y<2.75 and box.position.z>-.35 and box.end.z<1.55 and box.end.z>.2 and box.size.x<.35:continue
		for k in 3:kept.append(index[t+k])
	# Corners that nothing uses any more go with the leaves.
	var place:=PackedInt32Array();place.resize(at.size());place.fill(-1)
	var used:=PackedInt32Array()
	for t in kept.size():
		var i:=kept[t]
		if place[i]<0:
			place[i]=used.size();used.append(i)
		kept[t]=place[i]
	var result:=arrays.duplicate()
	for slot in arrays.size():
		if slot==Mesh.ARRAY_INDEX or arrays[slot]==null or arrays[slot].is_empty():continue
		var old=arrays[slot];var each:int=old.size()/at.size()
		var fresh=old.duplicate();fresh.resize(used.size()*each)
		for i in used.size():
			for k in each:fresh[i*each+k]=old[used[i]*each+k]
		result[slot]=fresh
	result[Mesh.ARRAY_INDEX]=kept
	return result
