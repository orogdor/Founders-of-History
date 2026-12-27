extends SceneTree
## godot --headless -s tests/late_mythic.gd
## Actual clothes, gear, alarm response, late daily work and raids. No simulation tick.
const World=preload("res://scripts/mythic_world.gd")
const Folk=World.Folk
const Gear=World.Equipment
const Bearing=World.Manners
const Life=World.Village
const QuestView=preload("res://scripts/hero_quest_view.gd")
class Host extends Node:
	var game:={"time":0.,"ages":[0],"mythicWorld":{"sites":[],"raids":[]}}
var bad:=0
var world:=World.new()
var host:=Host.new()
var outfits:=0
var encounters:=0

func _initialize()->void:run.call_deferred()

func check(ok:bool,message:String)->void:
	if ok:return
	if bad<25:push_error(message)
	bad+=1

func wardrobe(kind:String)->void:
	var used:={}
	for rank:String in Folk.DRESS[kind]:
		var cuts:={}
		for era in 7:
			for sample in 12:
				for metal in [true,false]:
					var names:=Folk.clothes(kind,era,rank,sample,metal)
					check(names==Folk.clothes(kind,era,rank,sample,metal),"Unstable "+kind+" "+rank)
					if era>=3 and metal and sample==0:cuts[str(names)]=true
					if era>=3 and kind=="goblin" and not metal:
						check(not ("mailshirt" in names or "hat_kettle" in names or "pothelm" in names),"Unearned metal")
					for part:String in names:
						check(names.count(part)==1,"Duplicate "+part)
						used[Folk.figure(kind,rank)+"_"+part]=true
					outfits+=1
		check(cuts.size()==4,"No late cut change "+kind+" "+rank)
	for name:String in used:
		for tail:String in [".glb","_lite.glb"]:
			check(ResourceLoader.exists(Folk.DIR+name+tail),"Missing "+name+tail)

func armed(kind:String,age:int)->void:
	for rank:String in Gear.RANKS:
		var seed_:=age*7
		var m:=Folk.make(kind,rank,age,seed_,-1,true)
		root.add_child(m)
		var player: AnimationPlayer=m.get_meta("player")
		Gear.equip(m,age,false,rank,seed_)
		Gear.equip(m,age,false,rank,seed_)
		var spec: Dictionary=m.get_meta("loadout")
		var blocked:bool=spec.weapon in Gear.TWO_HANDED or spec.shield!=""
		check(m.find_children("CreatureWeapon","BoneAttachment3D",true,false).size()==1,"Repeated weapon")
		check(m.get_meta("orc_gear").get_child_count()==1,"No weapon "+spec.weapon)
		check(not (spec.weapon in Gear.TWO_HANDED and spec.shield!=""),"Impossible shield")
		Bearing.hands(m,true,true)
		check(m.has_meta("torch")!=blocked,"Left hand conflict "+spec.weapon)
		for clip:String in ["brace","attack","cleave","walk"]:
			var shown:=Bearing.shown(m,clip,player)
			check(shown.begins_with("w_") or shown=="staff","Missing weapon animation %s %s"%[spec.weapon,clip])
		Bearing.hands(m,false)
		for gear:Node3D in m.get_meta("gear"):check(not gear.visible,"Gear at work")
		if m.has_meta("torch"):check(not m.get_meta("torch").visible,"Lit torch at work")
		Bearing.hands(m,true)
		for gear:Node3D in m.get_meta("gear"):check(gear.visible,"Gear still hidden")
		m.free()
		encounters+=1
	if kind=="orc":check(Gear.loadout(kind,age,"hunter",3,true).weapon=="orc_throw_stone","Ranged role lost")

func timetable(site:Dictionary,model:Node3D)->void:
	var kind:String=site.kind
	var member:=0
	var place:=Life.layout(site)
	var player:AnimationPlayer=model.get_meta("player")
	var clips:={}
	var duties: Array={"orc":["craft","tend","oversee"],"goblin":["craft","salvage","sit"],"troll":["smash","track","boulder"]}[kind]
	for job:String in duties:
		site.members[member].duty=job
		for tick in 60:
			var life:=Life.plan(site,member,float(tick),place)
			Bearing.refine(model,site,member,life,place,float(tick))
			clips[life.clip]=true
			check(player.has_animation(life.clip),"No clip %s %s"%[kind,life.clip])
			check(site.members[member].duty==job and life.act==job,"Visual changed duty "+job)
	match kind:
		"orc":check(clips.has("hammer") and clips.has("hone") and clips.has("dig"),"No orc work cycle")
		"goblin":
			check(clips.has("saw") and clips.has("hone") and clips.has("hammer") and clips.has("show_find"),"Missing learned crafts")
			site.crafts=[];site.loot={}
			for tick in 60:
				var life:={"act":"craft","clip":"tinker"}
				Bearing.refine(model,site,member,life,place,float(tick))
				check(life.clip in ["tinker","rummage"],"Craft before a successful raid")
		"troll":check(clips.has("stretch") and clips.has("smash") and clips.has("listen"),"No troll work cycle")

