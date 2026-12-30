extends Node3D

const Rules=preload("res://scripts/mythic_rules.gd")
const Catalog=preload("res://scripts/mythic_catalog.gd")
const Habitats=preload("res://scripts/mythic_habitats.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const UI=preload("res://scripts/mythic_ui.gd")
const Equipment=preload("res://scripts/mythic_equipment.gd")
const Folk=preload("res://scripts/folk.gd")
const Effects=preload("res://scripts/mythic_effects.gd")
const AnimalMotion=preload("res://scripts/animal_motion.gd")
const Livestock=preload("res://scripts/mythic_livestock.gd")
const DetailLandscape=preload("res://scripts/detail_landscape.gd")
const VillageTrails=preload("res://scripts/mythic_village_trails.gd")
const FolkCamp=preload("res://scripts/folk_camp.gd")
const FolkGround=preload("res://scripts/folk_ground.gd")
const Manners=preload("res://scripts/folk_manners.gd")
const Kin=preload("res://scripts/folk_kin.gd")
const WorkPose=preload("res://scripts/mythic_work_pose.gd")
const Defence=preload("res://scripts/mythic_village_defence.gd")
const Jobs=preload("res://scripts/mythic_village_jobs.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
const Motion=preload("res://scripts/mythic_creature_motion.gd")
const BeastLife=preload("res://scripts/mythic_beast_life.gd")
const HabitatFauna=preload("res://scripts/habitat_fauna.gd")
const VillagerMotion=preload("res://scripts/mythic_villager_motion.gd")
## Metres of a camp on the campaign map.
const SKETCH_SCALE:=.052
var host: Node
var overview: Node3D
var overview_nodes: Dictionary={}
var detail_tiles: Array=[]
var scenes: Dictionary={}
var models: Array=[]
var kin: Array=[]          # [weakref, record]: families of the camps, looks only (folk_kin.gd)
var kin_wanted: Array=[]
var refresh_clock:=0.0
var ui: Control
var visual_time:=0.0
var next_herd_pose:=0.0
var fire_tiles: Dictionary={}
var fire_revision:=-1
var next_fire_expiry:=0.0
var pasture_tiles: Dictionary={}
var last_detail_mode:=false
var prey_seen: Dictionary={}   # selles kaadris näidatud saakloomad (teised peidetakse)
## Külaelanike eelmise kaadri asukohad, pead ja lõkkeringid (mythic_villager_motion.gd: vahe hoidmine, pilk).
var village_spots: Dictionary={}
var village_heads: Dictionary={}
var village_circle: Dictionary={}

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
			host.update_status("The settler fell victim to the creatures. Open the menu to load a save or start again.")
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

func glades(p: Vector2i,overview:=false) -> Array:
	var result: Array=[]
	if overview:
		# On the campaign map a camp is drawn larger than life; no wood hides it.
		for site: Dictionary in host.game.get("mythicWorld",{}).get("sites",[]):
			if Rules.tile(site)==p:
				var middle:=Grid.center(p.x,p.y);result.append(Vector3(middle.x,float({"orc":21.,"goblin":15.,"troll":13.}.get(site.kind,7.)),middle.y))
		return result
	for site: Dictionary in host.game.get("mythicWorld",{}).get("sites",[]):
		if Rules.tile(site)!=p:continue
		var pos:=Vector2(site.x,site.z)
		for record:Dictionary in detail_tiles:
			if record.tile!=p:continue
			var survey:VillageTrails=record.get("surveys",{}).get(site.id)
			if survey!=null and survey.valid:
				pos=survey.base
				break
		var center:=Grid.center(p.x,p.y)+pos/Vector2(4.5,3.9)
		result.append(Vector3(center.x,7.0 if site.kind=="orc" else 4.0,center.y))
	# Decorative forest fill yields narrowly along the worn bank trail. Actual
	# harvestable trees were treated as obstacles, never hidden or removed.
	for record:Dictionary in detail_tiles:
		for survey:VillageTrails in record.get("surveys",{}).values():
			if not survey.valid or not survey.paths.has("bank"):continue
			var path:PackedVector2Array=survey.paths.bank
			for i in range(1,path.size()):
				var count:=maxi(1,ceili(path[i-1].distance_to(path[i])/6.))
				for j in count:
					var v:=path[i-1].lerp(path[i],float(j)/count)
					if survey.tile+survey.point_tile(v)!=p:continue
					var k:=survey.atlas_center+v/Vector2(4.5,3.9)
					result.append(Vector3(k.x,.70,k.y))
	return result

## Trodden earth of a camp, and the grass that no longer grows there.
## Where no better place was to be found, the loose rocks among the huts make way. Looks only.
func clear_rocks(parent:Node3D,site:Dictionary,survey:VillageTrails) -> void:
	var land:=parent.get_parent()
	if land==null:return
	var fire:Vector2=survey.base+survey.layout.fire;var plaza:=float(survey.layout.seat)+(2.6 if site.kind!="troll" else 4.)
	var spots:Array=[[fire,plaza]]
	for plot:Dictionary in survey.layout.get("plots",[]):spots.append([survey.base+plot.at,2.6 if plot.role in ["home","hall"] else 1.8]);spots.append([survey.base+plot.entry,.9])
	if site.kind=="troll":spots.append([survey.base,3.5])
	for node:Node in land.get_children():
		if not node is MultiMeshInstance3D or not node.has_meta("landform_key"):continue
		if str(node.get_meta("landform_key")).get_slice("/",0) not in ["rock","talus"]:continue
		var stones:MultiMesh=node.multimesh
		for i in stones.instance_count:
			var frame:=stones.get_instance_transform(i);var at:=Vector2(frame.origin.x,frame.origin.z);var size:=frame.basis.get_scale();var radius:=maxf(size.x,size.z)*.72
			if radius<.05:continue
			for spot:Array in spots:
				if at.distance_to(spot[0])<radius+float(spot[1]):stones.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3.ONE*.001),frame.origin-Vector3.UP*20.));break

func trample(record:Dictionary,parent:Node3D,lair:Node3D,site:Dictionary,survey:VillageTrails) -> void:
	clear_rocks(parent,site,survey)
	var ground=FolkGround.of(site,survey.layout,survey)
	ground.surface(lair,survey.altitude,Vector3(survey.base.x,survey.altitude(survey.base),survey.base.y))
	if not record.has("camps"):record.camps={}
	record.camps[site.id]=ground
	var view:=parent.get_parent()
	if view==null:return
	view.set_meta("camps",record.camps.values())
	for cover in [view.get("ground_cover"),view.get("close_cover")]:
		if is_instance_valid(cover) and cover.has_method("set_camps"):cover.set_camps(record.camps.values())

func attach_detail(parent: Node3D,p: Vector2i,heights: Array,visual: PackedVector4Array) -> void:
	var container:=Node3D.new();container.name="MythicDetail";parent.add_child(container)
	var record:={"node":weakref(container),"tile":p,"heights":heights,"visual":visual,"items":{},"surveys":{}}
	detail_tiles.append(record);refresh_detail(record)

## Orcs, goblins and trolls are dressed figures of scripts/folk.gd; `who` tells rank, age and seed.
func instantiate_creature(kind: String,variant: int,far:=false,who: Dictionary={}) -> Node3D:
	if Folk.has(kind):
		if far:return Folk.miniature(kind,variant)
		var figure:=Folk.make(kind,str(who.get("rank",["chief","shaman","warrior","hunter","hand"][posmod(variant,5)])),int(who.get("age",0)),int(who.get("seed",variant)),variant,bool(who.get("metalwork",false)))
		var mover: AnimationPlayer=figure.get_meta("player");mover.play("idle");mover.seek(fposmod(variant*.67,mover.get_animation("idle").length),true);figure.set_meta("clip","idle");return figure
	var path:="res://assets/mythic/models/%s_%d%s.glb"%[kind,posmod(variant,5)+1,"_far" if far else ""]
	if not ResourceLoader.exists(path):path="res://assets/mythic/models/%s_%d.glb"%[kind,posmod(variant,5)+1]
	if not ResourceLoader.exists(path):return null
	if not scenes.has(path):scenes[path]=load(path)
	var model: Node3D=scenes[path].instantiate()
	var player: AnimationPlayer=model.find_child("AnimationPlayer",true,false)
	if player:
		if not far:prepare_creature_clips(model,player,kind)
		for clip: StringName in player.get_animation_list():
			if str(clip) in ["idle","walk","run","sleep","fly","attack"]:player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
		player.play("idle" if player.has_animation("idle") else str(player.get_animation_list()[0]))
		if far:player.pause()
		elif player.has_animation("idle"):player.seek(fposmod(variant*.67,player.get_animation("idle").length),true)
	model.set_meta("player",player);model.set_meta("clip","idle");model.set_meta("kind",kind)
	if kind=="dragon" and not far:Effects.breath(model)
	return model

