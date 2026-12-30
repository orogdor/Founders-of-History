extends RefCounted
## Resolve rendered bodies back to their campaign owners. Preview tiles and
## village scenery can be temporary copies, so only write to the real herd.
const Districts=preload("res://scripts/district_context.gd")
const Population=preload("res://scripts/game_population.gd")
const Wildlife=preload("res://scripts/wildlife_motion.gd")
const Rules=preload("res://scripts/mythic_rules.gd")
const Vanguard=preload("res://scripts/player_vanguard.gd")
const Sight=preload("res://scripts/player_sight.gd")

const REACH:=70.
const WOUND:=50.
const SCATTER:=47.
# Full health, centre height, width radius and defensive bite/tusk strength.
const BODY:={
	"hare":[10,.24,.31,0],"deer":[22,.93,.58,0],"reindeer":[23,.96,.59,0],
	"wolf":[35,.61,.41,14],"tiger":[62,.72,.56,22],"fox":[16,.36,.33,0],
	"bear":[92,.94,.67,25],"polar bear":[106,1.05,.82,27],"boar":[39,.63,.49,15],
	"moose":[55,1.42,.8,17],"bison":[76,1.2,.86,23],"elephant":[175,1.88,1.45,35],
	"horse":[43,1.14,.72,0],"antelope":[21,.8,.44,0],"camel":[48,1.43,.75,0],
	"monkey":[14,.38,.32,0],"lizard":[9,.11,.21,0],"snake":[12,.13,.28,9],
	"seal":[23,.32,.49,0],"walrus":[59,.58,.82,20]}
const PREDATORS:=["wolf","tiger","bear","polar bear","snake"]
var van:=Vanguard.new()
var hidden:Dictionary={}
var scan_at:=0.
var close:Array=[]

func reset()->void:
	van.clear()
	restore_hidden(INF)
	scan_at=0.
	close.clear()

static func tr_name(s:String)->String:
	return TranslationServer.translate(s,"player_hero")

static func alive_model(node:Node3D)->bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and node.is_inside_tree() and node.is_visible_in_tree()

static func species(r:Dictionary)->String:
	return str(r.get("species","hare" if posmod(int(r.id),4)==1 else "deer"))

static func resource_for(world:Dictionary,id:int)->Dictionary:
	var list:Array=world.get("resources",[])
	if id>=0 and id<list.size() and int(list[id].get("id",-1))==id:return list[id]
	for r:Dictionary in list:
		if int(r.get("id",-1))==id:return r
	return {}

## A culled body represents the rest of the scattered herd for a short time.
## The saved encounter record, not node visibility, enforces that interval.
func hide_herd(model:Node3D,view:Node,world:Dictionary,resource:Dictionary,until:float,now:float)->void:
	var key:=model.get_instance_id()
	var fall_until:=until-SCATTER+Wildlife.HERO_FALL_SECONDS
	var move:Dictionary=view.wildlife_motion.animals.get(int(resource.id),{}) if "wildlife_motion" in view else {}
	if not move.is_empty():
		move.fallUntil=fall_until
		move.pursueUntil=0.
	else:fall_until=0.
	hidden[key]={"model":weakref(model),"view":weakref(view),"world":world,"resource":resource,"until":until,"fall":fall_until}
	if now>=fall_until:model.hide()

static func hunting(worker:Dictionary)->bool:
	if worker.get("offDuty",false) or not worker.get("visible",true):return false
	return worker.get("kind")=="hunter" and worker.get("resourceId")!=null and worker.get("phase") in ["work","return"]

func restore_hidden(now:float)->void:
	for key in hidden.keys():
		var seen:Dictionary=hidden[key]
		var model:Node3D=seen.model.get_ref()
		var view:Node=seen.view.get_ref()
		if not is_instance_valid(model) or not is_instance_valid(view):hidden.erase(key);continue
		var r:Dictionary=seen.resource
		if now<float(seen.until):
			# A town hunter may have started work on another animal in
			# the shared herd. Yield control of its visible body immediately.
			var working:=false
			for worker:Dictionary in seen.world.get("workers",{}).values():
				if hunting(worker) and int(worker.resourceId)==int(r.id):
					working=true
					break
			if not working:
				if now>=float(seen.fall):model.hide()
				continue
		if not r.get("removed",false) and float(r.get("amount",0))>0. and (not view.has_method("nature_hidden") or not view.nature_hidden(r)):model.show()
		hidden.erase(key)

