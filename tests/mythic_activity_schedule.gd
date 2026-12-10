extends SceneTree
## Orkide, goblinite ja trollide päevakava: kahe mängupäeva jooksul saab iga liik kõik oma tegevused
## ja iga tegevuse klipp on mudelis olemas. Reeglite tööd (käsitöö, röövretke liige) ei muutu.
## godot --headless --path . -s tests/mythic_activity_schedule.gd
const Rules=preload("res://scripts/mythic_rules.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
const MythicWorld=preload("res://scripts/mythic_world.gd")
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var mw:=MythicWorld.new();var bad:=0
	for kind in ["orc","goblin","troll"]:
		var site:=Rules.new_site(kind,3,Vector2i(5,5),789,1)
		while site.members.size()<6:site.members.append(site.members[0].duplicate())
		var model:=mw.instantiate_creature(kind,0);root.add_child(model)
		var player: AnimationPlayer=model.get_meta("player")
		var acts:={};var clips:={};var crafting:=0;var samples:=0
		var t:=0.0
		while t<2880.0:
			Village.update_duties(site,t,[])
			for i in site.members.size():
				var life:=Village.plan(site,i,t)
				acts[life.act]=int(acts.get(life.act,0))+1;clips[life.clip]=int(clips.get(life.clip,0))+1
				if not player.has_animation(str(life.clip)):bad+=1;print("PUUDUB ",kind," ",life.act," ",life.clip)
			if site.members.any(func(m):return m.get("duty","")=="craft"):crafting+=1
			samples+=1;t+=5.0
		var expected: Array={"orc":["sleep","eat","sit","guard","craft","fetch"]+Village.ORC_DAY,"goblin":["sleep","eat","sit","guard","craft","fetch"]+Village.GOBLIN_NIGHT,"troll":["sleep","eat","sit","guard"]+Village.TROLL_NIGHT}[kind]
		for a in expected:
			if not acts.has(a):bad+=1;print("TEGEVUS PUUDUB ",kind," ",a)
		print("LIIK ",kind," tegevused ",acts.keys().size()," klipid ",clips.keys()," käsitöö ajast ",snappedf(100.0*crafting/samples,0.1)," %")
		model.free()
	mw.free()
	print("MYTHIC_SCHEDULE_OK" if bad==0 else "MYTHIC_SCHEDULE_VIGU %d" % bad)
	quit(0 if bad==0 else 1)