func prepare_creature_clips(model: Node3D,player: AnimationPlayer,kind: String) -> void:
	if not player.has_animation_library(""):return
	var library:=player.get_animation_library("")
	if library.has_animation("alert"):return
	var skeleton:=model.find_child("Skeleton3D",true,false) as Skeleton3D
	if skeleton==null:return
	if Village.has_life({"kind":kind}):
		# A-asendi käed keha kõrvale (seis, kõnd, jooks); tuletatud klipid pärivad selle
		var idle_path:=str(library.get_animation("idle").track_get_path(0)) if library.has_animation("idle") else ""
		if idle_path!="":Motion.relax_arms(library,skeleton,idle_path.get_slice(":",0),kind)
	var actions: Dictionary={"alert":"idle"}
	if kind in ["wolf","unicorn","griffin","bog_beast","harpy","forest_spirit"]:actions["forage"]="idle"
	# koletiste elu (mythic_beast_life.gd): söömine saagi juures, hundi ulg
	if kind in ["wolf","griffin","harpy","bog_beast","dragon"]:actions["feed"]="idle"
	if kind=="wolf":actions["howl"]="idle"
	# nelijalgsed heidavad magama pikali (mudeli oma "sleep" vaid langetab pea)
	if skeleton.find_bone("back_upper_L")>=0 and library.has_animation("sleep"):actions["rest"]="sleep"
	if kind=="goblin":actions["prowl"]="walk";actions["loot"]="attack"
	if kind=="orc":actions["throw"]="attack"
	if Village.has_life({"kind":kind}):
		# küla elu: istumine, söömine, töö (raiumine/kivide lõhkumine), koorma kandmine, sorimine
		actions["sit"]="idle";actions["eat"]="idle";actions["work"]="attack";actions["carry"]="walk";actions["forage"]="idle"
		if not actions.has("prowl"):actions["prowl"]="walk"
		if not actions.has("loot"):actions["loot"]="idle"
	if kind=="dragon":actions["breath"]="attack"
	if Catalog.flying(kind):actions["glide"]="fly";actions["dive"]="fly"
	var thigh:=skeleton.find_bone("leg_lower_L")
	var sit_drop:=skeleton.get_bone_rest(thigh).origin.length()*.9 if thigh>=0 else .4
	var root_bone:=skeleton.find_bone("root")
	var lie_drop:=skeleton.get_bone_global_rest(root_bone).origin.y*.55 if root_bone>=0 else .3
	for name: String in actions:
		if not library.has_animation(actions[name]):continue
		var clip:=library.get_animation(actions[name]).duplicate() as Animation
		clip.loop_mode=Animation.LOOP_LINEAR
		for track in clip.get_track_count():
			if name in ["sit","eat","rest"] and clip.track_get_type(track)==Animation.TYPE_POSITION_3D:
				# istudes laskub puus reie pikkuse võrra, pikali heites keha maani
				var tp:=clip.track_get_path(track)
				if tp.get_subname_count()>0 and str(tp.get_subname(0))=="root":
					var drop:=lie_drop if name=="rest" else sit_drop
					for key in clip.track_get_key_count(track):
						var v: Vector3=clip.track_get_key_value(track,key);clip.track_set_key_value(track,key,v-Vector3(0,drop,0))
				continue
			if clip.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
			var path:=clip.track_get_path(track)
			if path.get_subname_count()==0:continue
			var bone:=str(path.get_subname(0))
			var index:=skeleton.find_bone(bone)
			if index<0:continue
			var axes:=skeleton.get_bone_global_rest(index).basis.orthonormalized().inverse()
			var rest:=skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
			for key in clip.track_get_key_count(track):
				var phase:=clip.track_get_key_time(track,key)/clip.length
				var base: Quaternion=clip.track_get_key_value(track,key)
				if bone.begins_with("wing") and name in ["glide","dive"]:base=rest.slerp(base,0.12 if name=="glide" else 0.30)
				var delta:=creature_gesture("rest_hoof" if name=="rest" and kind=="unicorn" else name,bone,phase)
				if not delta.is_zero_approx():
					base=base*Quaternion(axes*Vector3.RIGHT,delta.x)*Quaternion(axes*Vector3.UP,delta.y)*Quaternion(axes*Vector3.BACK,delta.z)
				clip.track_set_key_value(track,key,base.normalized())
		library.add_animation(name,clip)
	if Village.has_life({"kind":kind}) and library.has_animation("idle"):
		# küla tegevuste klipid (raiumine, sepistamine, trummeldamine, saagi sorimine, kivide lõhkumine...)
		var track_path:=str(library.get_animation("idle").track_get_path(0))
		Motion.add_clips(library,skeleton,track_path.get_slice(":",0),kind)

func creature_gesture(action: String,bone: String,t: float) -> Vector3:
	var pulse:=sin(t*PI)**2
	var swing:=sin(t*TAU)
	match action:
		"alert":
			if bone=="head":return Vector3(-0.15,swing*0.39,0.04*swing)
			if bone in ["neck","chest"]:return Vector3(-0.14,swing*0.10,0)
		"forage":
			if bone=="neck":return Vector3(0.50*pulse,0.05*swing,0)
			if bone=="head":return Vector3(0.27*pulse,0.10*swing,0)
			if bone=="tail":return Vector3(0,swing*0.22,0)
		"prowl","loot":
			if bone in ["spine","chest"]:return Vector3(0.20+0.12*pulse,0.07*swing,0)
			if bone=="head":return Vector3(-0.13,0.15*swing,0)
			if bone=="arm_lower_L" and action=="loot":return Vector3(-0.53*pulse,0,0)
		"throw":
			if bone=="arm_upper_R":return Vector3(-0.48*sin(t*TAU),0,-0.36*pulse)
			if bone=="arm_lower_R":return Vector3(-0.70*maxf(0.0,swing)+0.4*maxf(0.0,-swing),0,0)
			if bone=="chest":return Vector3(0,0.27*swing,0)
		"sit":
			if bone.begins_with("leg_upper"):return Vector3(-1.45,0,0)
			if bone.begins_with("leg_lower"):return Vector3(1.5,0,0)
			if bone.begins_with("foot"):return Vector3(-.1,0,0)
			if bone=="spine":return Vector3(.18,0,0)
			if bone.begins_with("arm_upper"):return Vector3(-.35,0,0)
			if bone.begins_with("arm_lower"):return Vector3(-.5,0,0)
		"eat":
			if bone=="arm_upper_R":return Vector3(-.95*pulse,0,.15*pulse)
			if bone=="arm_lower_R":return Vector3(-1.7*pulse,0,0)
			if bone=="head":return Vector3(.12*pulse,0,0)
			if bone.begins_with("leg_upper"):return Vector3(-1.45,0,0)
			if bone.begins_with("leg_lower"):return Vector3(1.5,0,0)
			if bone=="spine":return Vector3(.15,0,0)
		"work":
			if bone in ["spine","chest"]:return Vector3(.16+.1*pulse,0,0)
		"carry":
			if bone.begins_with("arm_upper"):return Vector3(-1.05,0,0)
			if bone.begins_with("arm_lower"):return Vector3(-.75,0,0)
			if bone=="spine":return Vector3(-.06,0,0)
		"feed":
			# pea saagi juures, rebib ja närib
			if bone=="neck":return Vector3(0.62+0.08*swing,0.06*sin(t*TAU*2.0),0)
			if bone=="head":return Vector3(0.30+0.16*maxf(0.0,swing),0.12*sin(t*TAU*2.0),0)
			if bone in ["spine","chest"]:return Vector3(0.10,0,0)
			if bone=="tail":return Vector3(0,0.18*swing,0)
		"rest":
			# pikali: tagajalad kõverdatud keha all, esijalad ees, pea madalal
			if bone.begins_with("back_upper"):return Vector3(-1.0,0,0)
			if bone.begins_with("back_lower"):return Vector3(1.9,0,0)
			if bone.begins_with("back_foot"):return Vector3(-0.6,0,0)
			if bone.begins_with("front_upper"):return Vector3(-1.25,0,0)
			if bone.begins_with("front_lower"):return Vector3(0.25,0,0)
			if bone=="neck":return Vector3(0.22+0.03*swing,0,0)
			if bone=="head":return Vector3(0.18,0,0)
			if bone=="tail":return Vector3(0.35,0.25,0)
		"rest_hoof":
			# sõraline heidab pikali: esijalad kõverdatud keha alla
			if bone.begins_with("back_upper"):return Vector3(-1.0,0,0)
			if bone.begins_with("back_lower"):return Vector3(1.9,0,0)
			if bone.begins_with("back_foot"):return Vector3(-0.6,0,0)
			if bone.begins_with("front_upper"):return Vector3(-0.45,0,0)
			if bone.begins_with("front_lower"):return Vector3(2.3,0,0)
			if bone=="neck":return Vector3(-0.1+0.03*swing,0,0)
			if bone=="tail":return Vector3(0.3,0.2,0)
		"howl":
			# koon taeva poole, ulg tõuseb ja vaibub
			var held:=minf(1.0,sin(t*PI)*1.8)
			if bone=="spine":return Vector3(-0.12*held,0,0)
			if bone=="neck":return Vector3(-0.70*held,0,0)
			if bone=="head":return Vector3(-0.55*held,0.04*swing,0)
			if bone=="tail":return Vector3(0.15*held,0,0)
		"breath":
			if bone=="neck":return Vector3(-0.42*pulse,0.055*swing,0)
			if bone=="head":return Vector3(0.19*pulse,-0.075*swing,0)
			if bone=="tail":return Vector3(0,0.24*swing,0)
		"glide","dive":
			if bone=="root":return Vector3(0.27 if action=="dive" else -0.035,0,0.035*swing)
			if bone=="tail":return Vector3(0.10*swing,0.08*swing,0)
	return Vector3.ZERO

