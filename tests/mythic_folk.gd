extends SceneTree
## Orcs, goblins and trolls: every garment, tool and camp model that the rules of dress and work can ask for exists,
## the families of the camps live by the hour, stay in the camp and leave no trace in the game.
## godot --headless --path . -s tests/mythic_folk.gd
const Rules=preload("res://scripts/mythic_rules.gd")
const Folk=preload("res://scripts/folk.gd")
const Kin=preload("res://scripts/folk_kin.gd")
const Camp=preload("res://scripts/folk_camp.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
const Manners=preload("res://scripts/folk_manners.gd")
const Motion=preload("res://scripts/mythic_creature_motion.gd")
const MythicWorld=preload("res://scripts/mythic_world.gd")
var bad:=0
func check(ok: bool,what: String) -> void:
	if not ok:bad+=1;print("VIGA ",what)
func _initialize() -> void:run.call_deferred()
func run() -> void:
	# 1. clothes: every rank, every age, many seeds
	var seen:={}
	for kind: String in Folk.DRESS:
		for rank: String in Folk.DRESS[kind]:
			for age in 4:
				for seed_ in 60:
					for name: String in Folk.clothes(kind,age,rank,seed_):seen["%s_%s"%[Folk.figure(kind,rank),name]]=true
	for name: String in seen:
		check(ResourceLoader.exists(Folk.DIR+name+".glb"),"rõivas puudub: "+name)
	print("RÕIVAD ",seen.size())
	# 2. figures: men, women, old ones and children stand on their feet and are dressed
	var world:=MythicWorld.new();var women:=0
	for kind: String in ["orc","goblin","troll"]:
		for rank: String in ["chief","shaman","warrior","hunter","hand"]:
			for seed_ in 4:
				var model:=Folk.make(kind,rank,seed_%4,seed_);root.add_child(model)
				check(model.get_meta("player") is AnimationPlayer,"liigutused puuduvad: %s %s"%[kind,rank])
				check(model.find_children("*","MeshInstance3D",true,false).size()>=(3 if kind=="troll" else 5),"alasti: %s %s %d"%[kind,rank,seed_])
				check(str(model.get_meta("rank"))==rank,"auaste muutus: "+rank)
				if str(model.get_meta("look"))!=rank:women+=1
				model.free()
	check(women>0,"laagrites pole naisi")
	# 3. tools
	for clip: String in Motion.TOOLS:
		var held: Node3D=Motion.tool_mesh(str(Motion.TOOLS[clip]),1.);check(held!=null and not held.find_children("*","MeshInstance3D",true,false).is_empty() or held is MeshInstance3D,"tööriist puudub: "+str(Motion.TOOLS[clip]))
		if held!=null:held.free()
	for name: String in ["toysword","cane","rag","grinder"]:check(ResourceLoader.exists("res://assets/mythic/tools/tool_%s.glb"%name),"tööriist puudub: "+name)
	# 4. camp models, near and far
	var models:={}
	for kind: String in ["orc","goblin","troll"]:
		var rows: Array=Camp.EXTRAS[kind].duplicate();rows.append_array(Camp.EXTRAS.get(kind+"_settled",[]))
		for row: Array in rows:
			if not str(row[0]).begins_with("@"):models[row[0]]=true
		if kind=="troll":continue
		for age in 4:
			for settled in [false,true]:
				for style in ["sod","stilt"]:
					for i in 3:
						for role in ["hall","home","food","materials","craft"]:models[Camp.model_for({"kind":kind,"id":0,"age":age,"settled":settled,"villageStyle":style},role,i)]=true
	for name: String in models:
		check(ResourceLoader.exists("res://assets/mythic/village/%s.glb"%name),"laagri ese puudub: "+name)
		check(ResourceLoader.exists("res://assets/mythic/village/%s_far.glb"%name),"kauge kuju puudub: "+name)
	print("LAAGRI ESEMED ",models.size())
	# 5. families: two days, every five seconds
	for kind: String in ["orc","goblin","troll"]:
		for settled in [false,true]:
			for id in [3,4]:
				var site:=Rules.new_site(kind,id,Vector2i(5,5),789,1);site.settled=settled;site.age=1
				var place:=Village.layout(site);place.work={"quern":[Vector2(5,5),Vector2(0,1)],"tub":[Vector2(-5,5),Vector2(0,1)],"line":[Vector2(7,-4),Vector2(1,0)]}
				var before:=JSON.stringify(site);var folk:=Kin.people(site);check(not folk.is_empty(),"pere puudub: "+kind);check(JSON.stringify(folk)==JSON.stringify(Kin.people(site)),"pere muutub: "+kind)
				var clips:={};var acts:={};var reach:=float(place.patrol)+3.;var t:=0.
				while t<2880.:
					for i in folk.size():
						var life:=Kin.plan(site,i,folk[i],t,place,{0:Vector2(3,4)});clips[life.clip]=true;clips[life.stride]=true;acts[life.act]=int(acts.get(life.act,0))+1
						check((life.goal as Vector2).is_finite() and (life.goal as Vector2).length()<reach,"%s läheb laagrist välja: %s %s"%[kind,life.act,life.goal])
						check((life.goal as Vector2).distance_to(place.fire)>Camp.HEARTH[kind]+.3 or life.act=="sleep","%s astub lõkkesse: %s"%[kind,life.act])
						if Kin.asleep(kind,Kin.hour(t,i),folk[i].child):check(life.act=="sleep","%s ei maga öösel"%kind)
					t+=5.
				site.phase="alert"
				for i in folk.size():check(Kin.plan(site,i,folk[i],600.,place).act=="sleep","%s ei lähe häire ajal tuppa"%kind)
				site.phase="idle";check(JSON.stringify(site)==before,"pere muudab mängu seisu: "+kind)
				var figure: Node3D=Kin.make(world,site,0);root.add_child(figure);var player: AnimationPlayer=figure.get_meta("player")
				for clip: String in clips:check(player.has_animation(clip),"liigutus puudub: %s %s"%[kind,clip])
				if kind=="orc":check(clips.has("dance") and clips.has("clap"),"lapsed ei tantsi õhtul trummi järgi")
				if id==3 and settled:print("PERE ",kind," ",folk.size()," tegevused ",acts.keys())
				figure.free()
	world.free()
	print("MYTHIC_FOLK_OK" if bad==0 else "MYTHIC_FOLK_VIGU %d"%bad);quit(0 if bad==0 else 1)
