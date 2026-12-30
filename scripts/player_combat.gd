extends RefCounted
## Player-only fighting on the live detail map. No private clock or enemy HP
## mirror. Deadline values are campaign seconds and persist across views.
const Drops=preload("res://scripts/player_drops.gd")
const Kit=preload("res://scripts/player_kit.gd")
const Sight=preload("res://scripts/player_sight.gd")
const Camp=preload("res://scripts/folk_camp.gd")
const STRUCTURE_NAMES:={"home":"Hut","hall":"Great hall","craft":"Workshop","food":"Larder","materials":"Storehouse","tower":"Watchtower"}
const Encounters=preload("res://scripts/player_encounters.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const DODGE_COST:=19.
const DODGE_TIME:=.32
const DODGE_REST:=1.
const PARRY_WINDOW:=.18
const RESPITE:=.66
const WINDUP:=.48
const PRACTICE_LIMIT:=3

var sight:=Sight.new()
var encounters:=Encounters.new()
var held:=false
var dodge_key:=false

func reset()->void:
	encounters.reset()
	sight.plans.clear()
	held=false
	dodge_key=false

static func t(value:String)->String:
	return TranslationServer.translate(value,"player_hero")

static func stopped(walker,p:Dictionary)->bool:
	var host=walker.host
	if ("active" in walker and not walker.active) or (walker.has_method("holds_clock") and walker.holds_clock()):return true
	if float(p.get("hp",0.))<=0. or not is_instance_valid(host.detail_root):return true
	if ("paused" in host and host.paused) or ("simulation_paused" in host and host.simulation_paused):return true
	return ("menu_open" in host and host.menu_open) or host.game.get("winner")!=null or ("battle_view" in host and is_instance_valid(host.battle_view))

static func record(p:Dictionary)->Dictionary:
	if not p.get("combat") is Dictionary:p.combat={}
	return p.combat

## Movement code can multiply the actual dodge displacement. No combat
## action moves the hero through a wall or consumes supplies while paused.
func update(walker,p:Dictionary,stats:Dictionary,dt:float,guard:bool,dodge:bool,sprint:bool)->Dictionary:
	if dt<=0. or stopped(walker,p):return {}
	var s:=record(p)
	var now:=float(walker.host.game.time)
	var answer:={}
	var press:=dodge and not dodge_key
	dodge_key=dodge
	if press and float(s.get("rollReady",0.))<=now:
		if p.stamina>=DODGE_COST:
			p.stamina-=DODGE_COST
			answer.rolled=true
			s.rollEnd=now+DODGE_TIME
			s.rollReady=now+DODGE_REST
			s.rest=now+RESPITE
			s.steps=int(s.get("steps",0))+1
			if int(s.steps)%10==0:Kit.wear(p,"feet")
		else:answer.message=t("Catch your breath before dodging.")
	answer.dodging=now<float(s.get("rollEnd",0.))
	answer.guarding=guard and not answer.dodging and float(p.stamina)>=5. and now>=float(s.get("guardReady",0.))
	if float(p.stamina)<=2.:s.winded=true
	elif float(p.stamina)>=float(stats.stamina)*.18:s.winded=false
	answer.sprinting=sprint and not answer.dodging and not answer.guarding and not s.get("winded",false)
	if answer.guarding and not held:s.guardStart=now
	held=answer.guarding
	if answer.sprinting:
		p.stamina=maxf(0.,float(p.stamina)-dt*9.)
		s.rest=now+RESPITE
	elif not held and now>=float(s.get("rest",0.)):
		p.stamina=minf(float(stats.stamina),float(p.stamina)+dt*16.)
	answer.cooldown=maxf(0.,float(s.get("ready",0.))-now)
	var refreshed:=encounters.tick(walker,p,dt)
	# Resolve ongoing attacks at frame time, including the final reach and
	# cover check. Acquire new threats only when bodies have been resampled.
	if refreshed or s.has("winding") or now<float(s.get("safeUntil",0.)):
		threat(walker,p,stats,s,now,answer)
	return answer

func threat(walker,p:Dictionary,stats:Dictionary,s:Dictionary,now:float,answer:Dictionary)->void:
	if now<float(s.get("safeUntil",0.)):
		s.erase("winding")
		answer.recovering=float(s.safeUntil)-now
		return
	if now<float(s.get("foeReady",0.)):return
	# Attacks can reach the hero's torso even if the animal is low to the ground.
	var chest:Vector3=walker.pos+Vector3.UP
	var id:=str(s.get("winding",""))
	if id.is_empty():
		var nearest:=INF
		var subject:Dictionary={}
		for enemy:Dictionary in encounters.close:
			var gap:=chest.distance_to(enemy.position)
			if gap>nearest or gap>float(enemy.reach)+.12:continue
			if not sight.reaches(chest,enemy.position,walker):continue
			nearest=gap
			subject=enemy
		if subject.is_empty():return
		id=subject.id
		s.winding=id
		s.incoming=now+WINDUP
		s.threat=subject.name
		if subject.kind=="monster" and subject.raid.is_empty():
			subject.model.set_meta("hero_swing",now+WINDUP+.16)
		if subject.kind=="raider":encounters.van.strike_until=now+WINDUP+.24
	if now<float(s.incoming):
		answer.threat=s.threat
		answer.incoming=float(s.incoming)-now
		return
	s.erase("winding")
	# Resolve against a fresh lookup. Stepping behind a wall, killing the
	# creature, or a raid ending during the wind-up must cancel this hit.
	if now>float(s.incoming)+.7:return
	for enemy:Dictionary in encounters.scan(walker,p,"hostile"):
		if enemy.id!=id or int(enemy.power)<=0:continue
		s.foeReady=now+1.12
		answer.origin=enemy.position
		var incoming:Vector3=enemy.position-chest
		if answer.dodging or incoming.length()>float(enemy.reach)+.32 or not sight.reaches(chest,enemy.position,walker):
			answer.evaded=true
			return
		var power:=float(enemy.power)
		var heading:=Sight.direction(walker)
		var angle:=Vector2(heading.x,heading.z).normalized().dot(Vector2(incoming.x,incoming.z).normalized())
		var block:=bool(answer.guarding) and angle>.36
		answer.blocked=block
		if block:
			var needed:=maxf(5.,power*.55)
			var safety:=minf(1.,float(p.stamina)/needed)
			p.stamina=maxf(0.,float(p.stamina)-needed)
			if stats.shield:Kit.wear(p,"shield")
			if now-float(s.guardStart)<=PARRY_WINDOW and safety>=1.:
				s.foeReady=now+1.92
				answer.parried=true
				answer.message=t("Parried. Strike now!")
				return
			power*=1.-clampf(float(stats.block),0.,.9)*safety
		s.rest=now+RESPITE
		var hurt:=maxi(1,roundi(power*100./(100.+float(stats.armor)*4.)))
		p.hp=maxf(0.,float(p.hp)-hurt)
		s.hits=int(s.get("hits",0))+1
		Kit.wear(p,"head" if int(s.hits)%4==0 else "body")
		answer.hurt=hurt
		answer.message=t("Blocked %s · −%d health")%[enemy.name,hurt] if block else t("%s · −%d health")%[enemy.name,hurt]
		return

## Return only HUD values. Never let a model or live record enter the save.
func target(walker,p:Dictionary,stats:Dictionary)->Dictionary:
	var aimed:=pick(walker,p,stats)
	return aimed.get("shown",{})

func track(walker,p:Dictionary,kind:String)->Variant:
	# Follow the watch contract to a real raider or hostile creature as
	# far away as the outer gate. Nearby wildlife cannot fulfil this job.
	var radius:=Sight.TILE.length()*.5 if kind=="watch" else Encounters.REACH
	var best:=radius*radius
	var point:Variant=null
	for entry:Dictionary in encounters.scan(walker,p,kind,radius):
		if kind=="hostile" and int(entry.power)<=0:continue
		var distance:=Vector3(entry.position).distance_squared_to(walker.pos)
		if distance>=best:continue
		point=entry.position
		best=distance
	return point

func pick(walker,p:Dictionary,stats:Dictionary)->Dictionary:
	var from:=Sight.eye(walker)
	var ray:=Sight.direction(walker)
	var best:=INF
	var choice:Dictionary={}
	# An empowered rifle reaches farther than the compass. Include a small
	# margin for the near face of large bodies and the out-of-range hint.
	var radius:=maxf(Encounters.REACH,float(stats.range)+6.)
	for entry:Dictionary in encounters.scan(walker,p,"any",radius):
		var spot:=Sight.aim(from,ray,entry,bool(stats.ranged))
		if spot.is_empty() or float(spot.rank)>=best:continue
		best=spot.rank
		choice={"entry":entry,"shown":{"neutral":entry.get("neutral",false),"id":entry.id,"name":entry.name,"kind":entry.kind,
			"hp":entry.hp,"max":entry.max,"position":entry.position,"distance":spot.distance,
			"reach":float(spot.distance)<=float(stats.range)},"impact":spot.position}
	if choice.is_empty() or not sight.reaches(from,choice.impact,walker):
		return camp_target(walker,from,ray,float(stats.range))
	return choice

func camp_target(walker,from:Vector3,ray:Vector3,reach:float)->Dictionary:
	var host=walker.host
	if not "mythic_world" in host:return {}
	var contact:=Sight.camp_contact(host.mythic_world,from,from+ray*(reach+5.))
	if contact.is_empty():return {}
	var site:=Encounters.Rules.site_by_id(host.game,contact.site)
	if not Encounters.challenge(site,host.game.time,true):return {}
	if Camp.ruined(site,contact.plot):return {}
	var tile:=Encounters.Rules.tile(site)
	if tile!=walker.current_tile() and not Encounters.known(host,tile):return {}
	var impact:Vector3=contact.position
	if contact.distance>.05 and not sight.reaches(from,impact-ray*.04,walker):return {}
	var maximum:=Camp.durability(site.kind,contact.role)
	var label:=t("Orc camp") if site.kind=="orc" else t("Goblin camp")
	label+=" · "+t(STRUCTURE_NAMES[contact.role])
	return {"entry":{"kind":"camp","site":site,"plot":contact.plot,"house":contact.house},"impact":impact,
		"shown":{"kind":"camp","id":"lair:%s:%s"%[site.id,contact.plot],"name":label,"position":impact,
		"hp":float(site.get("buildingHp",{}).get(contact.plot,maximum)),"max":maximum,"reach":contact.distance<=reach,
		"neutral":Encounters.Rules.alive(site) and not Encounters.hostile(site,{},host.game.time),"distance":contact.distance}}

# The ring shares the actual deadline. A different weapon selected before
# the first strike recovers must not shorten the ring or extend it.
static func recovery(p:Dictionary,now:float)->float:
	var state:Dictionary=p.get("combat",{})
	var left:=float(state.get("ready",0.))-now
	return clampf(left/maxf(.05,float(state.get("duration",1.))),0.,1.)

func attack(walker,p:Dictionary,stats:Dictionary)->Dictionary:
	if stopped(walker,p):return {}
	var s:=record(p)
	var now:=float(walker.host.game.time)
	if held or now<float(s.get("rollEnd",0.)) or now<float(s.get("ready",0.)):return {}
	if p.stamina<float(stats.cost):return {"message":t("Not enough stamina.")}
	if stats.ranged and not Kit.fire(p):return {"message":t("Out of ammunition.")}
	# The hall protects a recovering hero only until they start fighting.
	s.erase("safeUntil")
	var aimed:=pick(walker,p,stats)
	var answer:Dictionary=aimed.get("shown",{})
	p.stamina=maxf(0.,float(p.stamina)-float(stats.cost))
	s.rest=now+RESPITE
	s.duration=float(stats.delay)
	s.ready=now+s.duration
	s.guardReady=now+minf(.30,float(stats.delay)*.40)
	answer.performed=true
	answer.ranged=stats.ranged
	answer.hit=answer.get("reach",false)
	answer.cooldown=stats.delay
	if answer.hit or answer.ranged:Kit.wear(p,"weapon")
	if not answer.hit:
		if answer.has("name"):answer.message=t("Out of reach.")
		answer.position=Sight.eye(walker)+Sight.direction(walker)*float(stats.range)
		return answer
	var entry:Dictionary=aimed.entry
	answer.position=aimed.impact
	if entry.kind=="camp":
		var site:Dictionary=entry.site
		Encounters.alarm_camp(site,now)
		encounters.scan_at=0.
		# The wall has its own health. It awards no kill, loot or combat XP.
		if not site.has("buildingHp"):site.buildingHp={}
		answer.damage=mini(ceili(answer.hp),maxi(1,roundi(stats.damage)))
		answer.hp=maxf(0.,answer.hp-answer.damage)
		site.buildingHp[entry.plot]=answer.hp
		if answer.hp<=0.:
			Camp.collapse(entry.house)
			site.ruinsRevision=int(site.get("ruinsRevision",0))+1
			answer.message=t("Destroyed %s.")%answer.name
		else:
			answer.message=t("%s · %d / %d HP")%[answer.name,ceili(answer.hp),int(answer.max)]
		return answer
	var high:=float(aimed.impact.y)-float(entry.position.y)
	answer.critical=bool(stats.ranged) and high>maxf(.14,float(entry.span)*.62)
	var damage:=maxi(1,roundi(float(stats.damage)*(1.36 if answer.critical else 1.)))
	answer.damage=mini(damage,ceili(float(answer.hp)))
	answer.hp=maxf(0.,float(answer.hp)-damage)
	if entry.kind=="practice":
		s.straw=answer.hp
		if answer.hp<=0.:s.stoodUp=now+1.8
	else:encounters.wound(walker,entry,answer.hp,now)
	encounters.scan_at=0.
	if answer.hp<=0.:
		answer.kill=entry.kind
		answer.message=finish(p,entry,now)
		if str(s.get("winding",""))==entry.id:s.erase("winding")
	elif answer.critical:answer.message=t("Precise shot · %d damage")%int(answer.damage)
	return answer

static func finish(p:Dictionary,entry:Dictionary,now:float)->String:
	var xp:int
	var gold:=0
	var loot:=str(entry.kind)
	match str(entry.kind):
		"practice":
			# Outside p.combat so revival cannot refresh the yard allowance.
			var day:=floori(now/Shifts.DAY)
			if int(p.get("practiceDay",-1))!=day:
				p.practiceDay=day
				p.practiceWins=0
			p.practiceWins=int(p.get("practiceWins",0))+1
			if int(p.practiceWins)>PRACTICE_LIMIT:return t("Practice complete. More experience tomorrow.")
			return t("Practice complete.")+" "+Kit.reward(p,8,0)
		"hunt":
			xp=clampi(roundi(float(entry.max)*.48)+5,9,38)
			if int(Encounters.BODY.get(entry.species,Encounters.BODY.deer)[3])>0:loot="beast"
		"raider":
			xp=28
			gold=4
		"monster":
			xp=clampi(roundi(float(entry.max)*.20)+10,24,120)
			gold=3
	var mark:=hash([str(entry.id),floori(now),int(p.xp)])
	var title:=t("Defeated %s.")%entry.name
	if entry.get("weakened",false):title=t("Outrider down. The raid is weaker.")
	return title+" "+Kit.reward(p,xp,gold)+" "+Kit.loot(p,loot,int(p.get("age",0)),mark,Drops.overflow.bind(p,now))