func set_clip(model: Node3D,clip: String,paused: bool,rate:=1.0) -> void:
	var player: AnimationPlayer=model.get_meta("player",null)
	if not is_instance_valid(player):return
	if not player.has_animation(clip):clip="idle"
	var armed:=bool(model.get_meta("armed",false))
	if model.get_meta("clip","")!=clip or model.get_meta("clip_armed",false)!=armed:
		model.set_meta("stroke",int(model.get_meta("stroke",0))+1)
		player.play(Manners.shown(model,clip,player),0. if paused else .18 if clip in ["idle","walk","run","prowl","march","run_armed","skulk"] else .3);model.set_meta("clip",clip);model.set_meta("clip_armed",armed)
		Motion.show_tool(model,clip)
	player.speed_scale=0.0 if paused else rate
	if not paused and clip!="death" and not player.is_playing():
		# The next stroke of a bout differs from the last.
		model.set_meta("stroke",int(model.get_meta("stroke",0))+1);player.play(Manners.shown(model,clip,player))

func _process(delta: float) -> void:
	if not is_instance_valid(host) or host.game.is_empty() or not host.game.has("mythicWorld") or host.camera==null:return
	var stopped: bool=host.paused or host.simulation_paused or host.menu_open
	if not stopped:visual_time+=delta
	if DisplayServer.get_name()!="headless":Folk.read_ahead()
	if last_detail_mode!=host.detail_mode:
		last_detail_mode=host.detail_mode;refresh_clock=.4
	refresh_clock+=delta
	if refresh_clock>=.4:
		refresh_clock=0;refresh_overview();index_fires();index_herds()
		for i in range(detail_tiles.size()-1,-1,-1):
			if detail_tiles[i].node.get_ref()==null:detail_tiles.remove_at(i)
			else:refresh_detail(detail_tiles[i])
	if host.detail_mode and (refresh_clock==0.0 or visual_time>=next_herd_pose):
		next_herd_pose=visual_time+1.0/30.0
		update_herds()
	update_models(stopped,delta);hide_stale_prey()
	invite_kin();update_kin(stopped,delta)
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
	for record: Dictionary in detail_tiles:
		var parent: Node3D=record.node.get_ref()
		if not is_instance_valid(parent) or not parent.is_visible_in_tree():continue
		for lair: Node3D in record.items.values():
			if not is_instance_valid(lair) or lair.is_queued_for_deletion():continue
			var kind:=str(lair.get_meta("camp_kind",str(lair.name).trim_prefix("Lair_")))
			if kind not in ["orc","goblin"]:continue
			if Vector2(lair.global_position.x,lair.global_position.z).distance_squared_to(point)>36.*36.:continue
			for structure: Node3D in lair.get_children():
				var role:=FolkCamp.role_of(structure)
				if role not in ["hall","home"] or structure.has_meta("ruined"):continue
				var p:=structure.to_local(Vector3(x,structure.global_position.y,z))
				var limit: Vector2=FolkCamp.FOOT["%s_%s"%[kind,role]]
				if absf(p.x)<limit.x and absf(p.z)<limit.y:return true
	for handle: WeakRef in models:
		var model: Node3D=handle.get_ref()
		if not is_instance_valid(model) or not model.is_visible_in_tree() or model.is_queued_for_deletion() or model.has_meta("tent_sleepers"):continue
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
		var stamp:="%s:%s:%s:%s:%s:%d"%[site.kind,site.age,site.settled,site.get("cleared",false),site.get("villageStyle",""),int(site.get("ruinsRevision",0))]
		if not overview_nodes.has(key) or overview_nodes[key].get_meta("stamp","")!=stamp:
			if overview_nodes.has(key):overview_nodes[key].queue_free()
			var marker:=Habitats.build(site,false);marker.set_meta("stamp",stamp);overview.add_child(marker);overview_nodes[key]=marker;marker.scale=Vector3.ONE*(SKETCH_SCALE if Village.has_life(site) else .045)
			if Rules.alive(site):
				var creature:=instantiate_creature(site.kind,int(site.members[0].variant),true)
				if creature:creature.position=Vector3(0,0,4);creature.scale=Vector3.ONE*1.6;marker.add_child(creature)
			# An illustrated crest keeps small lairs identifiable at world scale.
			var portrait_path:="res://assets/mythic/portraits/%s_%d.png"%[site.kind,int(site.members[0].variant)+1]
			if ResourceLoader.exists(portrait_path):
				var crest:=MeshInstance3D.new();crest.name="Crest";var face:=QuadMesh.new();face.size=Vector2(33,33);crest.mesh=face
				var badge:=ShaderMaterial.new();badge.shader=preload("res://assets/mythic/lair_badge.gdshader");badge.set_shader_parameter("portrait",load(portrait_path));badge.set_shader_parameter("ring",preload("res://assets/ui/kit/ring.webp"));badge.set_shader_parameter("cleared",bool(site.get("cleared",false)))
				crest.material_override=badge;crest.position=Vector3(0,33 if Village.has_life(site) else 23,0);crest.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				crest.extra_cull_margin=32.0
				marker.add_child(crest)
		var marker: Node3D=overview_nodes[key]
		var p: Vector3=host.cell_position(Rules.tile(site))+Vector3(1,0,1)
		p.y=host.world_marker_height(p)+.02;marker.position=p
		if marker.has_meta("sketch"):
			# The camp follows the slopes of the campaign map.
			marker.add_child(FolkCamp.sketch(site,marker.get_meta("sketch"),func(q:Vector2)->float:return (host.world_marker_height(p+Vector3(q.x,0,q.y)*SKETCH_SCALE)-p.y)/SKETCH_SCALE));marker.remove_meta("sketch")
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
		# A thief on a merchant's road or carrying a family's goods is shown
		# larger and named so a player can follow the private chase.
		var thief:=raid.has("cartTarget") or raid.has("theftId")
		node.scale=Vector3.ONE*(.16 if thief else .09)
		var tag:=node.get_node_or_null("ThiefTag") as Label3D
		if thief and tag==null:
			tag=Label3D.new();tag.name="ThiefTag";tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			tag.pixel_size=.11;tag.font_size=29;tag.position.y=11.0;tag.modulate=Color("ffb18a");tag.outline_size=10;tag.no_depth_test=true
			node.add_child(tag)
		if tag!=null:
			tag.visible=thief
			if thief:tag.text=tr("Goblin thief") if raid.get("cargo",{}).is_empty() else tr("Goblin thief with stolen goods")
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