func game_animals(walker,view,tile:Vector2i,out:Array,radius:float)->void:
	if not is_instance_valid(view) or not "visible_animals" in view or view.visible_animals.is_empty():return
	var state:Dictionary=walker.host.game
	var city:Variant=Districts.at_city(state.get("cities",[]),tile)
	if Sight.hidden_town(state,city,tile==walker.current_tile()):return
	var key:=Districts.key(tile)
	var world:Dictionary=city.world if city!=null else state.get("tileWorlds",{}).get(key,view.world_data)
	var now:=float(state.time)
	var busy:={}
	for worker:Dictionary in world.get("workers",{}).values():
		if hunting(worker):
			busy[int(worker.resourceId)]=true
	for raw_id in view.visible_animals:
		var id:=int(raw_id)
		var model:Node3D=view.visible_animals[raw_id]
		if busy.has(id) or not alive_model(model) or model.global_position.distance_squared_to(walker.pos)>radius*radius:continue
		var r:=resource_for(world,id)
		if r.get("kind")!="game" or r.get("cleared",false) or r.get("removed",false) or float(r.get("amount",0))<=0.:continue
		if not is_same(world,view.world_data):
			var copy:=resource_for(view.world_data,id)
			if copy.get("kind")!="game" or species(copy)!=species(r):continue
		var tag:=species(r)
		var body:Array=BODY.get(tag,BODY.deer)
		var wound:Dictionary=r.get("heroHunt",{})
		if float(wound.get("until",0.))<=now:wound={}
		var hp:=float(wound.get("hp",body[0]))
		if hp<=0.:
			if not hidden.has(model.get_instance_id()):hide_herd(model,view,world,r,float(wound.until),now)
			continue
		var power:=int(body[3])
		if wound.is_empty() and tag not in PREDATORS:power=0
		var at:=model.global_position+Vector3.UP*float(body[1])
		out.append({"kind":"hunt","id":"herd:%s:%d"%[key,id],"name":tr_name(tag.capitalize()),
			"species":tag,"hp":hp,"max":body[0],"position":at,"radius":body[2],"span":float(body[1])*.27,
			"power":power,"reach":1.22+float(body[2]),"model":model,"world":world,"record":r,
			"view":view,"key":key,"tile":tile,"clock":city.economy.get("time",now) if city!=null else now})

static func hostile(site:Dictionary,raid:Dictionary,now:float)->bool:
	if site.is_empty() or site.get("cleared",false) or site.kind=="unicorn":return false
	if float(site.get("pacifiedUntil",0.))>now or Rules.Frontier.standing(site,0,now)>0 or Rules.Frontier.truce(site,0,now):return false
	if not raid.is_empty():
		if raid.has("tribeTarget") or int(raid.get("team",-1))!=0:return false
		return raid.get("phase") in ["outbound","strike"] or not raid.get("cargo",{}).is_empty()
	# Human-friendly tribes and their families have no target. Only existing
	# hostilities against this player can expose a camp's fighting members.
	if int(site.get("angerTeam",-1))==0:return true
	if site.get("phase")!="attack":return false
	var warned:=str(site.get("warnedArmy",""))
	return warned.begins_with("0:") or warned.begins_with("settlers:0:") or warned.begins_with("shipments:0:")

# Neutral guards can be deliberately targeted, never auto-acquired as
# threats or bounty objectives. Honour truces and safe passage.
static func challenge(site:Dictionary,now:float,structure:=false)->bool:
	return site.get("kind") in ["orc","goblin"] and (structure or not site.get("cleared",false)) and float(site.get("pacifiedUntil",0.))<=now and Rules.Frontier.standing(site,0,now)==0 and not Rules.Frontier.truce(site,0,now)

