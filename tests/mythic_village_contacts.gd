extends SceneTree
## godot --headless -s res://tests/mythic_village_contacts.gd
## Interruptions, hand contact and actual duty rotations at the default
## population. Exercise the same update_models path as the detail view.
const World=preload("res://scripts/mythic_world.gd")
const Rules=preload("res://scripts/mythic_rules.gd")
const Jobs=preload("res://scripts/mythic_village_jobs.gd")
const Life=preload("res://scripts/mythic_village_life.gd")
const Poses=preload("res://scripts/mythic_work_pose.gd")
const Clips={
	"orc":["sharpen","hone","scrape","chop","hammer","drum","signal","pick","harvest","scoop","pour","water_walk","lift","haul","eat_bowl"],
	"goblin":["show_find","hone","wind","saw","inspect","tinker","hammer","scoop","pour","water_walk","lift","haul","eat_bowl"],
	"troll":["shoulder","lift","push","smash","feast","eat_bowl"]
}
class Host extends Node:
	var game:={"time":0.}

var failures:=0
var world:=World.new()
var host:=Host.new()
var samples:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	if not ok:
		failures+=1
		if failures<=15:push_error(what)

func calendar(site:Dictionary)->void:
	var seen:Dictionary={}
	var layout:=Life.layout(site)
	for now in range(0,2880,4):
		Life.update_duties(site,now,[])
		var guards:=0
		for i in site.members.size():
			var duty:String=site.members[i].duty
			seen[duty]=true
			if duty=="guard":guards+=1
			check(Life.plan(site,i,now,layout).act==duty,"Visual schedule differs from rules")
		check(guards==(0 if site.kind=="troll" else 1),"Watch coverage")
	var tasks:Array={"orc":Life.ORC_DAY,"goblin":Life.GOBLIN_NIGHT,"troll":Life.TROLL_NIGHT}[site.kind]
	for job:String in tasks:check(seen.has(job),"%s never gets to %s"%[site.kind,job])
	print("ROTATION ",site.kind," population=",site.members.size()," ",seen.keys())
	if site.kind=="troll":
		site.pacifiedUntil=300.;site.giftCooldown=180.
		Life.update_duties(site,10.,[])
		check(Life.plan(site,0,10.).clip=="feast","Gift did not reach troll")
		Life.update_duties(site,55.,[])
		check(Life.plan(site,0,55.).clip=="slumber","Gift loop did not finish")
		site.pacifiedUntil=0.;site.giftCooldown=0.
		return
	var before:=120. if site.kind=="orc" else 904.
	var guard:=Life.watch(site,before)
	Life.update_duties(site,before,[{"site":site.id,"member":guard}])
	check(site.members[guard].duty=="raid","Absent sentry still at home")
	check(site.members.filter(func(m):return m.duty=="guard").size()==1,"No relief guard")
	check(site.members.any(func(m):return m.duty in ["craft","fetch"]),"No relief worker")
	if site.kind=="orc":
		site.members[0].duty="hides"
		var work:=Life.plan(site,0,0.)
		check(is_equal_approx(work.goal.distance_to(work.face),.82),"Scraper cannot reach hide")
		site.members[0].duty="craft"
		check(Life.plan(site,0,96.).clip=="hone","Seated at a standing workbench")
		site.members[0].duty="guard"
		site.naturePressure={"0":1000.}
		check(Life.plan(site,0,0.).clip=="signal","No alarm under pressure")
		site.naturePressure={}
		check(Life.plan(site,0,0.).clip!="signal","False alarm")
	else:
		site.members[0].duty="sit"
		site.loot={}
		check(Life.plan(site,0,96.).clip=="sit_rest","Showing nonexistent loot")
		site.loot={"wood":1.}
		check(Life.plan(site,0,96.).clip=="show_find","Not showing a find by the fire")
		site.members[0].duty="craft"
		site.crafts=[]
		check(Life.plan(site,0,8.).clip=="tinker","Unknown skill used")
		site.crafts=["metalwork"]
		check(Life.plan(site,0,8.).clip=="hammer","Returned skill ignored")
		site.crafts=["carpentry"]
		check(Life.plan(site,0,8.).clip=="saw","Carpentry ignored")