# Only streamed village tiles pay for the terrain survey. Adjacent water tiles
# are sampled with the same heights and river widths as the visible landscape.
## Villages of a tile that is about to come into sight, measured beside the picture.
var measured:={}
func site_stamp(site:Dictionary)->String:
	return "%s:%s:%s:%s"%[site.x,site.z,site.get("waterSource",{}),host.game.get("terrainRevision",0)] if Village.has_life(site) else ""

func prepare(p:Vector2i,heights:Array,visual:PackedVector4Array)->void:
	for site:Dictionary in host.game.mythicWorld.sites:
		if Rules.tile(site)!=p or not Village.has_life(site):continue
		var stamp:=site_stamp(site)
		if measured.has(site.id) and measured[site.id].signature==stamp:continue
		var survey:=survey_village({"tile":p,"heights":heights,"visual":visual},site,null);survey.signature=stamp
		if measured.size()>12:drop_measured(measured.keys()[0])
		measured[site.id]=survey
		if survey.valid:
			dry_camp(p);survey.look=look_stamp(site)
			survey.lair=Habitats.build(site,true,survey.layout,survey)

func drop_measured(id:Variant)->void:
	if is_instance_valid(measured[id].lair):measured[id].lair.free()
	measured.erase(id)

func _notification(what:int)->void:
	if what!=NOTIFICATION_PREDELETE:return
	for id:Variant in measured.keys():drop_measured(id)
	preload("res://scripts/resource_ground_view.gd").forget_ready()

func look_stamp(site:Dictionary)->String:
	return "%s:%s:%s:%s:%s"%[site.age,site.settled,site.loot.is_empty(),site.get("villageStyle",""),site_stamp(site)]

## The first figure of a people loads its body, clothes and movements.
var met:={}
func meet_people()->void:
	for site:Dictionary in host.game.get("mythicWorld",{}).get("sites",[]):
		if met.has(site.kind) or not Folk.has(site.kind):continue
		met[site.kind]=true
		var era:=Folk.period(site,host.game)
		for rank:String in ["warrior","hand"]:Folk.make(site.kind,rank,era,int(site.id)*5,0,knows_metal(site,era)).free()

static func knows_metal(site: Dictionary,era: int) -> bool:
	return era>=3 and site.get("kind","")=="goblin" and "metalwork" in site.get("crafts",[])

func dry_camp(p:Vector2i)->void:
	FolkCamp.dry=host.has_method("visual_biome") and str(host.visual_biome(p.y*Grid.COLS+p.x)) in ["desert","savanna","badlands"]

func survey_village(record:Dictionary,site:Dictionary,parent:Node3D) -> VillageTrails:
	var survey:=VillageTrails.new()
	survey.tile=record.tile
	survey.atlas_center=Grid.center(survey.tile.x,survey.tile.y)
	if host.cliff_ground!=null:survey.cliff_blocks=host.cliff_ground.blocks
	var water:Dictionary=site.get("waterSource",{})
	var offsets:Array[Vector2i]=[Vector2i.ZERO]
	if not water.is_empty():
		var target:=Vector2i(int(water.c),int(water.r))-survey.tile
		if target!=Vector2i.ZERO and absi(target.x)+absi(target.y)==1:offsets.append(target)
	for offset:Vector2i in offsets:
		var p:Vector2i=survey.tile+offset
		if p.x<0 or p.y<0 or p.x>=Grid.COLS or p.y>=Grid.ROWS:continue
		var h:Array=record.heights if offset==Vector2i.ZERO else Terrain.tile_heights(host.grid,p.x,p.y)
		var v:PackedVector4Array=record.visual if offset==Vector2i.ZERO else host.detail_visual_for(p.x,p.y)
		var segments:Array=host.detail_landscape_for(null,p.x,p.y,h,v) if offset==Vector2i.ZERO else DetailLandscape.build(null,host.grid,p.x,p.y,h,int(host.game.seed),host.world_height_samples,host.world_river_graph,false,v)
		survey.add_tile(offset,h,v,segments)
		if offset!=Vector2i.ZERO:
			var world:Dictionary=host.game.get("tileWorlds",{}).get("%d:%d"%[p.x,p.y],{})
			if world.is_empty():
				var cell:Dictionary=host.grid[p.y*Grid.COLS+p.x].duplicate(true)
				# This is only an obstruction survey: do not discover the adjacent
				# tile or mutate its deposits. Include potential solid resources.
				if not cell.get("webGeneratedV331",false):
					cell.deposits=cell.get("deposits",{}).duplicate()
					for key:String in ["wood","stone","ore"]:cell.deposits[key]=true
				world=preload("res://scripts/detail_world.gd").create(host.grid,cell,host.visual_biome(p.y*Grid.COLS+p.x),int(host.game.seed))
			survey.record_resources(world.get("resources",[]),Vector2(offset)*VillageTrails.SIZE)
	var view:Node=parent.get_parent() if parent!=null else null
	if view!=null and "resources" in view:survey.record_resources(view.resources)
	if host.world_vegetation!=null:survey.record_rocks(host.world_vegetation.visible_parts(survey.tile.x,survey.tile.y))
	if site.kind=="troll":
		# There are no tents to parcel here. Use the same dry-land and cliff
		# checks as a village, retaining the actual cave mouth as the anchor.
		survey.base=Vector2(site.x,site.z)
		survey.layout=Village.layout(site)
		survey.valid=true
		return survey
	survey.survey(site)
	if survey.valid and site.kind=="orc":
		var idx:=survey.tile.y*Grid.COLS+survey.tile.x
		var biome:String=host.visual_biome(idx)
		var species:String=preload("res://scripts/forest_scatter.gd").kind(biome,float(host.heat[idx]),float(host.moisture[idx]),.31)
		if species!="":
			survey.layout.grove_species=species
			survey.layout.grove_saplings=survey.grove_positions()
	return survey

