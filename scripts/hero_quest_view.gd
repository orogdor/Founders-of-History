extends RefCounted
## Tree-local models only; simulation never depends on frame timing or LOD.
const Crab=preload("res://scripts/hero_quest_crab_art.gd")
const Humans=preload("res://scripts/human_factory.gd")
const People=preload("res://scripts/world_marker_models.gd")
const Campaign=preload("res://scripts/hero_campaign.gd")
const Quests=preload("res://scripts/hero_quests.gd")

static func animate(parent: Node3D,time: float,moving: bool,q: Dictionary,clock: float)->void:
	var action:=str(q.get("action",""))
	var active:=clock-float(q.get("actionAt",-99.0))<2.2
	var work:=""
	if active and not moving:
		work=String({"pickup":"quest_pickup","attack":"attack","repair":"build","negotiate":"negotiate","scout":"scout_around","drive":"drive_off","escort":"drive_off","rescue":"rescue","fair":"watch_scan","investigate":"scout_around"}.get(action,""))
	var body:=parent.get_node_or_null("HeroActor") as Node3D
	# Both hands are needed (or an open hand is polite): the weapon is put away for a moment.
	if body!=null and body.has_meta("held_weapon") and not parent.has_meta("reading"):
		var weapon: Variant=body.get_meta("held_weapon")
		if is_instance_valid(weapon):(weapon as Node3D).visible=not work in ["quest_pickup","rescue","build","negotiate"]
	if body!=null and not work.is_empty() and parent.has_meta("world_people"):
		body.set_meta("motion_no_turn",true)
		for person in parent.get_meta("world_people"):
			if parent.get_meta("quest_pose_at",-1.0)!=float(q.get("actionAt",-1.0)):
				person.motion.work_clock=0.0
				person.motion.motion_work=0.0
			person.motion.apply(person.node,time,false,work)
		parent.set_meta("quest_pose_at",float(q.get("actionAt",-1.0)))
	else:
		People.animate(parent,time,moving)

static func piece(key: String,seed:int)->Node3D:
	if key=="ruin_blade":
		var blade:=Node3D.new()
		var kit:=preload("res://scripts/harbor_kit.gd").new(2,seed)
		kit.m.pole(Vector3(-.2,.06,0),Vector3(0,.06,0),.032,.032,"timber")
		kit.m.pole(Vector3(0,.06,-.12),Vector3(0,.06,.12),.018,.018,"iron",Color("d9a153"))
		kit.m.box(Vector3(.27,.06,0),Vector3(.54,.034,.08),"iron",Color("bcc8cd"))
		kit.m.pole(Vector3(.67,.069,.11),Vector3(.9,.06,.16),.046,.003,"iron",Color("c4d2d7"))
		kit.install(blade,"BrokenBlade")
		return blade
	if key=="crab":return Crab.make(seed)
	if key=="crab_shell":return Crab.shell(seed)
	if key=="wolf":
		var path:="res://assets/mythic/models/wolf_%d.glb" % (1+posmod(seed,5))
		if ResourceLoader.exists(path):
			var source: Variant=load(path)
			if source is PackedScene:
				var animal: Node3D=source.instantiate()
				var players:=animal.find_children("*","AnimationPlayer",true,false)
				if not players.is_empty() and players[0].has_animation("walk"):players[0].play("walk")
				return animal
	if key=="rat":
		var rat:=Node3D.new()
		var grey:=StandardMaterial3D.new();grey.albedo_color=Color("#625751")
		var pink:=StandardMaterial3D.new();pink.albedo_color=Color("#a78072")
		for specs in [
			[Vector3(0,.13,0),Vector3(.32,.23,.47),grey],
			[Vector3(0,.15,.23),Vector3(.21,.17,.23),grey],
			[Vector3(-.083,.235,.22),Vector3(.07,.08,.04),pink],
			[Vector3(.083,.235,.22),Vector3(.07,.08,.04),pink],
			[Vector3(.035,.065,-.31),Vector3(.045,.044,.27),pink],
			[Vector3(.13,.04,-.43),Vector3(.032,.032,.18),pink]]:
			var piece_mesh:=SphereMesh.new();piece_mesh.radial_segments=9;piece_mesh.rings=5
			var rat_part:=MeshInstance3D.new();rat_part.mesh=piece_mesh;rat_part.scale=Vector3(specs[1])*2
			rat_part.position=specs[0];rat_part.material_override=specs[2];rat.add_child(rat_part)
		return rat
	var node:=Node3D.new()
	var shape:=MeshInstance3D.new()
	var material:=StandardMaterial3D.new()
	if key in ["pottery","family_heirloom"]:
		if key=="pottery":
			var jug:=CylinderMesh.new()
			jug.height=.45;jug.top_radius=.12;jug.bottom_radius=.23;jug.radial_segments=12
			shape.mesh=jug;material.albedo_color=Color("#b77549");shape.position.y=.23
		else:
			var chest:=BoxMesh.new();chest.size=Vector3(.58,.30,.34)
			shape.mesh=chest;material.albedo_color=Color("#704334");shape.position.y=.15
			for i in [-1,1]:
				var band:=MeshInstance3D.new()
				var ribbon:=BoxMesh.new();ribbon.size=Vector3(.055,.32,.36);band.mesh=ribbon
				var brass:=StandardMaterial3D.new();brass.albedo_color=Color("#b89957");brass.metallic=.45
				band.material_override=brass;band.position=Vector3(i*.22,.15,0);node.add_child(band)
	else:
		# Neutral pack prop used only for recoverable items without hero art.
		var pack:=BoxMesh.new();pack.size=Vector3(.4,.30,.4);shape.mesh=pack
		material.albedo_color=Color("#8d704f");shape.position.y=.15
	shape.material_override=material;node.add_child(shape)
	return node

