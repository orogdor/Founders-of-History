extends RefCounted
## Model positions and actor destinations share this blueprint. The positive Z
## side of every building is its entrance, turned towards the common plaza.
const PLAZA:=Vector2(0,1.4)
const KINDS:=["orc","goblin"]

static func layout(site: Dictionary) -> Dictionary:
	var scale_:=1.52 if site.kind=="orc" else 1.0
	var fire:=PLAZA*scale_
	var slots: Array=[]
	for spec: Array in [
		["hall",Vector2(0,-11.3),1.0],
		["food",Vector2(-10.7,-5.0),.78],
		["materials",Vector2(10.7,-5.4),.84],
		["craft",Vector2(10.0,5.9),.91],
		["home",Vector2(-8.9,5.4),.83],
		["home",Vector2(-4.9,-4.8),.89],
		["home",Vector2(5.1,-4.7),.76],
	]:
		var pos: Vector2=spec[1]*scale_
		var face:=(fire-pos).normalized()
		var reach:=3.7*scale_ if spec[0]=="hall" else 2.8*scale_
		slots.append({"role":spec[0],"at":pos,"yaw":atan2(face.x,face.y),"entry":pos+face*reach,"scale":float(spec[2])})
	var beds:Array=[]
	for i in range(4,slots.size()):beds.append(slots[i].entry)
	var water_point:=Vector2(-2,10.8)*scale_
	var source: Dictionary=site.get("waterSource",{})
	if not source.is_empty():
		var d:=Vector2(float(source.get("stepC",site.c))-float(site.c),float(source.get("stepR",site.r))-float(site.r))
		if d==Vector2.ZERO:d=Vector2(float(source.c)-float(site.c),float(source.r)-float(site.r))
		if d!=Vector2.ZERO:
			# This is the bucket cache at the settlement boundary. The atlas
			# route measures the rest of the walk to the shore.
			water_point=d.normalized()*14.1*scale_
	return {"plots":slots,"fire":fire,"seat":2.55*scale_,"wood":slots[2].entry,"rack":slots[1].entry,
		"craft":slots[3].entry,"water":water_point,"hall":slots[0].entry,"beds":beds,
		"patrol":17.5*scale_,"lookout":Vector2(2.4,11.1)*scale_,
		# orkide püha salu (noored puud) ja harjutusnukk; vabad kohad hoonete vahel
		"grove":Vector2(-6.2,9.6)*scale_,"dummy":Vector2(6.2,1.2)*scale_}