func refresh_detail(record: Dictionary) -> void:
	if not record.has("surveys"):record.surveys={}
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
		var sig:=site_stamp(site)
		var stamp:=look_stamp(site)
		if not record.items.has(key) or record.items[key].get_meta("stamp","")!=stamp:
			if record.items.has(key):record.items[key].queue_free()
			var origin:=Vector2(site.x,site.z)
			var survey:VillageTrails=record.surveys.get(site.id)
			if Village.has_life(site) and (survey==null or survey.signature!=sig):
				survey=measured.get(site.id);measured.erase(site.id)
				if survey!=null and survey.signature!=sig and is_instance_valid(survey.lair):survey.lair.free()
				if survey==null or survey.signature!=sig:survey=survey_village(record,site,parent);survey.signature=sig
				record.surveys[site.id]=survey
			var lair:Node3D
			if survey!=null and not survey.valid:
				# No viable unoccupied parcel. Don't place a roof under water or on
				# top of a resource; the authoritative atlas settlement is untouched.
				lair=Node3D.new();lair.name="Lair_"+str(site.kind)
			else:
				dry_camp(record.tile)
				if survey!=null and is_instance_valid(survey.lair):
					if survey.look==stamp:lair=survey.lair
					else:survey.lair.free()
					survey.lair=null
				if lair==null:lair=Habitats.build(site,true,survey.layout if survey!=null else {},survey)
				if survey!=null:
					origin=survey.base
					trample(record,parent,lair,site,survey)
			lair.set_meta("stamp",stamp);parent.add_child(lair);record.items[key]=lair
			lair.position=Vector3(origin.x,Terrain.visual_rendered_height(record.heights,record.visual,origin.x,origin.y),origin.y)
			for home: Node in lair.get_children():
				if home is Node3D and home.has_meta("ground_home"):
					var loc:=origin+Vector2(home.position.x,home.position.z)
					var land:=func(p:Vector2)->float:return survey.altitude(p) if survey!=null else Terrain.visual_rendered_height(record.heights,record.visual,p.x,p.y)
					var level:float=land.call(loc)
					if home.has_meta("ground_span"):
						# Fences and long frames lie along the slope.
						var reach:=Vector2(home.basis.x.x,home.basis.x.z).normalized()*float(home.get_meta("ground_span"))*.5
						var low:float=land.call(loc-reach);var high:float=land.call(loc+reach)
						level=(low+high)*.5;home.rotation.z=clampf(atan2(high-low,reach.length()*2.),-.45,.45)
					home.position.y=level-lair.position.y+float(home.get_meta("ground_offset",0.0))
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
		if not Rules.alive(site) and not Kin.has_homes(site):continue
		var era:=Folk.period(site,host.game)
		var metalwork:=knows_metal(site,era)
		for i in site.members.size():
			var travelling:=false
			for raid: Dictionary in host.game.mythicWorld.raids:
				if raid.site==site.id and int(raid.get("member",0))==i:travelling=true;break
			if site.get("cleared",false) or float(site.members[i].hp)<=0 or travelling:continue
			var actor_key:="actor:%d:%d:%d"%[int(site.id),i,int(site.age)];keep[actor_key]=true
			# Keep the stable member key used by observation and selection. Goblins
			# and trolls do not have a simulation age tick, so check the dress too.
			if record.items.has(actor_key):
				var prior: Node3D=record.items[actor_key]
				if prior.get_meta("period",era)!=era or prior.get_meta("metalwork",metalwork)!=metalwork:
					prior.queue_free();record.items.erase(actor_key)
			if record.items.has(actor_key):
				var existing:Node3D=record.items[actor_key]
				if existing.has_meta("hidden_survey") and record.surveys.has(site.id) and record.surveys[site.id].valid:
					existing.remove_meta("hidden_survey")
					existing.show()
				continue
			var ranged:bool=str(site.members[i].get("role",""))=="stone_thrower";var rank: String=Equipment.rank(site.kind,int(site.id),i,ranged);var seed_: int=int(site.id)*5+i
			var model:=instantiate_creature(site.kind,int(site.members[i].variant),false,{"rank":rank,"age":era,"seed":seed_,"metalwork":metalwork})
			if not model:continue
			if Equipment.ARMS.has(site.kind):Equipment.equip(model,era,ranged,rank,seed_)
			parent.add_child(model);record.items[actor_key]=model
			model.set_meta("actor",{"site":site,"member":i,"record":record,"raid":false})
			models.append(weakref(model))
		if record.surveys.has(site.id) and record.surveys[site.id].valid and not site.has("migration"):
			for i in Kin.people(site).size():
				var kin_key:="kin:%d:%d:%d:%s"%[int(site.id),i,era,site.settled];keep[kin_key]=true
				if not record.items.has(kin_key) and not kin_wanted.any(func(w: Dictionary) -> bool:return w.key==kin_key):kin_wanted.append({"key":kin_key,"record":record,"site":site,"i":i,"period":era,"settled":site.settled})
	for raid: Dictionary in host.game.mythicWorld.raids:
		var at:=raid_position(raid)
		if absi(roundi(at.x)-record.tile.x)>0 or absi(roundi(at.y)-record.tile.y)>0:continue
		var home:=Rules.site_by_id(host.game,int(raid.site))
		var era:=Folk.period(home,host.game)
		var key:="traveller:"+str(raid.id);keep[key]=true
		if record.items.has(key):
			if record.items[key].get_meta("period",era)==era:continue
			record.items[key].queue_free();record.items.erase(key)
		var member:=int(raid.get("member",0));var place: String=Equipment.rank(raid.kind,int(raid.site),member);var seed_: int=int(raid.site)*5+member
		var model:=instantiate_creature(raid.kind,int(raid.variant),false,{"rank":place,"age":era,"seed":seed_,"metalwork":knows_metal(home,era)})
		if not model:continue
		if Equipment.ARMS.has(raid.kind):Equipment.equip(model,era,false,place,seed_)
		parent.add_child(model);record.items[key]=model;model.set_meta("actor",{"data":raid,"record":record,"raid":true});models.append(weakref(model))
	for damage: Dictionary in fire_tiles.get(record.tile,[]):
		var building: Dictionary=damage.building
		var key:="fire:%s:%s:%s"%[damage.city,building.get("x",0),building.get("z",0)];keep[key]=true
		if record.items.has(key):continue
		var fire:=Effects.fire(1.3);parent.add_child(fire);record.items[key]=fire
		var x:=float(building.get("x",0));var z:=float(building.get("z",0))
		fire.position=Vector3(x,Terrain.visual_rendered_height(record.heights,record.visual,x,z)+2.5,z)
	for id:Variant in record.surveys.keys():
		if not keep.has("lair:%d"%int(id)):record.surveys.erase(id)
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

## Families come in one by one, a figure a frame, so that a village never makes the view stop.
func invite_kin() -> void:
	while not kin_wanted.is_empty():
		var want: Dictionary=kin_wanted.pop_front();var parent: Node3D=want.record.node.get_ref()
		if parent==null or want.record.items.has(want.key) or not (Rules.alive(want.site) or Kin.has_homes(want.site)):continue
		if want.period!=Folk.period(want.site,host.game) or want.settled!=want.site.settled or want.site.has("migration"):continue
		add_kin(want.record,want.site,parent,int(want.i),want.key);return

func add_kin(record: Dictionary,site: Dictionary,parent: Node,i:=-1,key:="") -> void:
	for n in Kin.people(site).size():
		if i>=0 and n!=i:continue
		var model:=Kin.make(self,site,n,Folk.period(site,host.game) if is_instance_valid(host) else int(site.age))
		if model==null:continue
		parent.add_child(model)
		if key!="":record.items[key]=model
		kin.append([weakref(model),record])

func kin_of(id: Variant) -> Array:
	var out: Array=[]
	for row: Array in kin:
		var model: Node3D=row[0].get_ref()
		if is_instance_valid(model) and not model.is_queued_for_deletion() and model.get_meta("kin").site.id==id:out.append(model)
	return out

func update_kin(stopped: bool,delta: float) -> void:
	for i in range(kin.size()-1,-1,-1):
		var model: Node3D=kin[i][0].get_ref()
		if not is_instance_valid(model) or model.is_queued_for_deletion():kin.remove_at(i);continue
		var parent:=model.get_parent()
		if parent!=null and (not parent is Node3D or parent.is_visible_in_tree()):Kin.step(self,model,kin[i][1],stopped,delta)

func update_herds() -> void:
	for record: Dictionary in detail_tiles:
		var container: Node3D=record.node.get_ref()
		if container==null or not container.is_visible_in_tree():continue
		for key: String in record.items:
			if not key.begins_with("herd:"):continue
			var herd: Node3D=record.items[key];var building: Dictionary=herd.get_meta("herd").building
			var angle:=float(building.get("buildingRotationV228",building.get("wallAngleV175",0)))
			var rotation:=Basis(Vector3.UP,angle)
			for animal: Node3D in herd.get_children():
				var i:=int(animal.get_meta("herd_index"));animal.visible=i<clampi(int(building.get("mythicHerd",6)),0,6)
				if not animal.visible:continue
				var phase:=i*2.7+float(building.get("x",0))*.23
				var local:=Vector3((i%3-1)*2.15,0,-1.1+floori(i/3.0)*2.24)
				var point:=rotation*local+Vector3(float(building.get("x",0)),0,float(building.get("z",0)))
				if not animal.has_meta("placed_angle") or not is_equal_approx(float(animal.get_meta("placed_angle")),angle):
					point.y=Terrain.visual_rendered_height(record.heights,record.visual,point.x,point.z)
					animal.position=point;animal.rotation.y=angle+i*1.6;animal.set_meta("placed_angle",angle)
				AnimalMotion.pose(animal,Livestock.activity(visual_time+phase,i),visual_time,phase)

func sleeping_in_tent(model:Node3D,inside:bool)->void:
	if inside==model.has_meta("tent_sleepers"):return
	if inside:
		var hidden_parts: Array=[]
		for part in model.get_children():
			if part is Node3D and part.visible:
				hidden_parts.append(weakref(part));part.hide()
		model.set_meta("tent_sleepers",hidden_parts)
	else:
		for ref: WeakRef in model.get_meta("tent_sleepers"):
			var part:=ref.get_ref() as Node3D
			if part:part.show()
		model.remove_meta("tent_sleepers")