static func mythical(walker,out:Array,radius:float,allow_challenge:=false)->void:
	var host=walker.host
	if not "mythic_world" in host or not is_instance_valid(host.mythic_world):return
	var state:Dictionary=host.game
	var now:=float(state.time)
	var data:Dictionary=state.get("mythicWorld",{})
	for ref:WeakRef in host.mythic_world.models:
		var model:Node3D=ref.get_ref()
		if not alive_model(model) or not model.has_meta("actor") or model.has_meta("death_until"):continue
		if model.global_position.distance_squared_to(walker.pos)>radius*radius:continue
		var actor:Dictionary=model.get_meta("actor")
		var tile:Vector2i=actor.get("record",{}).get("tile",walker.current_tile())
		if tile!=walker.current_tile():
			if not known(host,tile) or Sight.hidden_town(state,Districts.at_city(state.get("cities",[]),tile),false):continue
		var raid:Dictionary=actor.get("data",{}) if actor.get("raid",false) else {}
		var site:Dictionary=actor.get("site",{})
		if not raid.is_empty():
			if not data.get("raids",[]).any(func(part):return is_same(part,raid)):continue
			site=Rules.site_by_id(state,int(raid.site))
		elif site.is_empty() or not is_same(Rules.site_by_id(state,int(site.id)),site):continue
		if model.has_meta("tent_sleepers"):continue
		var neutral:=not hostile(site,raid,now)
		if neutral and not (allow_challenge and raid.is_empty() and challenge(site,now)):continue
		var i:=int(raid.get("member",actor.get("member",0)))
		if i<0 or i>=site.members.size():continue
		if raid.is_empty() and data.get("raids",[]).any(func(r):return int(r.site)==int(site.id) and int(r.get("member",0))==i):continue
		var m:Dictionary=site.members[i]
		if float(m.hp)<=0.:continue
		var spec:=Rules.Catalog.entry(site.kind)
		var h:=float(spec.height)
		var power:=maxi(8,roundi(float(m.damage)*Rules.strength_scale(site.kind,now)))
		var reach:=maxf(2.1,h*.85) if m.get("role")!="stone_thrower" else 10.
		if Rules.Catalog.flying(site.kind):reach=maxf(reach,5.5)
		out.append({"kind":"monster","id":"camp:%s:%d"%[site.id,i],"name":tr_name(str(spec.name)),
			"neutral":neutral,"species":site.kind,"record":m,"site":site,"raid":raid,"model":model,
			"hp":float(m.hp),"max":float(m.maxHp),"power":power,"reach":reach,
			"position":model.global_position+Vector3.UP*h*.58,"radius":maxf(.42,h*.27),"span":h*.24})

static func known(host,tile:Vector2i)->bool:
	if "reveal_all" in host and host.reveal_all:return true
	var seen:Array=host.game.get("explored",[])
	return seen.is_empty() or seen[0].has(Districts.key(tile))

func scan(walker,p:Dictionary,kind:="any",radius:=REACH)->Array:
	var out:=[]
	var root=walker.host.detail_root
	if not is_instance_valid(root):return out
	var tile:Vector2i=walker.current_tile()
	if kind in ["any","practice"] and "training_dummy" in walker and alive_model(walker.training_dummy):
		var dummy:Node3D=walker.training_dummy
		var practice:Dictionary=p.get("combat",{})
		var hp:=float(practice.get("straw",40.))
		if hp>0. or float(practice.get("stoodUp",0.))<=float(walker.host.game.time):
			out.append({"kind":"practice","id":"yard","name":tr_name("Straw guard"),"hp":hp if hp>0. else 40.,
				"max":40.,"radius":.75,"span":.38,"power":0,"position":dummy.global_position+Vector3.UP*1.8})
	if kind in ["any","hunt","hostile"]:
		game_animals(walker,root,tile,out,radius)
		var around:Node=root.get_node_or_null("NeighborTiles")
		if around!=null:
			for adjacent:Node in around.get_children():
				var other:Vector2i=adjacent.get_meta("coords",Vector2i(-1,-1))
				if other.x<0 or not known(walker.host,other):continue
				var offset:=Vector2(other-tile)*Sight.TILE
				if absf(offset.x-walker.pos.x)>Sight.TILE.x*.5+radius or absf(offset.y-walker.pos.z)>Sight.TILE.y*.5+radius:continue
				game_animals(walker,adjacent.get_node_or_null("Nature"),other,out,radius)
	if kind in ["any","hostile","monster","watch"]:mythical(walker,out,radius,kind=="any")
	if kind in ["any","hostile","raider","watch"]:
		var scout:=van.candidate(walker.host.game,tile)
		if not scout.is_empty():out.append(scout)
	return out

static func alarm_camp(camp:Dictionary,now:float)->void:
	camp.heroAlarmUntil=now+18.
	if not Rules.alive(camp):return
	camp.angerTeam=0
	camp.erase("parleyUntil")
	camp.get("repulses",{}).erase("0")
	camp.discovered=true