static func thief(seed: int,age:=0,cargo:="family_heirloom")->Node3D:
	# Use the game's existing Goblin creature, not a reskinned human.
	var Folk:=preload("res://scripts/folk.gd")
	if Folk.has("goblin"):
		var figure:=Folk.make("goblin","hand",age,seed*7+3)
		var loot:=piece(cargo,seed);loot.scale=Vector3.ONE*.52;loot.position=Vector3(0,.72,-.30);figure.add_child(loot)
		(figure.get_meta("player") as AnimationPlayer).play("escape");return figure
	var path:="res://assets/mythic/models/goblin_%d.glb" % (1+posmod(seed,5))
	if not path.is_empty() and ResourceLoader.exists(path):
		var asset: Variant=load(path)
		if asset is PackedScene:
			var actor: Node3D=asset.instantiate()
			var pack:=piece(cargo,seed);pack.scale=Vector3.ONE*.52;pack.position=Vector3(0,.64,-.25)
			actor.add_child(pack)
			var animation:=actor.find_children("*","AnimationPlayer",true,false)
			if not animation.is_empty() and animation[0].has_animation("walk"):animation[0].play("walk")
			return actor
	var model:=Node3D.new()
	var coat:=StandardMaterial3D.new();coat.albedo_color=Color("#647f3c")
	var body:=MeshInstance3D.new();var cap:=CapsuleMesh.new();cap.radius=.21;cap.height=.68;body.mesh=cap
	body.position.y=.38;body.material_override=coat;model.add_child(body)
	var bag:=piece(cargo,seed);bag.scale=Vector3.ONE*.62;bag.position=Vector3(0,.35,-.2);model.add_child(bag)
	return model

static func offset(item: Dictionary)->Vector3:
	var i:=int(item.get("ordinal",0))
	var a:=TAU*float(posmod(i,8))/8.0
	return Vector3(sin(a)*3.2,0.0,cos(a)*3.2)

static func arrange(node:Node3D,p:Vector3,height:Callable)->void:
	p.y=float(height.call(p.x,p.z));node.position=p

# Scouts stay with the expedition. Couriers and other rescued travellers
# only accompany it while the incident owns an actual carried person.
static func companions(scene:Node3D,live:Dictionary,hero:Dictionary,q:Dictionary,actor:Node3D,age:int,ground:Callable,elapsed:float)->void:
	var group:=[]
	if hero.has("roadScout"):group.append(["Scout"+str(int(hero.id)),"hunter"])
	if q.get("key","") in ["lost_factor","held_riders","road_escort"]:
		for item:Dictionary in q.get("objects",[]):
			if item.status=="carried":group.append(["Escort"+str(int(q.id))+"_"+str(int(item.ordinal)),"trading_post"])
	for i in group.size():
		var id:String=group[i][0]+"_"+str(age)
		var guest:=scene.get_node_or_null(id) as Node3D
		if guest==null:
			guest=Humans.create("man",age,group[i][1],id.hash())
			guest.name=id
			guest.scale=Vector3.ONE*1.66*Humans.size_factor(guest)
			Humans.own_clips(guest)
			guest.set_meta("travel_motion",People.Motion.new())
			scene.add_child(guest)
		live[id]=true
		var place:=actor.position+Basis(Vector3.UP,actor.rotation.y)*Vector3(1.02 if i%2 else -1.02,0.,-.83-floorf(i*.5)*1.12)
		arrange(guest,place,ground)
		var walking:bool=not hero.get("path",[]).is_empty()
		guest.rotation.y=actor.rotation.y if walking else atan2(actor.position.x-place.x,actor.position.z-place.z)
		guest.get_meta("travel_motion").apply(guest,elapsed+.64*i,walking,"talk" if not walking else "")