# The worker does not turn around halfway down a long bank path when the
# 18-second animation timer expires. The arrival, pause and return are visual;
# water/raid/workshop production still belong to the offscreen simulation.
func fetch_leg(model:Node3D,survey:VillageTrails,life:Dictionary,now:float) -> void:
	if not survey.layout.get("bank_valid",false):
		life.dry=true
		life.goal=survey.layout.craft;life.face=survey.layout.fire;life.clip="idle";return
	var path:PackedVector2Array=survey.paths.bank
	var outbound:bool=model.get_meta("fetch_leg",true)
	var target:Vector2=path[-1] if outbound else path[0]
	if model.get_meta("clip","")==("scoop" if outbound else "pour") and Vector2(model.position.x,model.position.z).distance_squared_to(target)<.0961:
		if not model.has_meta("fetch_arrival"):model.set_meta("fetch_arrival",now)
		if now-float(model.get_meta("fetch_arrival"))>=(2.55 if outbound else 2.45):
			outbound=not outbound;target=path[-1] if outbound else path[0]
			model.remove_meta("fetch_arrival")
	elif model.has_meta("fetch_arrival"):model.remove_meta("fetch_arrival")
	model.set_meta("fetch_leg",outbound)
	life.goal=target-survey.base;life.face=survey.bank_wet-survey.base if outbound else survey.layout.fire
	life.clip="scoop" if outbound else "pour"
	life.rate=1.
	life.loaded=not outbound

func route_waypoint(model:Node3D,survey:VillageTrails,here:Vector2,goal:Vector2) -> Vector2:
	if not model.has_meta("way_goal") or Vector2(model.get_meta("way_goal")).distance_squared_to(goal)>.4:
		var path:=PackedVector2Array()
		for key:String in survey.paths:
			var lane:PackedVector2Array=survey.paths[key]
			if goal.distance_squared_to(lane[-1])<.42 and here.distance_squared_to(lane[0])<1.:
				path=lane.duplicate();break
			if here.distance_squared_to(lane[-1])<1. and goal.distance_squared_to(lane[0])<.42:
				path=lane.duplicate();path.reverse();break
		# A carrier starting at a house first joins the known bank trail.
		# In particular, do not ask a coarse grid to independently rediscover
		# the narrow, fully dry last few metres at a shelving lake edge.
		if path.is_empty() and survey.paths.has("bank"):
			var bank:PackedVector2Array=survey.paths.bank
			if goal.distance_squared_to(bank[-1])<.20:
				var join:=survey.route(here,bank[0])
				if join.size()>0:
					path=join
					for j in range(1,bank.size()):path.append(bank[j])
		if path.is_empty():path=survey.route(here,goal)
		model.set_meta("way_path",path);model.set_meta("way_goal",goal);model.set_meta("way_i",1)
	var path:PackedVector2Array=model.get_meta("way_path",PackedVector2Array())
	var i:=int(model.get_meta("way_i",1))
	while i<path.size() and here.distance_squared_to(path[i])<.05:i+=1
	model.set_meta("way_i",i)
	# If no dry connection exists, wait rather than cutting across water.
	return path[i] if i<path.size() else here

## Külaelaniku animatsiooni liigutab külaharu käsitsi (pea pööratakse pärast seda); mujal jälle ise.
func release_manual(model: Node3D) -> void:
	if not model.has_meta("manual_anim"):return
	model.remove_meta("manual_anim")
	Jobs.clear(model)
	WorkPose.release(model)
	if model.has_meta("orc_gear"):Manners.hands(model,true)
	var player: AnimationPlayer=model.get_meta("player",null)
	if is_instance_valid(player):player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE

func update_models(stopped: bool,delta:=1.0/60.0) -> void:
	var occupied: Dictionary={}
	var intruders: Dictionary={}
	prey_seen.clear()
	var spots_before:=village_spots;var heads_before:=village_heads;var circle_before:=village_circle
	if not stopped:village_spots={};village_heads={};village_circle={}
	for i in range(models.size()-1,-1,-1):
		var model: Node3D=models[i].get_ref()
		if not is_instance_valid(model) or model.is_queued_for_deletion():models.remove_at(i);continue
		if not model.is_inside_tree() or not model.is_visible_in_tree():continue
		if model.has_meta("death_until"):
			release_manual(model)
			if model.has_meta("orc_gear"):Manners.hands(model,false)
			sleeping_in_tent(model,false)
			set_clip(model,"death",stopped)
			var flame:=model.get_node_or_null("DragonBreath")
			if flame:flame.emitting=false
			continue
		var context: Dictionary=model.get_meta("actor")
		var record: Dictionary=context.record
		# A paused frame must not re-sample the authored neck over the last
		# look-at pose or advance a journey. Still pose a newly streamed actor.
		if stopped and model.has_meta("motion_started") and model.has_meta("manual_anim"):
			var frozen:AnimationPlayer=model.get_meta("player")
			frozen.speed_scale=0.
			# Switching from a map distance to close inspection while paused
			# can still require the detailed prop and contact pass.
			WorkPose.animate(model,context.site.kind,model.get_meta("clip","idle"),model.get_meta("loaded",false),frozen)
			continue
		var x:=0.0;var z:=0.0;var heading:=0.0;var clip:="idle";var flying:=false
		var beast_rate:=-1.0;var roaring:=false
		var altitude:=0.0
		if context.raid:
			release_manual(model)
			sleeping_in_tent(model,false)
			var raid: Dictionary=context.data;var at:=raid_position(raid)
			x=(at.x-record.tile.x)*225;z=(at.y-record.tile.y)*195
			flying=Catalog.flying(raid.kind)
			clip="fly" if flying else "prowl" if raid.kind=="goblin" else "run" if raid.kind=="wolf" else "walk"
			if flying and fposmod(visual_time+float(raid.id)*0.43,5.6)>3.4:clip="glide"
			if not flying and raid.path.is_empty():clip="idle"
			if flying:altitude=5.0+sin(visual_time*1.4)*0.36
			if not raid.path.is_empty():heading=atan2(float(raid.path[0].c)-at.x,float(raid.path[0].r)-at.y)
			if raid.phase=="strike":
				x=float(raid.get("targetX",0));z=float(raid.get("targetZ",5))
				heading=PI
				clip={"dragon":"breath","goblin":"loot","griffin":"dive","harpy":"dive"}.get(raid.kind,"attack")
				if flying:altitude=2.2+0.45*sin(visual_time*2.7)
			if raid.kind=="goblin":
				clip=Jobs.raid_clip(raid,float(host.game.time))
				Manners.hands(model,clip in ["skulk","idle","run"])
		elif Village.has_life(context.site) and str(context.site.phase) in ["idle","away","alert","attack"] and not context.site.has("migration"):
			# küla elu: elanik kõnnib oma töökohta ja teeb seal tööd (vt mythic_village_life.gd)
			var site: Dictionary=context.site;var member:=int(context.member)
			var survey:VillageTrails=record.get("surveys",{}).get(site.id)
			if survey!=null and not survey.valid:
				model.set_meta("hidden_survey",true)
				model.hide();continue
			var origin:=survey.base if survey!=null else Vector2(float(site.x),float(site.z))
			var places:=survey.layout if survey!=null else Village.layout(site)
			var life:Dictionary
			var guard:Dictionary=model.get_meta("hero_guard",{})
			var pursuing:=float(guard.get("until",-1.))>float(host.game.time) and int(site.get("angerTeam",-1))==0
			var defending:bool=pursuing or site.phase in ["alert","attack"] or float(site.get("heroAlarmUntil",-1.))>float(host.game.time)
			if defending:
				# Drop a bucket or work tool immediately on an alarm. Defend
				# the current position, including a distant bank or watch post.
				if not model.has_meta("defending"):
					Jobs.clear(model)
					WorkPose.release(model)
					model.set_meta("defending",true)
				if not intruders.has(site.id):intruders[site.id]=Defence.bearing(host.game,site)
				var stand:Vector2=Vector2(model.position.x,model.position.z)-origin if model.has_meta("motion_started") else Vector2(places.fire)+Vector2.from_angle(2.4*member)*float(places.seat)
				life=Defence.respond(site,member,float(host.game.time),intruders[site.id],stand,places)
				if pursuing:
					var hero_at:Vector2=guard.at-origin
					var gap:=hero_at-stand
					var reach:=float(guard.reach)
					var striking:=float(model.get_meta("hero_swing",0.))>float(host.game.time)
					life.face=hero_at
					life.goal=stand if striking or gap.length()<reach*.8 else hero_at-gap.normalized()*reach*.64
					life.speed=2.1
					life.armed=true
					life.stride="run_armed"
					life.clip=("cast_stone" if reach>5. else "lunge" if site.kind=="goblin" else "cleave") if striking else ("feint" if site.kind=="goblin" else "brace")
				if survey!=null and life.goal!=stand and not survey.walkable(origin+Vector2(life.goal)):life.goal=stand;life.face=stand+Vector2(intruders[site.id])*6.
			else:
				if model.has_meta("defending"):
					model.remove_meta("defending")
					Jobs.clear(model)
				life=Village.plan(site,member,float(host.game.time),places)
				Manners.refine(model,site,member,life,places,float(host.game.time))
			Manners.rank_of(model,site,member)
			var finish_trip:=false
			if not defending and survey!=null and survey.layout.get("bank_valid",false) and model.has_meta("fetch_leg") and life.act not in ["fetch","guard","eat","sleep","sit"]:
				var at_home:=Vector2(model.position.x,model.position.z).distance_squared_to(survey.paths.bank[0])<.20
				finish_trip=not bool(model.get_meta("fetch_leg")) or not at_home
			if survey!=null and (life.act=="fetch" or finish_trip):
				var returning:=not bool(model.get_meta("fetch_leg",true))
				life.act="fetch";fetch_leg(model,survey,life,visual_time)
				if finish_trip and returning and model.get_meta("fetch_leg",false):
					# At home, the new duty takes priority over a second trip.
					model.remove_meta("fetch_leg")
					life=Village.plan(site,member,float(host.game.time),places)
					Manners.refine(model,site,member,life,places,float(host.game.time))
			else:
				if model.has_meta("fetch_leg"):model.remove_meta("fetch_leg")
				if model.has_meta("fetch_arrival"):model.remove_meta("fetch_arrival")
			if site.kind=="orc":
				if defending:
					model.set_meta("duel_target","foot" if pursuing else str(site.members[member].get("duelTarget","foot")))
				elif model.has_meta("duel_target"):model.remove_meta("duel_target")
			if not defending:Jobs.prepare(model,site,member,life,places,origin,visual_time,survey)
			# Applying a pending duty must never put a weapon in the water carrier's hands.
			if life.act=="fetch":life.armed=false
			Manners.hands(model,bool(life.get("armed",false)),bool(life.get("torch",false)))
			var goal:=origin+Vector2(life.goal)
			var key: String=str(site.id)
			# Shared destinations (especially beds) are intentional. Never
			# displace a surveyed station into a wall to separate two actors.
			var ring:Array=circle_before.get(key,[])
			if life.act=="sit" and str(site.kind)!="orc" and ring.size()>=2 and int(ring[posmod(floori(visual_time/5.5)+int(site.id),ring.size())].member)==member:
				life.clip="tell"
			var here:Vector2=Vector2(model.position.x,model.position.z) if model.has_meta("motion_started") else (survey.paths.bank[0] if survey!=null and life.act=="fetch" and survey.paths.has("bank") else goal)
			var target:=goal
			if survey!=null and here.distance_squared_to(goal)>.09:
				target=route_waypoint(model,survey,here,goal)
			elif model.has_meta("way_goal"):model.remove_meta("way_goal")
			var away:=here.distance_to(goal)
			# loomulik liikumine: oma tempo, kiirendus ja pidurdus, vahe teistega, seisatamine (mythic_villager_motion.gd)
			var base_speed:=float(Village.SPEED.get(str(site.kind),1.4))
			var pause:=str(model.get_meta("pause_state",""))
			if not stopped:
				pause=VillagerMotion.pause_state(model,away>.3,str(life.act),visual_time,member)
				# Nobody dusts off his knees or looks about first when the horn sounds.
				if defending:pause=""
				model.set_meta("pause_state",pause)
			var others: Array=[]
			var site_spots: Dictionary=spots_before.get(key,{})
			for m in site_spots:
				if int(m)!=member:others.append(site_spots[m])
			if away>.3 and not stopped and pause!="rise" and target!=here:
				var top:=0. if life.get("hold",false) else base_speed*VillagerMotion.pace(int(site.id),member)*float(life.get("speed",1.))
				var step:=VillagerMotion.move(model,here,target,goal,top,delta,others)
				if survey==null or survey.walkable(step):here=step
				else:
					# Sidestepping is optional at a narrow ford.
					step=here.move_toward(target,float(model.get_meta("walk_speed"))*delta)
					if survey.walkable(step):here=step
					else:target=here
			elif not stopped:model.set_meta("walk_speed",0.0)
			var stranded:=here.distance_squared_to(target)<.00001 and here.distance_to(goal)>.3
			var walking:=here.distance_to(goal)>.3 and not stranded and pause!="rise"
			if away>.3 and not walking and not stranded and pause=="" and not stopped and not defending:
				# Crossing the arrival threshold this frame must not start
				# a single frame of work before the settling animation.
				pause=VillagerMotion.pause_state(model,false,str(life.act),visual_time,member)
				model.set_meta("pause_state",pause)
				model.set_meta("walk_speed",0.)
			# Ease the last few centimetres into a small seat or a precise
			# work position before the clip begins. Keep the dry-path check.
			if not stopped and pause=="settle" and away>0. and away<=.3:
				var final_step:=here.move_toward(goal,.52*delta)
				if survey==null or survey.path_clear(here,final_step):here=final_step
			var face:Vector2=origin+Vector2(life.face)
			heading=atan2(target.x-here.x,target.y-here.y) if walking else atan2(face.x-here.x,face.y-here.y)
			clip=Jobs.stride(str(site.kind),life) if walking else ("idle" if stranded or pause!="" else str(life.clip))
			if walking and life.get("hold",false) and float(model.get_meta("walk_speed",0.))<.12:clip="listen";life.rate=1.
			if pause=="settle" and (life.act=="fetch" or (life.act=="carry" and life.loaded)):
				# Keep the pail or load in hand while orienting at the station.
				clip=Jobs.stride(str(site.kind),life)
				life.rate=.22
			var ground_here:=survey.altitude(here) if survey!=null else Terrain.visual_rendered_height(record.heights,record.visual,here.x,here.y)
			if not model.has_meta("motion_started"):model.set_meta("motion_started",true);model.rotation.y=heading;model.position=Vector3(here.x,ground_here,here.y)
			if not stopped:
				model.position=Vector3(here.x,maxf(0,ground_here),here.y)
				model.rotation.y=lerp_angle(model.rotation.y,heading,1.0-exp(-delta*8.0))
			if not model.has_meta("manual_anim"):
				var own: AnimationPlayer=model.get_meta("player",null)
				if is_instance_valid(own):own.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL;model.set_meta("manual_anim",true)
			var stride_rate:=Manners.steps(str(site.kind),clip,bool(life.get("armed",false)),float(model.get_meta("walk_speed",base_speed)))
			set_clip(model,clip,stopped,stride_rate if walking and clip!="listen" else float(life.rate))
			model.set_meta("village_act",str(life.act))
			model.set_meta("loaded",bool(life.get("loaded",false)))
			if stopped and is_instance_valid(model.get_meta("player",null)):model.get_meta("player").advance(0.)
			if not stopped:
				var player_now: AnimationPlayer=model.get_meta("player",null)
				if is_instance_valid(player_now):player_now.advance(delta)
				var eye:=float(Catalog.entry(str(site.kind)).height)*0.88
				var head_at:=model.global_position+Vector3.UP*eye
				if not village_spots.has(key):village_spots[key]={};village_heads[key]={};village_circle[key]=[]
				village_spots[key][member]=here;village_heads[key][member]=head_at
				if str(life.act) in VillagerMotion.SITTING and not walking:village_circle[key].append({"member":member,"head":head_at,"tells":clip=="tell"})
				var look: Variant=VillagerMotion.look_target(member,str(life.act),pause,walking,visual_time,int(site.id),model.global_position,heading,eye,circle_before.get(key,[]),heads_before.get(key,{}))
				VillagerMotion.turn_head(model,look,eye,delta)
			var playing:AnimationPlayer=model.get_meta("player",null)
			if is_instance_valid(playing):
				WorkPose.animate(model,str(site.kind),clip,bool(life.get("loaded",false)),playing)
			# orkid magavad telgis: kohale jõudes peidetakse keha (sõlm ise jääb nähtavaks, et uuendus jätkuks)
			var inside: bool=site.kind in ["orc","goblin"] and life.act=="sleep" and not walking and not stranded and not life.get("blocked",false)
			sleeping_in_tent(model,inside)
			continue
		elif BeastLife.handles(str(context.site.kind)) and str(context.site.phase) not in ["alert","attack","migrate","defeated","flee"] and not context.site.has("migration"):
			# koletise elu pesa ümber: jaht, söömine, puhkus, rändamine (vt mythic_beast_life.gd)
			sleeping_in_tent(model,false)
			var site: Dictionary=context.site;var member:=int(context.member)
			var origin:=Vector2(float(site.x),float(site.z))
			var heights: Array=record.heights;var visual: PackedVector4Array=record.visual
			var marsh: bool=str(site.kind)=="bog_beast"   # sookoll elab märjal maal
			var open:=func(p: Vector2)->bool:
				var at:=origin+p
				return Terrain.contains_local(at) and (marsh or Terrain.dry_ground(heights,visual,at.x,at.y))
			var life:=BeastLife.plan(site,member,float(host.game.time),open)
			var spot: Vector2=life.at
			x=origin.x+spot.x;z=origin.y+spot.y;altitude=float(life.get("alt",0.0))
			clip=str(life.clip);beast_rate=float(life.get("rate",1.0))
			var look: Vector2=life.get("dir",Vector2.ZERO)
			heading=atan2(look.x,look.y) if look!=Vector2.ZERO else model.rotation.y
			roaring=bool(life.get("roar",false))
			if life.has("prey"):
				var group: Array=life.prey if life.prey is Array else [life.prey]
				for g in group.size():show_prey(record,"%d:%d:%d"%[int(site.id),member,g],origin,group[g],stopped,model)
		else:
			release_manual(model)
			sleeping_in_tent(model,false)
			var site: Dictionary=context.site;var member:=int(context.member)
			var phase:=visual_time*.13+member*2.4+int(site.id)
			var patrol: bool=(member%2==1 or site.phase=="migrate") and site.phase not in ["alert","attack"]
			var radius:=3.5+member*.7
			var survey:VillageTrails=record.get("surveys",{}).get(site.id)
			var origin:=survey.base if survey!=null and survey.valid else Vector2(float(site.x),float(site.z))
			x=origin.x+sin(phase if patrol else member*2.4)*radius;z=origin.y+cos(phase if patrol else member*2.4)*radius+4
			if site.kind=="orc":
				var point:=Vector2(x,z)
				for plot: Dictionary in Village.layout(site).plots:
					var center:=origin+Vector2(plot.at)
					var clearance:=3.7 if plot.role=="hall" else 2.5
					if point.distance_to(center)<clearance:
						var delta_to_center:=point-center
						point=center+(delta_to_center.normalized() if delta_to_center!=Vector2.ZERO else Vector2.DOWN)*clearance
				var key: String=str(site.id)
				for other: Vector2 in occupied.get(key,[]):
					if point.distance_to(other)<1.5:point=other+(point-other).normalized()*1.5
				if not occupied.has(key):occupied[key]=[]
				occupied[key].append(point);x=point.x;z=point.y
			heading=phase+PI*.5 if patrol else member*2.4+PI
			if site.phase=="attack":
				clip="throw" if site.kind=="orc" and site.members[member].get("role","")=="stone_thrower" else "attack"
			elif site.phase=="alert":clip="rumble" if site.kind=="troll" else "alert"
			elif patrol:clip="prowl" if site.kind=="goblin" else "walk"
			elif site.kind in ["dragon","stone_golem"]:clip="sleep"
			elif site.kind in ["wolf","unicorn","griffin","bog_beast"] and fposmod(visual_time+member*2.1,10.0)>6.0:clip="forage"
		var ground:=Terrain.visual_rendered_height(record.heights,record.visual,x,z)
		if not model.has_meta("motion_started"):
			model.position=Vector3(x,maxf(0,ground)+altitude,z);model.rotation.y=heading
			model.set_meta("motion_started",true)
		elif not stopped:
			var weight:=1.0-exp(-delta*9.0)
			var point:=Vector2(model.position.x,model.position.z).lerp(Vector2(x,z),weight)
			ground=Terrain.visual_rendered_height(record.heights,record.visual,point.x,point.y)
			var current_altitude:=float(model.get_meta("flight_altitude",altitude))
			altitude=lerpf(current_altitude,altitude,weight)
			model.position=Vector3(point.x,maxf(0,ground)+altitude,point.y)
			model.rotation.y=lerp_angle(model.rotation.y,heading,weight)
		if not stopped:model.set_meta("flight_altitude",altitude)
		var rate:=beast_rate if beast_rate>0.0 else 0.72 if clip=="sleep" or clip=="glide" else 1.14 if clip=="prowl" or clip=="run" else 1.0
		set_clip(model,clip,stopped,rate)
		var breath:=model.get_node_or_null("DragonBreath")
		if breath:
			var player: AnimationPlayer=model.get_meta("player",null)
			var phase:=player.current_animation_position/maxf(player.current_animation_length,0.01) if player else 0.0
			breath.emitting=(context.raid or roaring) and clip=="breath" and phase>=0.28 and phase<=0.76 and not stopped