func wound(walker,entry:Dictionary,hp:float,now:float)->void:
	var state:Dictionary=walker.host.game
	match str(entry.kind):
		"hunt":
			var r:Dictionary=entry.record
			if not state.has("tileWorlds"):state.tileWorlds={}
			if not state.tileWorlds.has(entry.key) and Districts.at_city(state.get("cities",[]),entry.tile)==null:
				# This neighbour was only a landscape preview. Keep its actual
				# animals if the player hunts across the edge of a map tile.
				state.tileWorlds[entry.key]=entry.world
			r.heroHunt={"hp":hp,"until":now+(WOUND if hp>0. else SCATTER)}
			if hp>0.:
				if int(BODY.get(entry.species,BODY.deer)[3])==0:flee(walker,entry,now)
				return
			var cap:=Population.room(r)
			r.amount=maxf(0.,float(r.amount)-maxf(4.,cap*.25))
			if float(r.amount)<.5:
				r.removed=true
				r.amount=0.
				r.respawnAt=float(entry.clock)+Population.RETURN_DELAY
				entry.world.revision=int(entry.world.get("revision",0))+1
			hide_herd(entry.model,entry.view,entry.world,r,float(r.heroHunt.until),now)
		"raider":Vanguard.strike(entry,hp,now)
		"monster":
			entry.record.hp=hp
			if entry.raid.is_empty() and entry.species in ["orc","goblin"]:
				alarm_camp(entry.site,now)
			if hp>0.:return
			var raid:Dictionary=entry.raid
			if not raid.is_empty():
				if entry.species=="goblin" and raid.phase in ["outbound","strike"] and not raid.has("cartTarget"):
					repel(state,entry.site,raid,now)
				Rules.return_cargo(state,raid)
				state.mythicWorld.raids.erase(raid)
				entry.site.phase="idle"
			if not Rules.alive(entry.site):
				entry.site.phase="defeated"
				entry.site.cleared=true

## Match an intercepted raid to the same truce opportunity and chronicle
## entry as a defence by the watch. Loot recovery alone is not a repulse.
static func repel(state:Dictionary,site:Dictionary,raid:Dictionary,now:float)->void:
	if raid.has("frontierRecorded"):return
	var town:=Rules.CartThefts.town(state,int(raid.get("target",-1)))
	if town.is_empty() or int(town.team)!=0:return
	var area:=Rules.raid_area(town,raid)
	if int(area.c)!=int(raid.get("targetC",area.c)) or int(area.r)!=int(raid.get("targetR",area.r)):return
	var who:=str(state.get("playerHero",{}).get("name",tr_name("The hero")))
	Rules.Frontier.repelled(site,town,raid,now,who)
	Rules.event(state,{"kind":site.kind,"c":area.c,"r":area.r},raid.frontierOutcome)

static func flee(walker,entry:Dictionary,now:float)->void:
	var view=entry.view
	if not "wildlife_motion" in view:return
	var motion:Dictionary=view.wildlife_motion.animals.get(int(entry.record.id),{})
	if motion.is_empty():return
	var local:Vector3=view.to_local(walker.pos)
	motion.mode="flee"
	motion.from=Vector2(local.x,local.z)
	motion.until=now+3.

## Pull only a threatened predator, not its entire herd. Use the existing
## motion record so normal rendering, worker paths and seasonal routes resume.
static func pursue(walker,entry:Dictionary,now:float)->void:
	var view=entry.view
	if not "wildlife_motion" in view:return
	var motion:Dictionary=view.wildlife_motion.animals.get(int(entry.record.id),{})
	if motion.is_empty() or float(motion.get("shot",-1.))>=0.:return
	var tile_pos:Vector3=view.to_local(walker.pos)
	var aim:=Vector2(tile_pos.x,tile_pos.z)
	var at:=Vector2(motion.x,motion.z)
	var distance:=aim.distance_to(at)
	if distance>10. or Vector2(entry.record.x,entry.record.z).distance_to(aim)>17.:return
	var step:=at.move_toward(aim,.44)
	var pos:Vector3=view.to_global(Vector3(step.x,0.,step.y))
	if walker.blocked(pos.x,pos.z):return
	motion.heroGoal=aim
	motion.pursueUntil=now+.25
	motion.stopAt=maxf(.95,float(entry.reach)-.42)

## Refresh the threat list at 10 Hz. A blocked foe must not recast against
## every house at render frequency while the player stands behind cover.
func tick(walker,p:Dictionary,dt:float)->bool:
	var now:=float(walker.host.game.time)
	van.sync(walker,now,dt)
	if now<scan_at:return false
	scan_at=now+.10
	if not hidden.is_empty():restore_hidden(now)
	close.clear()
	for entry:Dictionary in scan(walker,p,"hostile"):
		if int(entry.power)<=0:continue
		var distance:=Vector3(entry.position).distance_to(walker.pos+Vector3.UP)
		var alarm:bool=entry.kind=="monster" and float(entry.site.get("heroAlarmUntil",0.))>now
		if distance>maxf(28. if alarm else 10.,float(entry.reach)+2.):continue
		if entry.kind=="hunt":pursue(walker,entry,now)
		if entry.kind=="monster" and entry.raid.is_empty() and entry.species in ["orc","goblin"]:
			var model:Node3D=entry.model
			if float(entry.site.get("heroAlarmUntil",0.))>now or distance<5.:
				var at:Vector3=model.get_parent().to_local(walker.pos)
				model.set_meta("hero_guard",{"until":now+.32,"at":Vector2(at.x,at.z),"reach":float(entry.reach)})
		if distance<=float(entry.reach)+.32:close.append(entry)
	return true