static func position_for(state:Dictionary,q:Dictionary,tile:Vector2i)->Vector3:
	if q.get("key","") not in ["lists","false_scales","road_escort","held_riders","lost_factor","ruin_blade","cave_watch"]:return Vector3.ZERO
	var city:=Quests.town(state,int(q.city))
	if city.is_empty() or Vector2i(city.c,city.r)!=tile:return Vector3.ZERO
	var issuer:String=Quests.Catalog.get_quest(q.key).needs[0]
	for b:Dictionary in city.economy.buildings:
		if b.get("type","")!=issuer or not b.get("ready",false) or float(b.get("hp",0))<=0.:continue
		var d:=preload("res://scripts/local_navigation.gd").door(b)
		var front:=Vector2(d.x-b.x,d.z-b.z).normalized()
		var p:=Vector2(d.x,d.z)+front*2.2-front.orthogonal()*1.7
		return Vector3(p.x,0.,p.y)
	return Vector3.ZERO

static func track_detail(root: Node3D,state: Dictionary,tile: Vector2i,clock: float,elapsed: float,ground: Callable)->void:
	var scene:=root.get_node_or_null("HeroCommissionActors") as Node3D
	if scene==null:
		scene=Node3D.new();scene.name="HeroCommissionActors";root.add_child(scene)
	var live: Dictionary={}
	var commons:=root.get_node_or_null("PublicSpaces")
	var board:Node3D=commons.board if commons!=null else null
	var readers:=0
	for hero: Dictionary in state.get("roamingHeroesV1",{}).get("heroes",[]):
		if preload("res://scripts/player_travel.gd").aboard(state,hero):continue
		var q:=Quests.quest(state,int(hero.get("questId",-1)))
		if Vector2i(int(hero.c),int(hero.r))!=tile:continue
		# Only a real visitor at rest may approach the notices. A trip or a
		# commission takes precedence. The view never chooses a job for them.
		var reading:bool=q.is_empty() and board!=null and readers<2 and hero.get("phase","")=="roam" and hero.get("path",[]).is_empty() and int(hero.get("age",0))>=1
		if q.is_empty() and not reading:continue
		var key:="Hero%s" % hero.id;live[key]=true
		var actor:=scene.get_node_or_null(key) as Node3D
		var look:String=hero.get("rpg",{}).get("look","")
		if actor!=null and actor.get_meta("look","")!=look:
			scene.remove_child(actor)
			actor.queue_free()
			actor=null
		if actor==null:
			actor=Node3D.new();actor.name=key;scene.add_child(actor)
			actor.set_meta("look",look)
			People.add_hero(actor,Campaign.look(state,hero),Campaign.age_for(state,hero),int(hero.id))
			actor.scale=Vector3.ONE*1.66/.415
			var label:=Label3D.new();label.name="HeroName";label.text=str(hero.name);label.position.y=.541;label.font_size=35
			label.pixel_size=.0042;label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;actor.add_child(label)
		if reading:
			var relic:=actor.get_node_or_null("CarriedRelic")
			if relic!=null:relic.queue_free()
			var body:=actor.get_node_or_null("HeroActor") as Node3D
			if body!=null:Humans.own_clips(body)
			actor.scale=Vector3.ONE*1.66/.415
			var nameplate:=actor.get_node("HeroName") as Label3D
			nameplate.pixel_size=.00188
			nameplate.modulate=Color("f7deaa")
			nameplate.position.y=.541
			actor.position=board.transform*Vector3(-.44 if readers==0 else .44,0.,.835)
			if commons.ground!=null:
				actor.position.y=commons.floor_at(Vector2(actor.position.x,actor.position.z),float(ground.call(actor.position.x,actor.position.z)))
			actor.rotation.y=board.rotation.y+PI
			var weapon:=actor.find_child("MasterWeapon",true,false) as Node3D
			if weapon!=null:weapon.hide()
			for person in actor.get_meta("world_people",[]):person.motion.apply(person.node,elapsed,false,"read_board")
			readers+=1
			actor.set_meta("reading",true)
			companions(scene,live,hero,q,actor,Campaign.age_for(state,hero),ground,elapsed)
			continue
		if actor.has_meta("reading"):
			var weapon:=actor.find_child("MasterWeapon",true,false) as Node3D
			if weapon!=null:weapon.show()
			actor.scale=Vector3.ONE*1.66/.415
			var nameplate:=actor.get_node("HeroName") as Label3D
			nameplate.pixel_size=.0042
			nameplate.modulate=Color.WHITE
			nameplate.position.y=.541
			actor.remove_meta("reading")
		var face:=float(q.get("actionHeading",0.0))
		actor.rotation.y=face
		arrange(actor,position_for(state,q,tile),ground)
		companions(scene,live,hero,q,actor,Campaign.age_for(state,hero),ground,elapsed)
		var bag:=actor.get_node_or_null("CarriedRelic") as Node3D
		if int(q.progress)>0 and bag==null and q.key in ["crab_shell","family_heirloom","potter_cargo"]:
			bag=piece("pottery" if q.key=="potter_cargo" else q.key,int(q.id))
			bag.name="CarriedRelic";bag.position=Vector3(.14,.55,-.17);bag.scale=Vector3.ONE*.24
			actor.add_child(bag)
		animate(actor,elapsed,not hero.path.is_empty(),q,clock)
	for q: Dictionary in Quests.rows(state):
		if q.status=="incident" and q.has("thief"):
			var band: Dictionary=q.thief
			if Vector2i(int(band.c),int(band.r))==tile:
				var id:="Thief%s"%q.id;live[id]=true
				var model:=scene.get_node_or_null(id) as Node3D
				if model==null:
					var ages: Array=state.get("ages",[])
					var team:=int(q.get("team",0))
					var age:=int(ages[team]) if team>=0 and team<ages.size() else 0
					model=thief(int(q.id),age if age>=3 else 0,"pottery" if q.key=="potter_cargo" else "family_heirloom")
					model.name=id;scene.add_child(model)
				# One four-second step of the real commission. Do not repeatedly
				# teleport the thief across a fixed lane while watching a tile.
				var u:=clampf(1.-(float(band.due)-clock)/4.,0.,1.)
				var direction:=Vector2.RIGHT
				if not band.path.is_empty():
					var next: Dictionary=band.path[0]
					direction=Vector2(float(next.c)-tile.x,float(next.r)-tile.y).normalized()
				var spot:=direction*(u-.5)*8.72+direction.orthogonal()*2.4
				arrange(model,Vector3(spot.x,0,spot.y),ground)
				model.rotation.y=atan2(direction.x,direction.y)
		if q.status!="work" or not q.get("visibleLocation",false):continue
		if Vector2i(int(q.c),int(q.r))!=tile:continue
		for item: Dictionary in q.get("objects",[]):
			if int(item.siteIndex)!=int(q.siteIndex):continue
			var status:=str(item.status);var kind:=str(item.kind)
			var since:=clock-float(item.get("defeatedAt",-100.0))
			var falling:=kind=="crab_shell" and status=="ground" and since<1.8
			if falling:kind="crab"
			if not (kind in ["wolf","rat"] and status=="alive" or kind=="crab" and (status=="alive" or falling) or kind in ["crab_shell","family_heirloom","pottery","ruin_blade"] and status=="ground"):continue
			var id:="Item"+str(item.id).replace("/","_")+"_"+kind;live[id]=true
			var prop:=scene.get_node_or_null(id) as Node3D
			if prop==null:
				prop=piece(kind,int(item.get("shellSeed",q.id)));prop.name=id;scene.add_child(prop)
			var p:=offset(item)
			if kind=="rat":p+=Vector3(sin(elapsed*3.0+float(item.ordinal))*.7,0,cos(elapsed*3.0+float(item.ordinal))*.45)
			arrange(prop,p,ground)
			prop.rotation.y=atan2(-p.x,-p.z)
			if kind=="crab":
				var active:=str(q.get("actionObject",""))==str(item.id)
				var mode:="attack" if active else "walk" if int(item.ordinal)%3==1 else "retreat" if int(item.ordinal)%3==2 else "idle"
				Crab.pose(prop,"fallen" if falling else mode,clampf(since/1.8,0.0,1.0) if falling else fposmod(elapsed*.7+float(item.ordinal)*.11,1.0))
	for child: Node in scene.get_children():
		if not live.has(str(child.name)):child.queue_free()
