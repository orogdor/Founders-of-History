extends RefCounted

const C=preload("res://scripts/civic_catalog.gd")
const Fort=preload("res://scripts/fortress_frontage.gd")
const Profile=Fort.Profile
const Humans=preload("res://scripts/human_factory.gd")

var gates:Array[Dictionary]=[]
var decks:Array[Dictionary]=[]
var stops:Array[Vector2]=[]
var centre:=Vector2.ZERO
var has_hall:=false

func plan(site:Dictionary,spans:Array)->void:
	gates.clear()
	decks.clear()
	stops.clear()
	centre=Vector2.ZERO
	has_hall=false
	for b:Dictionary in site.economy.buildings:
		if not Fort.standing(b):continue
		if b.type=="hall":centre=Vector2(b.x,b.z);has_hall=true
		if b.type in Profile.GATES:gates.append(b)
		if b.type in ["market","civic_watch_house","warehouse","inn","dock","well"]:
			var d:=LocalNavigation.door(b)
			stops.append(Vector2(d.x,d.z)+Vector2(1.7,.84))
	for p:Dictionary in C.entries(site):
		if p.kind=="square":stops.push_front(C.at(p,Vector2(0,5.63)))
		if p.kind=="road":stops.append(C.center(p))
	# Use the actual walkable portions of the rendered wall. The layout has
	# already clipped towers, missing spans and ground-only log fences.
	for s:Dictionary in spans:
		if s.wall.type in Profile.GATES:continue
		var length:float=s.a.distance_to(s.b)
		if length<2.1:continue
		var tangent:Vector2=s.a.direction_to(s.b)
		var a:Vector2=s.a+tangent*.67
		var b:Vector2=s.b-tangent*.67
		var outward:=tangent.orthogonal()
		if outward.dot((a+b)*.5-centre)<0.:outward=-outward
		var levels:=Vector2(s.height,s.height)
		if s.has("run"):
			var edges:=Vector2(s.run.start.z,s.run.end.z)
			levels=edges.lerp(Vector2(edges.y,edges.x),.67/length)
		decks.append({"a":a,"b":b,"levels":levels,"height":s.height,"length":a.distance_to(b),"out":outward})
	decks.sort_custom(func(a,b):return a.length>b.length)
	if stops.size()<2:
		stops.append(centre+Vector2(11.,8.))
		stops.append(centre+Vector2(-12.,9.))
		stops.append(centre+Vector2(-9.,-10.))

func gate_stop(gate:Dictionary,side:int)->Dictionary:
	var face:=Vector2.DOWN.rotated(-Profile.angle(gate))
	if face.dot(Vector2(gate.x,gate.z)-centre)<0.:face=-face
	# Stand by the jamb instead of blocking the centre of the passage.
	var inside:=Vector2(gate.x,gate.z)-face*3.48+face.orthogonal()*side*(3.25 if gate.get("extendedPalisadeV166",false) else 1.87)
	return {"at":inside,"out":face}

func duty(post:Dictionary,i:int,home:bool)->Dictionary:
	if not home:return {"role":"street","index":i}
	var fixed:bool=post.kind=="hall" or (not has_hall and post.kind=="post")
	if fixed and i==1 and not decks.is_empty():return {"role":"wall","span":decks[0]}
	if fixed and i==0 and not gates.is_empty():return {"role":"gate","station":gate_stop(gates[0],1)}
	if not fixed and gates.size()>1 and i==0:return {"role":"gate","station":gate_stop(gates[1],-1)}
	return {"role":"street","index":i}

static func wall_step(d:Dictionary,now:float)->Dictionary:
	var duration:=float(d.length)/1.44
	var hold:=5.6
	var t:=fposmod(now,2.*(duration+hold))
	var returning:=t>=duration+hold
	var step:=fposmod(t,duration+hold)
	var ratio:=clampf(step/duration,0.,1.)
	var p:Vector2=d.a.lerp(d.b,1.-ratio if returning else ratio)
	var facing:Vector2=d.out if step>=duration else d.b.direction_to(d.a) if returning else d.a.direction_to(d.b)
	var levels:Vector2=d.get("levels",Vector2(d.height,d.height))
	var elevation:=lerpf(levels.x,levels.y,1.-ratio if returning else ratio)
	return {"position":Vector3(p.x,elevation,p.y),"heading":atan2(facing.x,facing.y),"walking":step<duration}

func street_step(agent:Dictionary,nav:LocalNavigation,assignment:Dictionary,now:float,dt:float)->void:
	var gate:bool=assignment.role=="gate"
	var index:=int(assignment.get("index",0))
	if not agent.has("target") or now>=float(agent.get("leave",INF)):
		var target:Vector2
		if gate:target=assignment.station.at
		else:
			var step:=int(agent.get("nextStop",index))%stops.size()
			target=stops[step]
			agent.nextStop=step+1
		var goal:Variant=nav.nearest({"x":target.x,"z":target.y},6)
		agent.target=goal if goal!=null else {}
		agent.leave=now+maxf(15.,Vector2(agent.x,agent.z).distance_to(target)*1.6)
	var reached:=nav.move(agent,agent.target,clampf(dt,0.,1.),1.81,true)
	if reached:
		if gate:
			var face:Vector2=assignment.station.out
			agent.heading=atan2(face.x,face.y)
			agent.leave=INF
		elif not agent.get("resting",false):
			agent.leave=now+3.75
			agent.resting=true
	else:agent.resting=false

static func model(age:int,team:int,key:String)->Node3D:
	var uniform:String=["stone_guard","bronze_spearman","infantry","man_at_arms","halberdier","line_infantry","modern_infantry"][age]
	var figure:=Humans.create("man",age,"",Humans.stable_hash(key),team,uniform)
	figure.scale=Vector3.ONE*1.66
	# Military clothing normally gets its poses from a battlefield soldier.
	# Here the watch needs its own walking and scanning clips.
	if Humans.is_real(figure) and not figure.has_meta("human_player"):
		var player:=Humans.Clips.attach(figure.get_node("Body"),"man")
		if player!=null:figure.set_meta("human_player",player)
	if age<5:figure.set_meta("held_style","spear")   # the duty staff is carried upright, like a spear
	return figure