func contacts(kind:String,variant:int)->void:
	var model:=world.instantiate_creature(kind,variant)
	root.add_child(model)
	var player:AnimationPlayer=model.get_meta("player")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
	for clip:String in Clips[kind]:
		world.set_clip(model,clip,false)
		player.stop()
		player.play(clip,0.)
		var miss:=0.
		for i in 25:
			var t:=i/25.
			player.seek(player.current_animation_length*t,true)
			player.advance(0.)
			Poses.animate(model,kind,clip,clip in ["pour","water_walk"],player)
			var rig:Poses=model.get_meta("work_pose")
			check(rig.kit.visible and rig.frame.visible,"Hidden prop "+clip)
			for arm in [rig.right,rig.left]:
				check(skeleton.get_bone_global_pose(arm.hand).is_finite(),"Invalid hand transform")
				# Before the pickup the hands have not reached the ground yet.
				if clip!="lift" or t>=.46:miss=maxf(miss,arm.miss/rig.unit)
			if clip=="shoulder":check(not model.get_node("Tool_boulder").visible,"Duplicate boulder")
			samples+=1
		check(miss<.15,"%s%d %s grip missed %.2f body units"%[kind,variant,clip,miss])
		check(model.get_node("VillageWork").get_child_count()<=Poses.KIT_LIMIT,"Unbounded prop cache")
	Poses.release(model)
	for kit in model.get_node("VillageWork").get_children():check(not kit.visible,"Prop left after job")
	model.free()

func trip(site:Dictionary)->void:
	var kind:String=site.kind
	var h:=[];h.resize(81);h.fill(2.)
	var survey:=World.VillageTrails.new()
	survey.add_tile(Vector2i.ZERO,h,PackedVector4Array(),[])
	survey.valid=true
	survey.layout=Life.layout(site)
	survey.layout.bank_valid=false
	var record:={"surveys":{site.id:survey},"tile":Vector2i(site.c,site.r),"heights":h,"visual":PackedVector4Array()}
	var model:=world.instantiate_creature(kind,0)
	if kind=="orc":World.Equipment.equip(model,1,false)
	root.add_child(model)
	model.set_meta("actor",{"raid":false,"site":site,"member":0,"record":record})
	world.models.append(weakref(model))
	site.members[0].duty="carry"
	var original:=site.duplicate(true)
	var seen:Array=[]
	var player:AnimationPlayer=model.get_meta("player")
	for i in 720:
		host.game.time=i/20.
		world.visual_time=host.game.time
		world.update_models(false,.05)
		var clip:String=model.get_meta("clip")
		if seen.is_empty() or seen[-1]!=clip:seen.append(clip)
		if i==20:
			var transform:=model.transform
			var position:=player.current_animation_position
			var kit_transform:Transform3D=model.get_meta("work_pose").kit.transform
			for tick in 5:world.update_models(true,.5)
			check(transform==model.transform and position==player.current_animation_position,"Pause changed actor")
			check(kit_transform==model.get_meta("work_pose").kit.transform,"Pause moved prop")
		if clip in ["haul","shoulder"]:check(model.get_meta("loaded"),"Loaded before pickup")
		if kind=="orc":check(not model.get_meta("orc_gear").visible,"Weapon while at work")
	for i in range(1,seen.size()-1):
		if seen[i]=="lift":check(seen[i-1]!=seen[i+1],"Repeated pickup on arrival")
	print("CARRY ",kind," ",seen)
	check(site==original,"Watching a villager changed simulation")
	check(seen.has("lift") and seen.has("shoulder" if kind=="troll" else "haul"),"No pickup")
	check(seen.has("walk" if kind!="goblin" else "prowl"),"No empty return")
	site.phase="alert"
	world.update_models(false,.1)
	check(model.has_meta("defending") and not model.has_meta("journey"),"Journey still controls combat")
	check(model.get_meta("work_pose").current=="","Tool left in combat")
	if kind=="orc":check(model.get_meta("orc_gear").visible,"Weapon not restored")
	if kind=="troll":check(model.get_meta("clip")=="rumble","Troll alert")
	site.phase="attack"
	site.combatUntil=host.game.time+5.
	world.update_models(false,.1)
	check(model.get_meta("clip")=={"orc":"cleave","troll":"stomp","goblin":"lunge"}[kind],"First strike "+kind)
	host.game.time+=3.
	world.update_models(false,.1)
	check(model.get_meta("clip") in ["brace","alert","feint"],"Recovery "+kind)
	site.phase="idle"
	site.members[0].duty="fetch" if kind!="troll" else "track"
	for i in 80:
		world.visual_time+=.1
		world.update_models(false,.1)
		check(model.get_meta("clip") not in ["scoop","water_walk","pour"],"Drew water without a bank")
	model.free()

