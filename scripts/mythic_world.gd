extends Node3D

const Rules=preload("res://scripts/mythic_rules.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Habitats=preload("res://scripts/mythic_habitats.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const UI=preload("res://scripts/mythic_ui.gd")
const Equipment=preload("res://scripts/mythic_equipment.gd")
const Effects=preload("res://scripts/mythic_effects.gd")
const Livestock=preload("res://scripts/mythic_livestock.gd")
var host: Node
var overview: Node3D
var overview_nodes: Dictionary={}
var detail_tiles: Array=[]
var scenes: Dictionary={}
var models: Array=[]
var refresh_clock:=0.0
var ui: Control
var visual_time:=0.0
var fire_tiles: Dictionary={}
var fire_revision:=-1
var next_fire_expiry:=0.0
var pasture_tiles: Dictionary={}
var last_detail_mode:=false

func bind_world(owner_node: Node) -> void:
	host=owner_node
	Rules.ensure(host.game,host.grid,host.starts)
	if is_instance_valid(overview):overview.queue_free()
	overview=Node3D.new();overview.name="MythicOverview";add_child(overview);overview_nodes.clear()
	detail_tiles.clear();models.clear();refresh_clock=1.0
	fire_tiles.clear();fire_revision=-1;next_fire_expiry=0
	pasture_tiles.clear()
	if is_instance_valid(ui):ui.reset()

func install_ui(parent: Node) -> void:
	ui=UI.new();ui.host=host;ui.world=self;parent.add_child(ui)

func simulation_step(dt: float) -> void:
	Rules.tick(host.game,host.grid,dt)
	if host.settler.get("mythicDefeated",false) and (host.settler_mode or not host.city_created):
		if host.city_created and host.city_select.item_count>0:host.switch_city(host.city_select.selected);host.refresh_settler_options()
		else:
			host.paused=true;host.marker.visible=false;host.game.winner=-1
			host.update_status("Asunik langes olendite ohvriks. Ava menüü, et laadida salvestus või alustada uuesti.")
	for message: String in host.game.get("mythicMessages",[]):host.update_status(message)
	host.game.erase("mythicMessages")

func seen(site: Dictionary) -> bool:
	return host.reveal_all or host.game.explored[0].has("%d:%d"%[int(site.c),int(site.r)])

func tile_site(p: Vector2i) -> Dictionary:
	for site: Dictionary in host.game.get("mythicWorld",{}).get("sites",[]):
		if Rules.tile(site)==p and seen(site):return site
	return {}

func select_tile(p: Vector2i) -> bool:
	var site:=tile_site(p)
	if site.is_empty():return false
	if is_instance_valid(ui):ui.show_site(site)
	host.update_status(Catalog.title(site));return true

func glades(p: Vector2i) -> Array:
	var result: Array=[]
	for site: Dictionary in host.game.get("mythicWorld",{}).get("sites",[]):
		if Rules.tile(site)!=p:continue
		var center:=Grid.center(p.x,p.y)+Vector2(float(site.x)/4.5,float(site.z)/3.9)
		result.append(Vector3(center.x,7.0 if site.kind=="orc" else 4.0,center.y))
	return result

func attach_detail(parent: Node3D,p: Vector2i,heights: Array,visual: PackedVector4Array) -> void:
	var container:=Node3D.new();container.name="MythicDetail";parent.add_child(container)
	var record:={"node":weakref(container),"tile":p,"heights":heights,"visual":visual,"items":{}}
	detail_tiles.append(record);refresh_detail(record)

func instantiate_creature(kind: String,variant: int,far:=false) -> Node3D:
	var path:="res://assets/mythic/models/%s_%d%s.glb"%[kind,posmod(variant,5)+1,"_far" if far else ""]
	if not ResourceLoader.exists(path):path="res://assets/mythic/models/%s_%d.glb"%[kind,posmod(variant,5)+1]
	if not ResourceLoader.exists(path):return null
	if not scenes.has(path):scenes[path]=load(path)
	var model: Node3D=scenes[path].instantiate()
	var player: AnimationPlayer=model.find_child("AnimationPlayer",true,false)
	if player:
		for clip: StringName in player.get_animation_list():
			if str(clip) in ["idle","walk","run","sleep","fly"]:player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
		player.play("idle" if player.has_animation("idle") else str(player.get_animation_list()[0]))
		if far:player.pause()
	model.set_meta("player",player);model.set_meta("clip","idle");model.set_meta("kind",kind)
	if kind=="dragon" and not far:Effects.breath(model)
	return model

func set_clip(model: Node3D,clip: String,paused: bool) -> void:
	var player: AnimationPlayer=model.get_meta("player",null)
	if not is_instance_valid(player):return
	if not player.has_animation(clip):clip="idle"
	if model.get_meta("clip","")!=clip:
		player.play(clip,.18);model.set_meta("clip",clip)
	player.speed_scale=0.0 if paused else 1.0
	if not paused and not player.is_playing():player.play()

func _process(delta: float) -> void:
	if not is_instance_valid(host) or host.game.is_empty() or not host.game.has("mythicWorld") or host.camera==null:return
	var stopped: bool=host.paused or host.simulation_paused or host.menu_open
	if not stopped:visual_time+=delta
	if last_detail_mode!=host.detail_mode:
		last_detail_mode=host.detail_mode;refresh_clock=.4
	refresh_clock+=delta
	if refresh_clock>=.4:
		refresh_clock=0;refresh_overview();index_fires();index_herds()
		for i in range(detail_tiles.size()-1,-1,-1):
			if detail_tiles[i].node.get_ref()==null:detail_tiles.remove_at(i)
			else:refresh_detail(detail_tiles[i])
		update_herds()
	update_models(stopped)
	for particle: CPUParticles3D in get_tree().get_nodes_in_group("mythic_particles"):particle.speed_scale=0.0 if stopped else 1.0

func index_fires() -> void:
	var now:=float(host.game.time);var revision:=int(host.game.mythicWorld.get("fireRevision",0))
	if revision==fire_revision and (next_fire_expiry==0 or now<next_fire_expiry):return
	fire_revision=revision;next_fire_expiry=0;fire_tiles.clear()
	for city: Dictionary in host.game.cities:
		var contexts: Array=[city];contexts.append_array(city.get("districts",{}).values())
		for context: Dictionary in contexts:
			for building: Dictionary in context.get("economy",{}).get("buildings",[]):
				var expiry:=float(building.get("mythicScorchedUntil",0))
				if expiry<=now:continue
				var p:=Rules.tile(context)
				if not fire_tiles.has(p):fire_tiles[p]=[]
				fire_tiles[p].append({"city":city.id,"building":building})
				next_fire_expiry=expiry if next_fire_expiry==0 else minf(next_fire_expiry,expiry)

func blocks_walker(x: float,z: float) -> bool:
	var point:=Vector2(x,z)
	for handle: WeakRef in models:
		var model: Node3D=handle.get_ref()
		if not is_instance_valid(model) or not model.is_visible_in_tree() or model.is_queued_for_deletion():continue
		var at:=model.global_position
		if at.y>host.detail_rendered_height(at.x,at.z)+2.5:continue
		var radius:=clampf(float(Catalog.entry(str(model.get_meta("kind"))).height)*.22,.3,1.3)+.3
		if point.distance_squared_to(Vector2(at.x,at.z))<radius*radius:return true
	return false

func refresh_overview() -> void:
	overview.visible=not host.detail_mode and host.battle_view==null
	if not overview.visible:return
	var keep: Dictionary={}
	for site: Dictionary in host.game.mythicWorld.sites:
		if not seen(site):continue
		var key:="site:%d"%int(site.id);keep[key]=true
		var stamp:="%s:%s:%s:%s"%[site.kind,site.age,site.settled,site.get("cleared",false)]
		if not overview_nodes.has(key) or overview_nodes[key].get_meta("stamp","")!=stamp:
			if overview_nodes.has(key):overview_nodes[key].queue_free()
			var marker:=Habitats.build(site,false);marker.set_meta("stamp",stamp);overview.add_child(marker);overview_nodes[key]=marker;marker.scale=Vector3.ONE*.045
			if Rules.alive(site):
				var creature:=instantiate_creature(site.kind,int(site.members[0].variant),true)
				if creature:creature.position=Vector3(0,0,4);creature.scale=Vector3.ONE*1.6;marker.add_child(creature)
			# An illustrated crest keeps small lairs identifiable at world scale.
			var portrait_path:="res://assets/mythic/portraits/%s_%d.png"%[site.kind,int(site.members[0].variant)+1]
			if ResourceLoader.exists(portrait_path):
				var crest:=MeshInstance3D.new();crest.name="Crest";var face:=QuadMesh.new();face.size=Vector2(29,29);crest.mesh=face
				var badge:=ShaderMaterial.new();badge.shader=preload("res://assets/mythic/lair_badge.gdshader");badge.set_shader_parameter("portrait",load(portrait_path));badge.set_shader_parameter("cleared",bool(site.get("cleared",false)))
				crest.material_override=badge;crest.position=Vector3(0,23,0);crest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				crest.extra_cull_margin=32.0
				marker.add_child(crest)
		var marker: Node3D=overview_nodes[key]
		var p: Vector3=host.cell_position(Rules.tile(site))+Vector3(1,0,1)
		p.y=host.world_marker_height(p)+.02;marker.position=p
		var crest:=marker.get_node_or_null("Crest")
		if crest:crest.look_at(host.camera.global_position,Vector3.UP,true)
	for raid: Dictionary in host.game.mythicWorld.raids:
		if not host.reveal_all and not host.Campaign.visible_now(host.game,0,raid):continue
		var key:="raid:"+str(raid.id);keep[key]=true
		if not overview_nodes.has(key):
			var creature:=instantiate_creature(raid.kind,int(raid.variant),true)
			if not creature:continue
			creature.scale=Vector3.ONE*.09;overview.add_child(creature);overview_nodes[key]=creature
		var node: Node3D=overview_nodes[key]
		var at:=raid_position(raid);var p:=Vector3((at.x-Grid.COLS*.5)*2+1,0,(at.y-Grid.ROWS*.5)*2+1)
		p.y=host.world_marker_height(p)+(.65 if Catalog.flying(raid.kind) else .04);node.position=p
		if not raid.path.is_empty():node.rotation.y=atan2(float(raid.path[0].c)-at.x,float(raid.path[0].r)-at.y)
	for key: String in overview_nodes.keys():
		if not keep.has(key):overview_nodes[key].queue_free();overview_nodes.erase(key)

func raid_position(raid: Dictionary) -> Vector2:
	var current:=Vector2(float(raid.c),float(raid.r))
	if raid.path.is_empty():return current
	var next:=Vector2(float(raid.path[0].c),float(raid.path[0].r))
	return current.lerp(next,clampf(float(raid.travel)/float(raid.stepTime),0,1))

func index_herds() -> void:
	pasture_tiles.clear();var visible_tiles: Dictionary={}
	for record: Dictionary in detail_tiles:
		if record.node.get_ref()!=null:visible_tiles[record.tile]=true
	if visible_tiles.is_empty():return
	for city: Dictionary in host.game.cities:
		var contexts: Array=[city];contexts.append_array(city.get("districts",{}).values())
		for context: Dictionary in contexts:
			var p:=Rules.tile(context)
			if not visible_tiles.has(p):continue
			for building: Dictionary in context.get("economy",{}).get("buildings",[]):
				if building.type!="pasture" or not Rules.active(building):continue
				if not pasture_tiles.has(p):pasture_tiles[p]=[]
				if not city.get("shelterHerds",false):
					pasture_tiles[p].append({"city":city.id,"building":building})

func refresh_detail(record: Dictionary) -> void:
	var parent: Node3D=record.node.get_ref()
	if not parent:return
	var keep: Dictionary={}
	for farm: Dictionary in pasture_tiles.get(record.tile,[]):
		var building: Dictionary=farm.building
		var key:="herd:%s:%s:%s"%[farm.city,building.get("x",0),building.get("z",0)];keep[key]=true
		if record.items.has(key):continue
		var herd:=Livestock.build(building);parent.add_child(herd);record.items[key]=herd
		herd.set_meta("herd",{"building":building,"record":record})
	for site: Dictionary in host.game.mythicWorld.sites:
		if Rules.tile(site)!=record.tile:continue
		var key:="lair:%d"%int(site.id);keep[key]=true
		var stamp:="%s:%s:%s"%[site.age,site.settled,site.loot.is_empty()]
		if not record.items.has(key) or record.items[key].get_meta("stamp","")!=stamp:
			if record.items.has(key):record.items[key].queue_free()
			var lair:=Habitats.build(site,true);lair.set_meta("stamp",stamp);parent.add_child(lair);record.items[key]=lair
			lair.position=Vector3(site.x,Terrain.visual_rendered_height(record.heights,record.visual,site.x,site.z),site.z)
			for home: Node in lair.get_children():
				if home is Node3D and home.has_meta("ground_home"):
					home.position.y=Terrain.visual_rendered_height(record.heights,record.visual,float(site.x)+home.position.x,float(site.z)+home.position.z)-lair.position.y
				elif home is MeshInstance3D and home.has_meta("terrain_patch"):
					var pool:=SurfaceTool.new();pool.begin(Mesh.PRIMITIVE_TRIANGLES)
					for segment in 32:
						var a:=segment*TAU/32;var b:=(segment+1)*TAU/32
						for point: Vector2 in [Vector2.ZERO,Vector2(cos(b)*4.3,sin(b)*3.6),Vector2(cos(a)*4.3,sin(a)*3.6)]:
							var h:=Terrain.visual_rendered_height(record.heights,record.visual,float(site.x)+point.x,float(site.z)+point.y)-lair.position.y+.12
							pool.set_uv(Vector2(.5+point.x/8.6,.5+point.y/7.2));pool.add_vertex(Vector3(point.x,h,point.y))
					pool.generate_normals();home.mesh=pool.commit()
			if site.loot.is_empty():
				for child in lair.get_children():
					if child.name.begins_with("Treasure"):child.hide()
		if not Rules.alive(site):continue
		for i in site.members.size():
			var travelling:=false
			for raid: Dictionary in host.game.mythicWorld.raids:
				if raid.site==site.id and int(raid.get("member",0))==i:travelling=true;break
			if float(site.members[i].hp)<=0 or travelling:continue
			var actor_key:="actor:%d:%d:%d"%[int(site.id),i,int(site.age)];keep[actor_key]=true
			if record.items.has(actor_key):continue
			var model:=instantiate_creature(site.kind,int(site.members[i].variant))
			if not model:continue
			if site.kind=="orc":Equipment.equip(model,int(site.age),site.members[i].role=="stone_thrower")
			parent.add_child(model);record.items[actor_key]=model
			model.set_meta("actor",{"site":site,"member":i,"record":record,"raid":false})
			models.append(weakref(model))
	for raid: Dictionary in host.game.mythicWorld.raids:
		var at:=raid_position(raid)
		if absi(roundi(at.x)-record.tile.x)>0 or absi(roundi(at.y)-record.tile.y)>0:continue
		var key:="traveller:"+str(raid.id);keep[key]=true
		if record.items.has(key):continue
		var model:=instantiate_creature(raid.kind,int(raid.variant))
		if not model:continue
		parent.add_child(model);record.items[key]=model;model.set_meta("actor",{"data":raid,"record":record,"raid":true});models.append(weakref(model))
	for damage: Dictionary in fire_tiles.get(record.tile,[]):
		var building: Dictionary=damage.building
		var key:="fire:%s:%s:%s"%[damage.city,building.get("x",0),building.get("z",0)];keep[key]=true
		if record.items.has(key):continue
		var fire:=Effects.fire(1.3);parent.add_child(fire);record.items[key]=fire
		var x:=float(building.get("x",0));var z:=float(building.get("z",0))
		fire.position=Vector3(x,Terrain.visual_rendered_height(record.heights,record.visual,x,z)+2.5,z)
	for key: String in record.items.keys():
		if keep.has(key):continue
		var old: Node3D=record.items[key]
		if old.has_meta("actor"):
			var actor: Dictionary=old.get_meta("actor")
			var fallen:=false
			if not actor.raid:fallen=float(actor.site.members[int(actor.member)].hp)<=0
			else:
				var home:=Rules.site_by_id(host.game,int(actor.data.site))
				fallen=not home.is_empty() and float(home.members[int(actor.data.get("member",0))].hp)<=0
			if fallen:
				if not old.has_meta("death_until"):old.set_meta("death_until",visual_time+3.0)
				if visual_time<float(old.get_meta("death_until")):continue
		old.queue_free();record.items.erase(key)

func update_herds() -> void:
	for record: Dictionary in detail_tiles:
		if record.node.get_ref()==null:continue
		for key: String in record.items:
			if not key.begins_with("herd:"):continue
			var herd: Node3D=record.items[key];var building: Dictionary=herd.get_meta("herd").building
			var angle:=float(building.get("buildingRotationV228",building.get("wallAngleV175",0)))
			var rotation:=Basis(Vector3.UP,angle)
			for animal: MeshInstance3D in herd.get_children():
				var i:=int(animal.get_meta("herd_index"));animal.visible=i<clampi(int(building.get("mythicHerd",6)),0,6)
				if not animal.visible:continue
				var phase:=visual_time*.18+i*2.7
				var local:=Vector3((i%3-1)*1.4+sin(phase)*.18,0,-.7+(i/3)*1.3+cos(phase)*.16)
				var point:=rotation*local+Vector3(float(building.get("x",0)),0,float(building.get("z",0)))
				point.y=Terrain.visual_rendered_height(record.heights,record.visual,point.x,point.z)
				animal.position=point;animal.rotation=Vector3(sin(phase)*.025,angle+i*1.6,0)

func update_models(stopped: bool) -> void:
	var occupied: Dictionary={}
	for i in range(models.size()-1,-1,-1):
		var model: Node3D=models[i].get_ref()
		if not is_instance_valid(model) or model.is_queued_for_deletion():models.remove_at(i);continue
		if not model.is_visible_in_tree():continue
		if model.has_meta("death_until"):
			set_clip(model,"death",stopped)
			var flame:=model.get_node_or_null("DragonBreath")
			if flame:flame.emitting=false
			continue
		var context: Dictionary=model.get_meta("actor")
		var record: Dictionary=context.record
		var x:=0.0;var z:=0.0;var heading:=0.0;var clip:="idle";var flying:=false
		if context.raid:
			var raid: Dictionary=context.data;var at:=raid_position(raid)
			x=(at.x-record.tile.x)*225;z=(at.y-record.tile.y)*195
			flying=Catalog.flying(raid.kind)
			clip="attack" if raid.phase=="strike" else "fly" if flying else "run" if raid.kind in ["goblin","wolf"] else "walk"
			if not raid.path.is_empty():heading=atan2(float(raid.path[0].c)-at.x,float(raid.path[0].r)-at.y)
			if raid.phase=="strike":
				x=float(raid.get("targetX",0));z=float(raid.get("targetZ",5))
				heading=PI
		else:
			var site: Dictionary=context.site;var member:=int(context.member)
			var phase:=visual_time*.13+member*2.4+int(site.id)
			var patrol: bool=member%2==1 or site.phase=="migrate"
			var radius:=3.5+member*.7
			x=float(site.x)+sin(phase if patrol else member*2.4)*radius;z=float(site.z)+cos(phase if patrol else member*2.4)*radius+4
			if site.kind=="orc":
				var point:=Vector2(x,z)
				var settled_houses: bool=site.get("settled",false) and int(site.age)>0
				var spread:=1.35 if settled_houses else 1.0
				var clearance:=6.0 if settled_houses else 5.0 if site.get("settled",false) else 3.5
				for tent in 4:
					var angle:=tent*TAU/4+.4;var center:=Vector2(site.x+cos(angle)*10*spread,site.z+sin(angle)*9*spread)
					if point.distance_to(center)<clearance:point=center+(point-center).normalized()*clearance
				var key: String=str(site.id)
				for other: Vector2 in occupied.get(key,[]):
					if point.distance_to(other)<1.5:point=other+(point-other).normalized()*1.5
				if not occupied.has(key):occupied[key]=[]
				occupied[key].append(point);x=point.x;z=point.y
			heading=phase+PI*.5 if patrol else member*2.4+PI
			clip="attack" if site.phase=="attack" else "walk" if patrol else "sleep" if site.kind in ["dragon","stone_golem"] else "idle"
		var ground:=Terrain.visual_rendered_height(record.heights,record.visual,x,z)
		model.position=Vector3(x,maxf(0,ground)+(5.0+sin(visual_time*1.4)*.3 if flying else 0),z);model.rotation.y=heading
		set_clip(model,clip,stopped)
		var breath:=model.get_node_or_null("DragonBreath")
		if breath:breath.emitting=context.raid and clip=="attack" and not stopped
