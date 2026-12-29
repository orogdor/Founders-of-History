extends Node
## Tells the gates of the viewed town when to shut: at night, and while a raiding band or
## an enemy army is close. Anybody of the town who walks up to a leaf is let through.
const Diplomacy=preload("res://scripts/diplomacy_rules.gd")
const DUSK:=21.0
const DAWN:=5.5
## Seconds before a band arrives at which the bar goes down.
const ALARM:=45
const NEAR:=6.5
var host:Node
var view:Node3D
var city:Dictionary={}
var gates:Array=[]
var wait:=0.

func setup(view_:Node3D,city_:Dictionary,found:Array)->void:
	name="GateWatch"
	view=view_;city=city_;gates=found
	var node:Node=view.get_parent()
	while node!=null and not node.has_method("fortification_neighbors"):node=node.get_parent()
	host=node

static func hour(elapsed:float)->float:
	return fposmod(8.+elapsed/60.,24.)

static func night(elapsed:float)->bool:
	var h:=hour(elapsed)
	return h>=DUSK or h<DAWN

## An enemy who could reach the gate: a band about to arrive, a hostile army beside the
## town, or a battle on this very tile.
static func danger(state:Dictionary,town:Dictionary)->bool:
	# A village of the land has no enemies; it only shuts its gate for the night.
	if not town.has("c"):return false
	var battle:Variant=state.get("battle")
	if battle is Dictionary and battle.get("result")==null:
		var cell:Dictionary=battle.get("cell",{})
		if int(cell.get("c",-1))==int(town.c) and int(cell.get("r",-1))==int(town.r):return true
	var parent:=int(town.get("districtOf",town.get("id",-1)))
	for raid:Dictionary in state.get("raidsV276",[]):
		if int(raid.to)==parent and float(raid.start)+float(raid.eta)-float(state.get("time",0.))<=ALARM:return true
	for army:Dictionary in state.get("armies",[]):
		if army.get("embarked")!=null or absi(int(army.c)-int(town.c))+absi(int(army.r)-int(town.r))>1:continue
		if Diplomacy.at_war(state,int(army.team),int(town.get("team",0))):return true
	return false

func people()->PackedVector2Array:
	var found:=PackedVector2Array()
	var life:Variant=view.get("village_life")
	if life is Node and is_instance_valid(life):
		for actor:Dictionary in life.actors:
			if is_instance_valid(actor.root) and actor.root.visible:found.append(Vector2(actor.root.position.x,actor.root.position.z))
	for list:Variant in [view.builder_people,view.worker_models.values()]:
		for model:Variant in list:
			if is_instance_valid(model) and model.visible:found.append(Vector2(model.position.x,model.position.z))
	if view.get("person") is Node3D and view.person.visible:found.append(Vector2(view.person.position.x,view.person.position.z))
	if is_instance_valid(view.trainer_person) and view.trainer_person.visible:
		found.append(Vector2(view.trainer_person.position.x,view.trainer_person.position.z))
	if host.get("fpv_walker")!=null and host.fpv_walker.active and is_instance_valid(host.detail_root) and not Diplomacy.at_war(host.game,0,int(city.get("team",0))):
		# Each streamed town has its own origin. Do not open the gates at
		# the same local coordinates in every neighbouring town.
		var local:=view.to_local(host.detail_root.to_global(host.fpv_walker.pos))
		found.append(Vector2(local.x,local.z))
	return found

func _process(delta:float)->void:
	wait-=delta
	if wait>0. or gates.is_empty() or host==null or not view.is_visible_in_tree():return
	wait=.3
	tend()

func tend(at_once:=false)->void:
	var shut:=night(float(host.elapsed)) or danger(host.game,city)
	var folk:=people() if shut else PackedVector2Array()
	for gate:Dictionary in gates:
		if not is_instance_valid(gate.leaves):continue
		var open:=not shut
		if shut:
			for p in folk:
				if p.distance_to(gate.at)<NEAR:open=true;break
		if at_once:gate.leaves.pose(1. if open else 0.);gate.leaves.goal=gate.leaves.share
		else:gate.leaves.want(open)
