extends RefCounted
## Only the field view moves wild animals. Leave campaign herds, hunting
## resources and cavalry mounts intact when the player leaves the battle.
const Fauna=preload("res://scripts/atlas_fauna.gd")
const ALARM:=17.
const RUN_TIME:=3.6
const SPEED:=6.4
var herd:Array[Dictionary]=[]
var clock:=0.
var scan:=0.

func watch(tile:Node3D)->void:
	for id in tile.visible_animals:
		var body:Node3D=tile.visible_animals[id]
		if not body.visible:continue
		herd.append({"body":body,"id":int(id),"until":0.,"dir":Vector2.ZERO,"moving":false})
	scan=0.

# Pick the route with the most clearance. Simply running away from the
# closest fighter would send an animal straight into the opposing line.
static func escape(at:Vector2,threats:Array,nav:Variant)->Vector2:
	var best:=-INF
	var direction:=Vector2.ZERO
	for i in 12:
		var ray:=Vector2.from_angle(i*TAU/12.)
		var dest:=at+ray*10.
		if nav!=null:
			var near:=at+ray*1.6
			if not nav.is_open(near.x,near.y) or not nav.is_open(dest.x,dest.y):continue
		var gap:=INF
		for point:Vector2 in threats:gap=minf(gap,dest.distance_squared_to(point))
		if gap>best:
			best=gap
			direction=ray
	return direction

func alarm(models:Dictionary,nav:Variant)->void:
	var cells:={}
	for body:Node3D in models.values():
		var p:=Vector2(body.position.x,body.position.z)
		var cell:=Vector2i((p/ALARM).floor())
		if not cells.has(cell):cells[cell]=[]
		cells[cell].append(p)
	for animal in herd:
		if animal.until>clock:continue
		var pos:Vector3=animal.body.global_position
		var at:=Vector2(pos.x,pos.z)
		var cell:=Vector2i((at/ALARM).floor())
		var threats:Array=[]
		for x in range(-1,2):
			for y in range(-1,2):
				for point:Vector2 in cells.get(cell+Vector2i(x,y),[]):
					if at.distance_squared_to(point)<ALARM*ALARM:threats.append(point)
		if threats.is_empty():continue
		animal.dir=escape(at,threats,nav)
		if animal.dir!=Vector2.ZERO:animal.until=clock+RUN_TIME

func update(view:Node3D,nav:Variant,dt:float)->void:
	if herd.is_empty() or dt<=0.:return
	clock+=dt
	scan-=dt
	var scanning:=scan<=0.
	if scanning:
		scan=.25
		alarm(view.models,nav)
	for animal in herd:
		var body:Node3D=animal.body
		if clock<animal.until:
			var at:=Vector2(body.global_position.x,body.global_position.z)
			var direction:Vector2=animal.dir
			var to:=at+direction*SPEED*minf(dt,.15)
			if nav!=null and not nav.is_open(to.x,to.y):
				animal.until=clock
			else:
				body.global_position=Vector3(to.x,view.ground(to.x,to.y),to.y)
				body.rotation.y=atan2(direction.x,direction.y)
				animal.moving=true
				Fauna.pose(body,"run",clock,animal.id)
				continue
		if animal.moving or scanning:
			animal.moving=false
			Fauna.pose(body,"alert" if clock-animal.until<3. else "graze",clock,animal.id)
