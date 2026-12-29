extends RefCounted
## One outrider scouts the last approach of an actual human raid. Breaking
## that screen disrupts a single point of raid strength, but never cancels
## the raid, returns cargo or substitutes for the capital's defenders.
const Humans=preload("res://scripts/human_factory.gd")
const Arms=preload("res://scripts/hero_arms.gd")
const Figures=preload("res://scripts/world_marker_models.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Raids=preload("res://scripts/world_raids.gd")
const APPROACH:=65.
const NOTICE:=14.
const LEASH:=24.
const BANDIT_TEAM:=90

var model:Node3D
var motion
var active:Dictionary={}
var review:=0.
var moved:=0.
var strike_until:=0.

func clear()->void:
	if is_instance_valid(model):
		model.visible=false
		model.queue_free()
	model=null
	motion=null
	active={}
	review=0.
	moved=0.
	strike_until=0.

static func mission(state:Dictionary,at:Vector2i)->Dictionary:
	var now:=float(state.time)
	if float(state.get("peaceUntilV276",0.))>now:return {}
	for raid:Dictionary in state.get("raidsV276",[]):
		var left:=float(raid.start)+float(raid.eta)-now
		if left<=0. or left>APPROACH or now<float(raid.start):continue
		if float(raid.get("outrider",{}).get("hp",1.))<=0.:continue
		for town:Dictionary in state.get("cities",[]):
			if int(town.team)!=0 or town.id!=raid.to:continue
			var site:=Raids.raid_site(town,raid)
			if Vector2i(int(site.c),int(site.r))==at:return {"raid":raid,"site":site}
	return {}

static func idle_point(walker,raid:Dictionary,site:Dictionary)->Variant:
	var direction:=Vector2(float(raid.fc)-float(site.c),float(raid.fr)-float(site.r)).normalized()
	if direction==Vector2.ZERO:direction=Vector2.RIGHT
	# Face the gate nearest the road the raiders are using.
	var origin:=Vector2.ZERO
	var best:=-INF
	for b:Dictionary in site.economy.buildings:
		if b.type not in ["woodgate","gatehouse"] or float(b.get("hp",0))<=0. or not b.get("ready",false):continue
		var point:=Vector2(b.x,b.z)
		var fit:=point.normalized().dot(direction)
		if fit>best:best=fit;origin=point
	for layer in [0.,6.,12.]:
		for angle in [0.,.33,-.33,.68,-.68,1.3,-1.3]:
			var point:=origin+direction.rotated(angle)*((7. if origin!=Vector2.ZERO else 29.)+float(layer))
			if absf(point.x)>108. or absf(point.y)>94.:continue
			if not walker.blocked(point.x,point.y):return point
	return null

func sync(walker,now:float,dt:float)->void:
	var state:Dictionary=walker.host.game
	var root=walker.host.detail_root
	if not active.is_empty() and (not is_instance_valid(model) or model.get_parent()!=root):clear()
	if not active.is_empty() and float(active.outrider.hp)<=0.:
		var age:=now-float(active.outrider.down)
		if age>1.3:clear()
		else:model.rotation.x=1.48*smoothstep(0.,.46,age)
		return
	if now>=review or not active.is_empty():
		var pair:=mission(state,walker.current_tile())
		if not active.is_empty() and not is_same(pair.get("raid"),active):clear()
		if pair.is_empty():review=now+.45;return
		if active.is_empty():
			var raid:Dictionary=pair.raid
			if not raid.has("outrider"):
				var spot:Variant=idle_point(walker,raid,pair.site)
				if spot==null:review=now+3.;return
				var health:=44+clampi(int(raid.get("age",0)),0,6)*6
				raid.outrider={"x":spot.x,"z":spot.y,"homeX":spot.x,"homeZ":spot.y,"hp":health,"max":health}
			active=raid
			var era:=clampi(int(raid.get("age",0)),0,6)
			var mark:=int(str(raid.id).hash())
			model=Humans.create("man",era,"",mark,BANDIT_TEAM,Arms.kind_for("axe",era))
			model.name="BanditOutrider"
			model.scale=Vector3.ONE*1.66*Humans.size_factor(model)
			root.add_child(model)
			Humans.own_clips(model)
			Figures.hold_weapon(model,Arms.weapon_id("axe",era,1),1,{})
			motion=Motion.new()
	if active.is_empty():return
	var scout:Dictionary=active.outrider
	var here:=Vector2(scout.x,scout.z)
	var origin:=Vector2(scout.homeX,scout.homeZ)
	var hero:=Vector2(walker.pos.x,walker.pos.z)
	var gap:=hero.distance_to(here)
	var contact:=gap<NOTICE or now<float(scout.get("pursue",0.))
	var pursue:=contact and origin.distance_to(hero)<LEASH
	var goal:=hero if pursue else origin
	var next:=here
	if here.distance_to(goal)>(1.65 if pursue else .2) and now>strike_until:
		for side in [0.,.76,-.76]:
			var step:=here.move_toward(goal,minf(.42,dt*(3.45 if pursue else 2.2)))
			step=here+(step-here).rotated(side)
			if not walker.blocked(step.x,step.y):next=step;break
		scout.x=next.x;scout.z=next.y
	moved=next.distance_to(here)
	var face:=hero if pursue else goal if moved>0. else Vector2.ZERO
	# Use the scout's deck, independent of the player's current floor on a rampart.
	var y:=float(walker.host.detail_rendered_height(next.x,next.y))
	var bridge:Variant=walker.bridge_height(next.x,next.y)
	var pier:Variant=walker.pier_height(next.x,next.y)
	if bridge!=null:y=maxf(y,float(bridge))
	if pier!=null:y=maxf(y,float(pier))
	model.position=Vector3(next.x,y,next.y)
	model.rotation.y=atan2(face.x-next.x,face.y-next.y)
	motion.apply(model,now,moved>.001,"attack" if strike_until>now else "",1.,moved)

func candidate(state:Dictionary,at:Vector2i)->Dictionary:
	if active.is_empty() or not is_instance_valid(model) or not model.is_visible_in_tree():return {}
	if not is_same(mission(state,at).get("raid"),active):return {}
	var scout:Dictionary=active.outrider
	return {"id":"band:"+str(active.id),"name":TranslationServer.translate("Bandit outrider","player_hero"),
		"kind":"raider","hp":scout.hp,"max":scout.max,"radius":.44,"span":.44,
		"position":model.global_position+Vector3.UP*1.04,"power":17+int(active.get("age",0))*2,
		"record":scout,"raid":active,"reach":2.2}

static func strike(entry:Dictionary,hp:float,now:float)->void:
	var scout:Dictionary=entry.record
	if float(scout.hp)<=0.:return
	scout.hp=hp
	scout.pursue=now+7.
	if hp>0.:return
	scout.down=now
	var raid:Dictionary=entry.raid
	var before:=int(raid.get("pressure",raid.get("men",1)))
	raid.pressure=maxi(1,before-1)
	entry.weakened=raid.pressure<before
	raid.men=raid.pressure