## Koletise saak (jänes või kits): ainult vaates, mängu ulukivarusid see ei mõjuta. Saakloom sööb
## rohtu, põgeneb, ripub kütiga lennates küünistes ("carried") ja lebab söömise ajal maas ("carcass").
const Beasts=preload("res://scripts/beasts.gd")
const CARRY_DROP:={"hare":0.55,"goat":1.7}
func show_prey(record: Dictionary,key: String,origin: Vector2,prey: Dictionary,stopped: bool,hunter: Node3D=null) -> void:
	if not record.has("prey"):record.prey={}
	var kept: Variant=record.prey.get(key)
	if not bool(prey.visible):
		if is_instance_valid(kept):(kept as Node3D).hide()
		return
	var parent: Node3D=record.node.get_ref()
	if parent==null:return
	var kind:=str(prey.get("kind","hare"))
	var animal: Node3D
	if is_instance_valid(kept) and str((kept as Node3D).get_meta("prey_kind",""))==kind:animal=kept
	else:
		if is_instance_valid(kept):(kept as Node3D).queue_free()
		animal=Beasts.make("hare" if kind=="hare" else "goat",key.hash()%97)
		animal.set_meta("prey_kind",kind);parent.add_child(animal);record.prey[key]=animal
		animal.set_meta("motion_started",false)
	prey_seen[animal.get_instance_id()]=true
	var state:=str(prey.get("state","run" if bool(prey.get("run",false)) else "graze"))
	var spot: Vector2=prey.at
	var at:=origin+spot
	var goal:=Vector3(at.x,maxf(0,Terrain.visual_rendered_height(record.heights,record.visual,at.x,at.y)),at.y)
	if state=="carried" and is_instance_valid(hunter):
		goal=hunter.position-Vector3(0,float(CARRY_DROP.get(kind,1.0)),0)
	var look: Vector2=prey.get("dir",Vector2.ZERO)
	if not animal.visible or not bool(animal.get_meta("motion_started",false)) or state=="carried":
		animal.position=goal;animal.set_meta("motion_started",true)
	elif not stopped:
		animal.position=animal.position.lerp(goal,0.35)
	if state=="carried" and is_instance_valid(hunter):animal.rotation.y=hunter.rotation.y
	elif look!=Vector2.ZERO:animal.rotation.y=lerp_angle(animal.rotation.y,atan2(look.x,look.y),0.3)
	animal.show()
	if stopped:return
	AnimalMotion.pose(animal,"run" if state in ["run","carried"] else "death" if state=="carcass" else "graze",visual_time,float(key.hash()%97))

func hide_stale_prey() -> void:
	for record: Dictionary in detail_tiles:
		for key: String in record.get("prey",{}).keys():
			var hare: Variant=record.prey[key]
			if not is_instance_valid(hare):record.prey.erase(key);continue
			if not prey_seen.has((hare as Node3D).get_instance_id()):(hare as Node3D).hide()