func theft(record:Dictionary,site:Dictionary)->void:
	var raid:={"c":4,"r":4,"site":site.id,"kind":"goblin","id":13,"variant":0,"member":0,"path":[],"cargo":{"wood":2.},"phase":"returning","struckAt":1.}
	host.game.mythicWorld.raids=[raid]
	host.game.time=1.5
	world.refresh_detail(record)
	var m: Node3D=record.items["traveller:13"]
	check(m.get_meta("period")==6 and m.get_meta("metalwork"),"Lost kit away from village")
	var saved:=host.game.duplicate(true)
	world.update_models(false,.1)
	check(m.get_meta("clip")=="snatch" and not m.get_meta("armed"),"Weapon in stealing hand")
	check(host.game==saved,"Watching raid changed game")
	host.game.time=5.
	world.update_models(false,.1)
	var sack: Node3D=m.get_meta("tool_holder").get_node("Tool_sack")
	check(m.get_meta("clip")=="escape" and sack.visible and not m.get_meta("orc_gear").visible,"Bag or blade")
	raid.cargo={};raid.theftFailed=true
	world.update_models(false,.1)
	check(not sack.visible and m.get_meta("orc_gear").visible and m.get_meta("clip")=="run","Phantom stolen goods")
	host.game.mythicWorld.raids=[]

func streaming(kind:String)->void:
	var site:=World.Rules.new_site(kind,6,Vector2i(4,4),817,0)
	host.game.mythicWorld.sites=[site]
	var parent:=Node3D.new();root.add_child(parent)
	var h:=[];h.resize(81);h.fill(2.)
	var survey:=World.VillageTrails.new()
	survey.add_tile(Vector2i.ZERO,h,PackedVector4Array(),[])
	survey.valid=true;survey.layout=Life.layout(site);survey.layout.bank_valid=false
	var lair:=Node3D.new();parent.add_child(lair)
	var record:={"surveys":{site.id:survey},"tile":Vector2i(4,4),"heights":h,"visual":PackedVector4Array(),"node":weakref(parent),"items":{"lair:6":lair}}
	for era in 7:
		host.game.ages=[era]
		if kind=="orc":site.age=maxi(0,era-1);site.settled=era>0
		lair.set_meta("stamp",world.look_stamp(site))
		var saved:=host.game.duplicate(true)
		world.refresh_detail(record)
		world.invite_kin()
		var model:Node3D=record.items["actor:6:0:%s"%site.age]
		var expected:=era if era>=3 and kind!="orc" else int(site.age)
		check(model.get_meta("period")==expected,"Stale period for "+kind+" at "+str(era))
		var family:=world.kin_of(site.id)
		check(family.size()>0 and family[0].get_meta("period")==expected,"Stale family for "+kind)
		check(host.game==saved,"Streaming altered save")
		if expected<3:continue
		if kind=="goblin":
			site.crafts=["metalwork","carpentry","orc_tools"];site.loot={"iron":2.}
			lair.set_meta("stamp",world.look_stamp(site))
			world.refresh_detail(record)
			model=record.items["actor:6:0:%s"%site.age]
			check(model.get_meta("metalwork"),"Metalwork did not change kit")
		timetable(site,model)
		site.phase="alert";site.warningUntil=host.game.time+7.5
		saved=host.game.duplicate(true)
		world.update_models(false,.1)
		check(model.has_meta("defending"),"Missed alert")
		check(host.game==saved,"Responding changed combat")
		site.phase="attack";site.combatUntil=host.game.time+5.
		world.update_models(false,.1)
		check(model.get_meta("clip")=={"orc":"cleave","goblin":"lunge","troll":"stomp"}[kind],"First strike "+kind)
		site.phase="idle"
	if kind=="goblin":
		site.crafts=["metalwork"]
		lair.set_meta("stamp",world.look_stamp(site))
		theft(record,site)
	parent.free()
	world.kin_wanted.clear();world.kin.clear();world.models.clear()

func quest()->void:
	var parent:=Node3D.new();root.add_child(parent)
	var band:={"c":4,"r":4,"path":[{"c":5,"r":4}],"due":4.}
	var game:={"ages":[6],"heroQuestsV1":{"quests":[{"id":2,"key":"potter_cargo","status":"incident","thief":band}]}}
	var ground:=func(_x:float,_z:float)->float:return 0.
	var before:=game.duplicate(true)
	var previous:=-99.
	for tick in 9:
		QuestView.track_detail(parent,game,Vector2i(4,4),tick*.5,tick*.5,ground)
		var m:Node3D=parent.get_node("HeroCommissionActors/Thief2")
		check(m.get_meta("period")==6 and m.position.x>previous,"Thief looped within one step")
		previous=m.position.x
	check(game==before,"Quest visual changed simulation")
	parent.free()

func run()->void:
	world.host=host
	for kind:String in ["orc","goblin","troll"]:
		wardrobe(kind)
		for era in 7:armed(kind,era)
		streaming(kind)
	quest()
	world.free();host.free()
	print("LATE_MYTHIC ",outfits," wardrobe rolls, ",encounters," armed roles, ",bad," errors")
	quit(0 if bad==0 else 1)
