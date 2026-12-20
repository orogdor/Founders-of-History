extends RefCounted
## Purely visual hand and ball contacts. An unused court is always reset.
## No move, wager or imaginary resident is added to the save.
const Art=preload("res://scripts/civic_art.gd")
const C=Art.C
var alleys:Dictionary={}
var falling:Dictionary={}

func lane(parent:Node3D,p:Dictionary,y:float,age:int)->void:
	var rack:=MultiMeshInstance3D.new()
	rack.name="Skittles"
	var pins:=MultiMesh.new()
	pins.transform_format=MultiMesh.TRANSFORM_3D
	pins.mesh=Art.mesh("pin",age)
	pins.instance_count=6
	rack.multimesh=pins
	rack.material_override=Art.pigment()
	parent.add_child(rack)
	rack.position=Vector3(p.x,y,p.z)
	rack.rotation.y=C.angle(p)
	var key:=C.center(p).snapped(Vector2(.01,.01))
	alleys[key]=pins
	rack_pose(pins,0.)

static func rack_pose(pins:MultiMesh,t:float)->void:
	var i:=0
	for j in 3:
		for k in range(j+1):
			var x:=(k-j*.5)*.375
			var z:=-.766-.344*j
			var v:=clampf((t-j*.076-absf(x)*.19)/.254,0.,1.)
			var rise:=smoothstep(.76,1.05,t)
			var fall:=clampf(v*v*1.14,0.,1.)*(1.-rise)
			var spin:=Basis(Vector3(-1.,0.,-x*2.7).normalized(),fall*1.51)
			var slide:=Vector3(.34*x,.102,-.123)*fall
			pins.set_instance_transform(i,Transform3D(spin,Vector3(x,0.,z)+slide))
			i+=1

func strike(center:Vector2,now:float,phase:float)->void:
	var key:=center.snapped(Vector2(.01,.01))
	if not alleys.has(key) or falling.has(key):return
	if phase>=.641 and phase<.718:falling[key]=now

func tick(now:float)->void:
	if falling.is_empty():return
	for key in falling.keys():
		var t:=now-float(falling[key])
		rack_pose(alleys[key],t)
		if t>=1.05:falling.erase(key)

static func interact(actor:Dictionary,action:String,age:int,face:Variant,scene:Variant,now:float)->void:
	var counter:Node3D=actor.get("gameCounter")
	if action!="play_table" and counter!=null:
		counter.queue_free()
		actor.erase("gameCounter")
	if not action in ["play_table","skittles"] or face==null:return
	var figure:Node3D=actor.figure
	if not figure.has_meta("human_player"):return
	var player:AnimationPlayer=figure.get_meta("human_player")
	if player.current_animation!="activity_"+action:return
	var phase:=player.current_animation_position/maxf(.001,player.current_animation_length)
	if action=="skittles":
		if scene!=null:scene.games.strike(Vector2(actor.planCenter),now,phase)
		return
	var root:Node3D=actor.root
	if counter==null or int(actor.get("counterAge",-1))!=age:
		if counter!=null:counter.queue_free()
		counter=Art.instance(root,"counter",age)
		actor.gameCounter=counter
		actor.counterAge=age
	var toward:=Vector3(face.x-root.position.x,0.,face.y-root.position.z).normalized()
	var side:=toward.cross(Vector3.UP)
	# Opposite sides play on opposite halves. Keep the piece on the board
	# between reaches, then lift, slide, and release it under the fingers.
	var round_index:=int(actor.get("turns",0))
	if phase+.4<float(actor.get("lastMove",-1.)):
		round_index+=1
		actor.turns=round_index
	actor.lastMove=phase
	var move:=smoothstep(.35,.548,phase)
	var u:=move if round_index%2==0 else 1.-move
	var lift:=.076*Art.Gestures.pulse(phase,.321,.394,.52,.57)
	var pos:=Vector3(face.x-root.position.x,.831+lift,face.y-root.position.z)
	var col:=.155 if age>=4 else .18
	var reach:=.151 if age>=4 else .119
	counter.position=pos+side*lerpf(col+.1,col,u)-toward*lerpf(reach+.103,reach,u)
	var grasp:=Art.Gestures.pulse(phase,.23,.339,.553,.684)*Art.contact_weight(figure)
	if grasp>.01:Art.contact(actor,"hand_R",counter.position+Vector3.UP*(.116 if age>=4 else .074),grasp)