func pause_zoom()->void:
	var site:=Rules.new_site("goblin",9,Vector2i(12,12),789,1)
	site.members[0].duty="craft"
	var model:=world.instantiate_creature("goblin",0)
	root.add_child(model)
	model.set_meta("actor",{"raid":false,"site":site,"member":0,"record":{"heights":[],"visual":PackedVector4Array()}})
	world.models.append(weakref(model))
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	camera.position=Vector3(0,0,120)
	world.update_models(false,.1)
	var player:AnimationPlayer=model.get_meta("player")
	var when:=player.current_animation_position
	var at:=model.position
	check(not model.has_meta("work_pose"),"Detailed props built while far away")
	camera.position=at+Vector3(1,1,1)
	world.update_models(true,.7)
	check(model.has_meta("work_pose") and model.get_meta("work_pose").current=="gear","Close inspection during pause")
	check(not model.get_meta("tool_holder").visible,"Close and distant props both visible")
	camera.position=Vector3(0,0,120)
	world.update_models(true,.7)
	check(model.get_meta("tool_holder").visible,"Distant fallback not restored")
	check(at==model.position and when==player.current_animation_position,"Zoom advanced simulation")
	model.free()
	camera.free()

func run()->void:
	world.host=host
	for kind:String in Clips:
		var site:=Rules.new_site(kind,3,Vector2i(12,12),789,1)
		calendar(site)
		trip(site)
		for variant in 5:contacts(kind,variant)
	pause_zoom()
	var expected:=0
	for kind:String in Clips:expected+=Clips[kind].size()*5*25
	check(samples==expected,"Incomplete contact sweep %d/%d"%[samples,expected])
	var raid:={"phase":"outbound","path":[{}],"cargo":{}}
	check(Jobs.raid_clip(raid)=="skulk","Exposed thief")
	raid.phase="strike"
	check(Jobs.raid_clip(raid)=="pilfer","Missing theft")
	raid.phase="returning"
	check(Jobs.raid_clip(raid)=="skulk","Empty sack")
	raid.cargo.wood=1
	check(Jobs.raid_clip(raid)=="escape","Lost cargo")
	raid.struckAt=42.
	check(Jobs.raid_clip(raid,42.4)=="snatch","Skipped the instant of theft")
	check(Jobs.raid_clip(raid,44.)=="escape","No flight after theft")
	raid.cargo.clear()
	check(Jobs.raid_clip(raid,42.4)=="skulk","A recovered load reappeared")
	raid.theftFailed=true
	check(Jobs.raid_clip(raid,42.4)=="startled" and Jobs.raid_clip(raid,44.)=="run","Failed theft must flee empty")
	world.free()
	host.free()
	print("VILLAGE_CONTACTS samples=",samples," failures=",failures)
	quit(1 if failures>0 else 0)
