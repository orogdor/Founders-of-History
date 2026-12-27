extends RefCounted
## Detail-map moving parts only. A real production shift and a worker already
## at the building drive the clock. Cached models retain no city/job references.
const KINDS:=["windmill","watermill","dairy","printer","engineworks","electronics_factory"]
const RANGE_SQ:=104.*104.
var mechanisms:Array[Dictionary]=[]
var last_tick:=-1.

func clear()->void:
	mechanisms.clear()
	last_tick=-1.

func register(model:Node3D,kind:String,index:int)->void:
	var pattern:="IronMillWheel*" if kind=="watermill" else "MillSails*" if kind=="windmill" else "WorkDrive*"
	var parts:=model.find_children(pattern,"Node3D",true,false)
	if parts.is_empty():return
	mechanisms.append({"parts":parts,"job":"job:"+str(index),"index":index,"kind":kind})

static func producing(kind:String,b:Dictionary,worker:Dictionary)->bool:
	return b.get("type","")==kind and worker.get("kind","")==kind and b.get("ready",false) and not b.get("disabled",false) and not b.get("virtual",false) \
		and float(b.get("hp",0))>0. and float(b.get("assigned",0))>0. and float(b.get("efficiency",0))>0. and float(b.get("fixtureOutput",1.))>0. \
		and worker.get("working",false) and not worker.get("offDuty",false) and not worker.get("moving",false) and float(worker.get("carried",0))<=0.

func advance(workers:Dictionary,buildings:Array,time:float,camera:Camera3D)->void:
	# Integrate the on-duty interval. Clock jumps after pauses, LOD changes,
	# rebuilding a district or loading a save must not rewind the wheels.
	var dt:=clampf(time-last_tick,0.,.20) if last_tick>=0. else 0.
	last_tick=time
	if dt<=0.:return
	for job:Dictionary in mechanisms:
		if job.index>=buildings.size() or not producing(job.kind,buildings[job.index],workers.get(job.job,{})):continue
		for part:Node3D in job.parts:
			if not is_instance_valid(part):continue
			# Grain mills are visible across the tile. The tiny drives inside
			# workshops can stand still beyond the detail range.
			if camera!=null and part.has_meta("drive") and camera.global_position.distance_squared_to(part.global_position)>RANGE_SQ:continue
			move(part,dt)

static func move(part:Node3D,dt:float)->void:
	var phase:=fposmod(float(part.get_meta("shaft_phase",0.))+dt*float(part.get_meta("shaft_speed",.9)),TAU)
	part.set_meta("shaft_phase",phase)
	match str(part.get_meta("drive","mill")):
		"handle":part.rotation.y=phase
		"press":part.position.y=float(part.get_meta("centre"))-.117*(1.-cos(phase))
		"flywheel","mill":part.rotation.z=phase
		"crank","roller":part.rotation.x=phase
		"pick":
			part.position.x=float(part.get_meta("centre"))+.15*sin(phase)
			part.position.y=float(part.get_meta("height"))-.044*pow(sin(phase),6)
