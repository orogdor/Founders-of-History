extends RefCounted
## Each entrance faces the common fire. Orcs leave the southern woodland side
## open; goblins share a tight service yard under a patchwork of low roofs.
const PLAZA:=Vector2(0,1.4)
const KINDS:=["orc","goblin"]
const ROLES:=["hall","food","materials","craft","home","home","home"]
const SCALES:=[1.0,.78,.84,.91,.83,.89,.76]
# Asymmetric horseshoe vs two staggered lanes; these are not one scaled grid.
const ORC:=[Vector2(0,-16.8),Vector2(-13.1,-7.2),Vector2(16.2,-4.8),Vector2(14.1,7.8),Vector2(-13.8,6.6),Vector2(-6.8,-7.6),Vector2(7.5,-8.2)]
const GOBLIN:=[Vector2(-1.3,-9.6),Vector2(-8.1,-3.3),Vector2(7.8,-4.1),Vector2(9.4,2.4),Vector2(-7.6,4.0),Vector2(-3.9,8.0),Vector2(3.2,8.6)]

static func layout(site: Dictionary) -> Dictionary:
	var orc:bool=site.kind=="orc"
	var scale_:=1.52 if orc else 1.0
	var fire:=PLAZA*scale_
	var slots:Array=[]
	var positions:=ORC if orc else GOBLIN
	for i in ROLES.size():
		var pos:Vector2=positions[i]
		var face:=(fire-pos).normalized()
		var reach:float=(3.7 if i==0 else 2.8)*scale_
		slots.append({"role":ROLES[i],"at":pos,"yaw":atan2(face.x,face.y),"entry":pos+face*reach,"scale":SCALES[i]})
	var beds:Array=[]
	for i in range(4,slots.size()):beds.append(slots[i].entry)
	# Unstreamed simulation only needs a symbolic destination. The actual
	# detail view computes a dry trail to a terrain-verified freshwater bank.
	var water_point:=Vector2(-2,10.8)*scale_
	var source: Dictionary=site.get("waterSource",{})
	if not source.is_empty():
		var d:=Vector2(float(source.get("stepC",site.c))-float(site.c),float(source.get("stepR",site.r))-float(site.r))
		if d==Vector2.ZERO:d=Vector2(float(source.c)-float(site.c),float(source.r)-float(site.r))
		if d!=Vector2.ZERO:water_point=d.normalized()*14.1*scale_
	return {"plots":slots,"fire":fire,"seat":2.55*scale_,"wood":slots[2].entry,"rack":slots[1].entry,
		"craft":slots[3].entry,"water":water_point,"hall":slots[0].entry,"beds":beds,
		"patrol":17.5*scale_,"lookout":Vector2(2.4,11.1)*scale_,
		"grove":Vector2(-6.2,9.6)*scale_,"dummy":Vector2(6.2,1.2)*scale_}
