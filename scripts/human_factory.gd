extends RefCounted
## Inimeste loomine: keha (mees, naine, poiss, tüdruk), ajastu riided ja tööriist.
##
## Andmed: data/human_outfits.json.
## Keha:   res://assets/people/bodies/<keha>.glb (MPFB2 eksport, meetrites).
## Riie:   res://assets/people/clothes/<ese>/<keha>.glb (sama luustikuga nahastatud võrk).
## Kui keha faili veel pole, tagastatakse senine human_far.glb, et mäng töötaks edasi.
##
## Keha võrgud nimega body_<tsoon> (nt body_torso, body_thighs) peidetakse,
## kui mõni selga pandud riie katab seda tsooni.

const PERIOD_ATTIRE=preload("res://data/period_attire.json")
const Rig=preload("res://scripts/human_rig.gd")
const Equipment=preload("res://scripts/human_equipment.gd")
const Clips=preload("res://scripts/human_clips.gd")
## HumanCreatori inimesed (Quaterniuse keha + ise tehtud ajastu riided). Kui failid on olemas, kasutatakse neid
## MPFB2 kehade asemel; vt scripts/hc_body.gd.
const HC=preload("res://scripts/hc_body.gd")
const Crew=preload("res://scripts/vehicle_crew.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const FALLBACK=preload("res://assets/people/human_far.glb")
const DATA_PATH:="res://data/human_outfits.json"
## Mängu kutsujad skaleerivad inimese 1,66-ga (vana mudel on umbes 1 ühik pikk).
const CALLER_SCALE:=1.66
const CHILD_FALLBACK_SCALE:=0.69

static var data: Dictionary={}
static var scenes: Dictionary={}
static var tinted: Dictionary={}

static func config() -> Dictionary:
	if data.is_empty():
		var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
		data=parsed if parsed is Dictionary else {"bodies":{},"items":{},"eras":[]}
	return data

static func packed(path: String) -> PackedScene:
	if path.is_empty():return null
	if not scenes.has(path):scenes[path]=load(path) if ResourceLoader.exists(path) else null
	return scenes[path]

static func stable_hash(text: String) -> int:
	return absi(hash(text))

## Valib keha töötaja võtme järgi püsivalt (sama töötaja on alati sama inimene).
static func pick_body(key: String,kind:="",child:=false) -> String:
	var female:=stable_hash(key)%2==1
	if kind in ["market_woman"]:female=true
	if child:return "girl" if female else "boy"
	return "woman" if female else "man"

## Kas mudel on uus riietatav inimene (mitte vana varumudel).
static func is_real(model: Node) -> bool:
	return model!=null and model.has_meta("human_real")

## Kutsuja skaala kordaja: vanal mudelil tehakse laps väiksemaks, päris lapse kehal mitte.
static func size_factor(model: Node) -> float:
	if model!=null and not is_real(model) and model.has_meta("human_child"):return CHILD_FALLBACK_SCALE
	return 1.0

static func create(body: String,era:=0,job:="",seed:=0,team:=-1,unit:="",issue:="standard",grade:="standard",kit: Dictionary={},town: Variant=null) -> Node3D:
	if HC.enabled():
		var made:=create_hc(body,era,job,seed,team,unit,issue,grade,kit,town)
		if made!=null:return made
	var cfg: Dictionary=config().get("bodies",{}).get(body,{})
	var scene:=packed(str(cfg.get("scene","")))
	var root: Node3D=null
	if scene!=null:
		root=Node3D.new();root.name="Human"
		var model: Node3D=scene.instantiate();model.name="Body"
		model.scale=Vector3.ONE*(float(cfg.get("scale",1.0))/CALLER_SCALE);root.add_child(model)
		var rig: Variant=Rig.build(Rig.find_skeleton(model),root,cfg.get("bones",{}))
		if rig==null:
			push_warning("HumanFactory: keha '%s' luustik ei sobi, kasutan vana mudelit" % body)
			root.free();root=null
		else:
			root.set_meta("human_real",true)
			root.set_meta("human_zones",collect_zones(model))
			tint_skin(model,seed)
			if unit=="":
				var player:=Clips.attach(model,body)
				if player!=null:root.set_meta("human_player",player)
	if root==null:
		root=FALLBACK.instantiate()
		preload("res://scripts/character_paint.gd").paint_marker(root)
	root.set_meta("human_body",body);root.set_meta("human_seed",seed)
	if team>=0:root.set_meta("human_team",team)
	if unit!="" and is_real(root):root.set_meta("human_unit",unit)
	if bool(cfg.get("child",body in ["boy","girl"])):root.set_meta("human_child",true)
	dress(root,era,job)
	return root

## Pin residents to the settlement that supplies their clothing. A neighbouring
## detail tile can load or redress its people in a different order.
static func resident(body: String,era: int,job: String,seed: int,town: Dictionary) -> Node3D:
	return create(body,era,job,seed,-1,"","standard","standard",{},town)

## HumanCreatori inimene: sama sõlmepuu nagu MPFB2 kehal (Human -> Body -> Armature/Skeleton3D).
## A person in uniform outside a battle (hero, watchman) moves by the people's own movements.
static func own_clips(figure: Node3D) -> void:
	if not is_real(figure) or figure.has_meta("human_player"):return
	var player:=Clips.attach(figure.get_node("Body"),"man")
	if player!=null:figure.set_meta("human_player",player)

static func create_hc(body: String,era: int,job: String,seed: int,team: int,unit: String,issue: String,grade: String,kit: Dictionary,town: Variant) -> Node3D:
	var model:=HC.build(body,seed,CALLER_SCALE,unit!="")
	if model==null:return null
	var root:=Node3D.new();root.name="Human";root.add_child(model)
	var rig: Variant=Rig.build(Rig.find_skeleton(model),root,{})
	if rig==null:
		root.free();return null
	root.set_meta("human_real",true);root.set_meta("human_hc",true);root.set_meta("human_zones",{})
	if unit=="":
		root.add_to_group(&"dressed_residents")
		var player:=Clips.attach(model,body)
		if player!=null:root.set_meta("human_player",player)
	root.set_meta("human_body",body);root.set_meta("human_seed",seed)
	if team>=0:root.set_meta("human_team",team)
	if unit!="":
		root.set_meta("human_unit",unit);root.set_meta("human_issue",issue);root.set_meta("human_grade",grade)
		if not kit.is_empty():root.set_meta("human_kit",kit)
	if town is Dictionary:root.set_meta("wardrobe_town",town)
	if HC.is_child(body):root.set_meta("human_child",true)
	dress(root,era,job)
	return root

## Nahatooni väike erinevus inimeste vahel (heledam/tumedam, roosakam/kollakam).
const SKIN_SHADES:=[Color(1,1,1),Color(0.93,0.9,0.87),Color(1.04,1.01,0.98),Color(0.86,0.8,0.74),Color(0.98,0.95,0.96),Color(0.78,0.7,0.62)]
static func tint_skin(model: Node,seed: int) -> void:
	var shade: Color=SKIN_SHADES[stable_hash("%d:skin" % seed)%SKIN_SHADES.size()]
	if shade==Color(1,1,1):return
	for node in all_children(model):
		if not node is MeshInstance3D or node.mesh==null:continue
		var mesh: MeshInstance3D=node
		for s in mesh.mesh.get_surface_count():
			var material: Material=mesh.get_active_material(s)
			if not material is BaseMaterial3D or not str(material.resource_name).begins_with("skin"):continue
			var key:="skin:%d:%s" % [material.get_instance_id(),shade.to_html(false)]
			if not tinted.has(key):
				var copy: BaseMaterial3D=material.duplicate();copy.albedo_color=copy.albedo_color*shade;tinted[key]=copy
			mesh.set_surface_override_material(s,tinted[key])

static func collect_zones(model: Node) -> Dictionary:
	var zones: Dictionary={}
	for node in all_children(model):
		if node is MeshInstance3D and str(node.name).begins_with("body_"):
			var zone:=str(node.name).substr(5).to_lower()
			var parts:=zone.split("_")
			if parts.size()>1 and parts[-1].is_valid_int():zone="_".join(parts.slice(0,-1))
			if not zones.has(zone):zones[zone]=[]
			zones[zone].append(node)
	return zones

static func all_children(node: Node) -> Array:
	var out: Array=[]
	for child in node.get_children():
		out.append(child);out.append_array(all_children(child))
	return out

## Riidekomplekt: ese iga koha (slot) kohta. Ajastul on 5 riietust mehele ja 5 naisele,
## 5 soengut ja habemete valik; valik tehakse inimese seemne järgi püsivalt.
static func outfit_items(body: String,era: int,job:="",seed:=0) -> Array:
	var cfg:=config();var items: Dictionary=cfg.get("items",{})
	var eras: Array=cfg.get("eras",[])
	if eras.is_empty():return []
	var e: Dictionary=eras[clampi(era,0,eras.size()-1)]
	var b: Dictionary=cfg.get("bodies",{}).get(body,{})
	var adult: String=str(b.get("outfit",body))
	var own: Dictionary=e.get(body,{}) if e.get(body) is Dictionary else {}
	var slots: Dictionary={}
	var outfits: Array=e.get(adult,[]) if e.get(adult) is Array else []
	if not outfits.is_empty():
		var outfit: Dictionary=outfits[stable_hash("%d:outfit" % seed)%outfits.size()]
		for id in outfit.get("items",[]):
			if items.has(id):slots[str(items[id].slot)]=id
	var revised: Array=PERIOD_ATTIRE.data.civil.get(str(era),{}).get(adult,[])
	if PERIOD_ATTIRE.data.jobs.has(str(era)+":"+job):
		revised=PERIOD_ATTIRE.data.get("work_base",{}).get(str(era),{}).get(adult,revised)
	if not revised.is_empty():
		slots.clear()
		for id in revised[stable_hash("%d:outfit" % seed)%revised.size()]:
			if items.has(id):slots[str(items[id].slot)]=id
	var jobs: Dictionary=e.get("jobs",{})
	if jobs.has(job):
		for id in jobs[job].get("all",[])+jobs[job].get(adult,[]):
			if items.has(id):slots[str(items[id].slot)]=id
	var workwear: Array=PERIOD_ATTIRE.data.jobs.get(str(era)+":"+job,[])
	for id in workwear:
		if items.has(id):slots[str(items[id].slot)]=id
	for slot in own.get("drop",[]):slots.erase(slot)
	add_hair(slots,e,adult,body,seed)
	return slots.values()

static func add_hair(slots: Dictionary,e: Dictionary,adult: String,body: String,seed: int) -> void:
	var items: Dictionary=config().get("items",{})
	var hair: Array=e.get("hair",{}).get(adult,[])
	if not hair.is_empty():
		var id: String=str(hair[stable_hash("%d:hair" % seed)%hair.size()])
		if items.has(id):slots["hair"]=id
	if body=="man":
		var beards: Array=e.get("beards",[])
		if not beards.is_empty():
			var id: String=str(beards[stable_hash("%d:beard" % seed)%beards.size()])
			if items.has(id):slots["beard"]=id

## Väeliigi varustus (data/human_outfits.json "units") + selle ajastu soeng ja vahel habe.
static func unit_items(kind: String,seed:=0) -> Array:
	var cfg:=config();var items: Dictionary=cfg.get("items",{})
	var unit: Dictionary=cfg.get("units",{}).get(kind,{})
	var slots: Dictionary={}
	for id in PERIOD_ATTIRE.data.units.get(kind,unit.get("items",[])):
		if items.has(id):slots[str(items[id].slot)]=id
	var eras: Array=cfg.get("eras",[])
	if not eras.is_empty():add_hair(slots,eras[clampi(int(unit.get("era",0)),0,eras.size()-1)],"man","man",seed)
	return slots.values()

static func hair_color(seed: int) -> Color:
	var colors: Array=config().get("hair_colors",["5a4030"])
	return Color(str(colors[stable_hash("%d:haircolor" % seed)%colors.size()]))

static func team_color(team: int) -> Color:

	return preload("res://scripts/match_setup.gd").tint(team)

## Paneb riided selga. Kutsu uuesti ajastu või ameti vahetudes.
static func dress(root: Node3D,era: int,job:="") -> void:
	root.set_meta("human_era",era);root.set_meta("human_job",job)
	if not is_real(root):return
	if root.has_meta("human_hc"):
		var model: Node3D=root.get_node("Body")
		HC.groom(model,era,root.get_meta("human_kit",{}).get("attire",{}) if root.has_meta("human_unit") else {})
		if root.has_meta("human_unit"):
			var kind:=str(root.get_meta("human_unit"))
			var team:=int(root.get_meta("human_team",-1))
			var issue:=str(root.get_meta("human_issue","standard"))
			var grade:=str(root.get_meta("human_grade","standard"))
			var kit: Dictionary=root.get_meta("human_kit",{})
			# The explorer travels in the everyday outfit of the realm's era.
			if kind=="scout" and era>0 and Tailor.Attire.on(era):
				var walk:=Tailor.standard(era,"male");walk.pieces.merge(Tailor.villager_design({"sex":"male","pick":7+team},era,7).pieces,true);Tailor.apply(model,walk)
			elif kind=="scout" and era>0:HC.dress(model,HC.scout_outfit(era),false,team)
			elif Tailor.Wardrobe.BOOK.data.army.has(kind):
				Tailor.data()
				Tailor.apply(model,Tailor.Wardrobe.military(kind,era,team_color(maxi(0,team)),issue,grade,kit))
			else:HC.dress(model,HC.scout_outfit(era) if kind=="scout" else str(HC.UNIT_OUTFITS.get(kind,"")),false,team)
		else:
			var app: Dictionary=model.get_meta("hc_app")
			if Tailor.has_era(era,str(app.sex)):Tailor.apply(model,Tailor.villager_design(app,era,int(root.get_meta("human_seed",0)),job,root.get_meta("wardrobe_town") if root.has_meta("wardrobe_town") else null,str(root.get_meta("means",""))))
			else:HC.dress(model,HC.era_outfit(app,era))
		return
	var skeleton:=Rig.find_skeleton(root)
	for node in root.get_meta("human_garments",[]):
		if is_instance_valid(node):
			if node.get_parent()!=null:node.get_parent().remove_child(node)
			node.queue_free()
	var body: String=str(root.get_meta("human_body"));var seed: int=int(root.get_meta("human_seed",0))
	var items: Dictionary=config().get("items",{})
	var ids: Array=root.get_meta("human_items") if root.has_meta("human_items") else unit_items(str(root.get_meta("human_unit")),seed) if root.has_meta("human_unit") else outfit_items(body,era,job,seed)
	var team: int=int(root.get_meta("human_team",-1))
	var hide_hair:=false
	for id in ids:
		if bool(items[id].get("hides_hair",false)):hide_hair=true
	var hidden: Dictionary={};var garments: Array=[]
	for id in ids:
		var item: Dictionary=items[id]
		if hide_hair and str(item.slot)=="hair":continue
		var palette: Array=PERIOD_ATTIRE.data.tints.get(str(era)+":"+str(id),[])
		if not palette.is_empty():
			item=item.duplicate()
			item["tints"]=palette
		var woven: bool=id in PERIOD_ATTIRE.data.get("woven",{}).get(str(era),[])
		var meshes:=attach_garment(skeleton,str(id),body,item,seed,team,woven)
		if meshes.is_empty():continue
		garments.append_array(meshes)
		for zone in item.get("hides",[]):hidden[zone]=true
	var zones: Dictionary=root.get_meta("human_zones",{})
	for zone in zones:
		for mesh in zones[zone]:
			if is_instance_valid(mesh):mesh.visible=not hidden.has(zone)
	root.set_meta("human_garments",garments);root.set_meta("human_outfit",ids)

static func attach_garment(skeleton: Skeleton3D,id: String,body: String,item: Dictionary,seed: int,team:=-1,woven:=false) -> Array:
	var scene:=packed("res://assets/people/clothes/%s/%s.glb" % [id,body])
	if scene==null or skeleton==null:return []
	var instance: Node=scene.instantiate();var meshes: Array=[]
	for node in all_children(instance):
		if node is MeshInstance3D and node.skin!=null:meshes.append(node)
	for mesh in meshes:
		mesh.get_parent().remove_child(mesh);mesh.owner=null
		skeleton.add_child(mesh);mesh.transform=Transform3D.IDENTITY;mesh.skeleton=NodePath("..")
		tint(mesh,item,seed,id,team,woven)
	instance.free()
	if meshes.is_empty():push_warning("HumanFactory: '%s' failis pole nahastatud võrku" % id)
	return meshes

static func tint(mesh: MeshInstance3D,item: Dictionary,seed: int,id: String,team:=-1,woven:=false) -> void:
	if mesh.mesh==null:return
	var tints: Array=item.get("tints",[])
	var color:=Color(str(tints[stable_hash("%d:%s:tint" % [seed,id])%tints.size()])) if not tints.is_empty() else Color.WHITE
	if bool(item.get("hair_color",false)):color=hair_color(seed);tints=[color]
	elif bool(item.get("team",false)):color=team_color(team).darkened(0.18) if team>=0 else Color("8a7a62");tints=[color]   # kangas: tumedam kui UI värv
	for s in mesh.mesh.get_surface_count():
		var material:=mesh.get_active_material(s)
		if not material is BaseMaterial3D:continue
		# Riiete tipuvärvides on varjud (voldid, kaenlaalused, äärte mustus).
		var shaded: bool=(mesh.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR)!=0
		if tints.is_empty() and not shaded and not woven:continue
		var key:="%d:%s:%s:%s" % [material.get_instance_id(),color.to_html(false),shaded,woven]
		if not tinted.has(key):
			var copy: BaseMaterial3D=material.duplicate();copy.albedo_color=copy.albedo_color*color
			copy.vertex_color_use_as_albedo=shaded
			if woven and copy.albedo_texture==null:
				copy.albedo_texture=preload("res://assets/bronze_home/linen.webp")
				copy.heightmap_texture=preload("res://assets/bronze_home/linen_height.png")
				copy.heightmap_enabled=true
				copy.heightmap_scale=0.35
				copy.normal_texture=preload("res://assets/bronze_home/linen_normal.png")
				copy.normal_enabled=true
				copy.normal_scale=0.38
				copy.uv1_scale=Vector3(1.5,1.5,1.0)
				copy.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				copy.roughness=0.98
			tinted[key]=copy
		mesh.set_surface_override_material(s,tinted[key])

## Use a workshop's actual job identifier. A tool introduced in an earlier
## period stays in service until a successor for that trade becomes available.
const TOOL_TRADES:={
	"armor_workshop":"smith","master_workshop":"smith","engineworks":"steelworks",
	"smelter":"bronze_foundry","gem_mine":"mine","coal":"mine","nitrate":"mine",
	"coppermine":"mine","tinmine":"mine","quarry":"mine","forester":"lumber",
	"cartwright":"builder","vegetable_garden":"farm","flax_farm":"farm",
}
static func tool_name(kind: String,era: int) -> String:
	if kind in ["tailor","weaver","silk_weaver"]:
		if kind!="tailor":return "tailor_spindle"
		return ["tailor_flake","tailor_bronze_edge","tailor_spring_shears","tailor_spring_shears","tailor_shears","tailor_shears","tailor_shears"][clampi(era,0,6)]
	if era<=0:return ""
	var eras: Array=config().get("eras",[])
	var trade: String=TOOL_TRADES.get(kind,kind)
	for age in range(mini(era,eras.size()-1),0,-1):
		var tools: Dictionary=eras[age].get("tools",{})
		if tools.has(kind):return tools[kind]
		if tools.has(trade):return tools[trade]
	return ""

## Paneb ametile ja ajastule vastava tööriista kätte ning jätab selle meeles (meta "job_tool").
static func equip_job(model: Node3D,kind: String,era: int) -> Node3D:
	if model.has_meta("job_tool"):
		detach(model.get_meta("job_tool"));model.remove_meta("job_tool")
	var name:=tool_name(kind,era)
	var tool: Node3D=Equipment.attach(model,"hand_R",name) if not name.is_empty() else null
	if era==0 and tool==null:tool=Equipment.job(model,kind)
	if era>0:
		if tool==null and model.has_meta("human_hc"):
			# Shared grip for jobs without a dedicated period tool.
			tool=Equipment.job(model,kind)
			if tool!=null:Equipment.metal_head(tool,era)
	if tool!=null:model.set_meta("job_tool",tool)
	model.set_meta("job_kind",kind);model.set_meta("job_tool_era",era)
	return tool

static func detach(prop: Variant) -> void:
	if not is_instance_valid(prop):return
	var node: Node=prop
	while node.get_parent()!=null and not node is BoneAttachment3D:node=node.get_parent()
	if node is BoneAttachment3D:
		node.get_parent().remove_child(node);node.queue_free()
	else:prop.queue_free()

## Kas tööriist sobib praegusesse ajastusse (vana loogika: ainult kiviajal).
static func tool_visible(model: Node,era: int) -> bool:
	if not model.has_meta("job_tool_era"):return era==0
	return int(model.get_meta("job_tool_era"))==era

## Kutsu igal kaadril: vahetab riided ja tööriista ainult siis, kui ajastu muutus.
static func set_era(model: Node3D,era: int) -> void:
	if int(model.get_meta("human_era",-1))==era:return
	dress(model,era,str(model.get_meta("human_job","")))
	if model.has_meta("job_kind"):equip_job(model,str(model.get_meta("job_kind")),era)

# ---------------------------------------------------------------- sõdurid
## Lähemal kui see kaugus näidatakse uut inimest, kaugemal sõduri vana keha (jõudlus).
const SOLDIER_DETAIL_DISTANCE:=60.0
const SOLDIER_BONES:={"hips":"body","spine":"body","chest":"chest","neck":"chest","head":"head","upperArm_L":"upperArm_L","forearm_L":"forearm_L","hand_L":"hand_L",
	"upperArm_R":"upperArm_R","forearm_R":"forearm_R","hand_R":"hand_R","thigh_L":"thigh_L","shin_L":"shin_L","foot_L":"shin_L","thigh_R":"thigh_R","shin_R":"shin_R","foot_R":"shin_R"}
const SOLDIER_STAND_HEIGHT:=0.96

## Riietab jagatud sõdurimudeli (assets/soldiers/split): lisab väeliigi riietes inimese, kes järgib
## sõduri luustikku ja animatsioone. Relvad, kilbid ja hobune jäävad sõdurimudelist.
static func dress_soldier(model: Node3D,kind: String,team: int,seed: int,model_scale:=1.0,issue: String="standard",grade: String="standard",kit: Dictionary={},era_override:=-1) -> bool:
	if Crew.DRESS.has(kind):
		if not HC.enabled():return false
	elif not config().get("units",{}).has(kind):return false
	elif HC.enabled() and not HC.UNIT_OUTFITS.has(kind) and not Tailor.Wardrobe.BOOK.data.army.has(kind):return false
	if Crew.LAYOUT.has(kind) and HC.enabled():
		var dress_crew:=func(index: int) -> Node3D:
			var like:=str(Crew.DRESS.get(kind,kind));var age:=int(config().units[like].era)
			var actor:=create("man",age,"",seed+index*47,team)
			actor.set_meta("human_unit",like);actor.set_meta("human_issue",issue);actor.set_meta("human_grade",grade)
			if not kit.is_empty():actor.set_meta("human_kit",kit)
			dress(actor,age)
			return actor
		return Crew.mount(model,kind,dress_crew,SOLDIER_DETAIL_DISTANCE,team)
	var source:=Rig.find_skeleton(model)
	if source==null:return false
	var old_bodies: Array=[]
	var old_body: Node=model.find_child("SoldierBody",true,false)
	if old_body!=null:old_bodies.append(old_body)
	elif source.find_bone("hips")>=0:
		## Vana human_far (nt maakuulaja): kogu mudel on keha, varustust pole.
		for node in all_children(source):
			if node is MeshInstance3D:old_bodies.append(node)
	if old_bodies.is_empty():return false
	var human:=create("man",era_override if era_override>=0 else int(config().units[kind].era),"",seed,team,kind,issue,grade,kit)
	if not is_real(human):
		human.free();return false
	human.name="SoldierHuman";human.scale=Vector3.ONE*(CALLER_SCALE/maxf(model_scale,0.001))
	model.add_child(human)
	if human.has_meta("human_hc") and not kind in MOUNTED:fit_soldier_height(model,source,human)
	for node in all_children(human):
		# Heritage pieces already hand over to their light copies nearer than this.
		if node is GeometryInstance3D and node.visibility_range_end<=0.:node.visibility_range_end=SOLDIER_DETAIL_DISTANCE;node.visibility_range_end_margin=3.0
	for body in old_bodies:
		if body is GeometryInstance3D:body.visibility_range_begin=SOLDIER_DETAIL_DISTANCE;body.visibility_range_begin_margin=3.0
	var old_rig:=source.find_bone("hips")>=0
	var map: Dictionary={}
	for canon in Rig.CANONICAL:map[canon]=source.find_bone(canon if old_rig else str(SOLDIER_BONES[canon]))
	model.set_meta("soldier_human",human);model.set_meta("soldier_source",source);model.set_meta("soldier_map",map)
	model.set_meta("soldier_rig",Rig.of(Rig.find_skeleton(human)));model.set_meta("soldier_old_rig",old_rig)
	model.set_meta("soldier_hips",source.find_bone("hips" if old_rig else "body"))
	model.set_meta("soldier_kind",kind)
	if not kind in MOUNTED:
		# jalad liigutusteegist (sammud, labajalad); ülakeha ja relvad sõduri enda liigutusest
		var player:=Clips.attach(human.get_node("Body"),"man")
		if player!=null:model.set_meta("soldier_player",player);model.set_meta("soldier_motion",load("res://scripts/human_motion.gd").new())
	follow_soldier(model)
	return true

## HumanCreatori keha: õlgade kõrgus sõduri luustiku järgi (käed jõuavad relvani).
static func fit_soldier_height(model: Node3D,source: Skeleton3D,human: Node3D) -> void:
	var target:=Rig.find_skeleton(human)
	var sb:=-1
	for n in ["upperArm_R","upperarm_r","upperArm_L"]:
		sb=source.find_bone(n)
		if sb>=0:break
	var tb:=target.find_bone("upperarm_r")
	if sb<0 or tb<0:return
	var ys:=(relative(source,model)*source.get_bone_global_rest(sb).origin).y
	var yt:=(relative(target,model)*target.get_bone_global_rest(tb).origin).y
	if ys>0.01 and yt>0.01:human.scale*=clampf(ys/yt,0.85,1.15)

static func relative(node: Node,top: Node) -> Transform3D:
	var t:=Transform3D.IDENTITY
	while node!=null and node!=top:
		if node is Node3D:t=(node as Node3D).transform*t
		node=node.get_parent()
	return t

const MOUNTED:=["bronze_cavalry","cavalry","knight","heavy_cavalry","cuirassier","dragoon","chariot"]
const LEG_BONES:=["thigh_L","shin_L","foot_L","thigh_R","shin_R","foot_R"]
## Luud, mille liigutusteegi poos lähtestatakse, sest sõduri ülakeha arvutus eeldab nende puhkeasendit.
const SOLDIER_REST_BONES:=["spine_02","clavicle_l","clavicle_r"]

## Sõduri seis (battle_view: idle/walk/run/attack/hit/death/brace/shield_wall) -> liigutusteegi klipp jalgadele.
## Ülakeha ja relvad tulevad sõduri enda liigutusest. Tühi vastus: kogu keha (ka jalad) järgib
## sõduri enda liigutust (surm, kükis kilbimüür ja odasein, relvaliigutused "combat"), et keha ja relv
## kukuksid, laskuksid ja lööksid koos.
const SOLDIER_FULL_BODY:=["death","brace","shield_wall","dismounted","dismounted_attack","combat"]
static func soldier_clip(kind: String,state: String,seed: int) -> String:
	if state in SOLDIER_FULL_BODY:return ""
	if state in ["walk"]:return "walk"
	if state=="march":return "walk_formal"   # teel liikuv vägi marsib rivis
	if state in ["run"]:return "jog"
	if state.begins_with("attack") or state=="hit":return "sword_idle"
	return "idle"

## Kannab sõduri luustiku hetkeasendi inimesele. Kutsu igal kaadril lähedal olevatele sõduritele.
## dt: mänguaja samm liigutusteegi klipi jaoks (0 pausi ajal).
static func follow_soldier(model: Node3D,dt:=0.0,metres: float=-1.0) -> void:
	if model.has_meta("crew_people"):
		Crew.animate(model,dt,metres);return
	if follow_weapon_clip(model,dt,metres):return
	var source: Skeleton3D=model.get_meta("soldier_source")
	var rig: Variant=model.get_meta("soldier_rig")
	if not is_instance_valid(source) or rig==null:return
	var player: Variant=model.get_meta("soldier_player") if model.has_meta("soldier_player") else null
	var has_player:=is_instance_valid(player)
	var clip:=soldier_clip(str(model.get_meta("soldier_kind","")),str(model.get_meta("soldier_anim","idle")),stable_hash(str(model.get_instance_id())))
	if clip.is_empty():has_player=false   # kogu keha sõduri enda liigutusest
	if has_player:
		if not player.has_animation(clip):clip="walk" if clip.begins_with("walk") else "idle"
		if player.current_animation!=clip:
			var first:=str(player.current_animation)==""
			player.play(clip,0.0 if first else 0.2)
			if first:player.seek(fposmod(float(stable_hash(str(model.get_instance_id()))%100)*0.037,player.current_animation_length),true)
		var stride:=Clips.stride(clip)*0.95
		# askelpikkus kiiruse järgi (jalad ei libise); paigal seistes aeg mänguajast
		player.advance(metres*player.current_animation_length/stride if metres>=0 and clip in ["walk","jog","walk_formal"] else dt)
		# relvi pole (nt maakuulaja): kogu keha liigutusteegist; uue relvaga (weapon_arsenal) sõdur järgib luustikku
		if model.find_child("SoldierGear",true,false)==null and not model.has_meta("arsenal"):return
		var sk: Skeleton3D=rig.skeleton
		for name in SOLDIER_REST_BONES:
			var b:=sk.find_bone(name)
			if b>=0:sk.set_bone_pose_rotation(b,sk.get_bone_rest(b).basis.get_rotation_quaternion())
	var map: Dictionary=model.get_meta("soldier_map")
	var delta: Dictionary={}
	for canon in map:
		var i: int=map[canon]
		delta[canon]=source.get_bone_global_pose(i).basis.get_rotation_quaternion() if i>=0 else Quaternion.IDENTITY
	var hi: int=model.get_meta("soldier_hips")
	var p:=source.get_bone_global_pose(hi).origin if hi>=0 else Vector3.ZERO
	var offset:=(p-Vector3(0,Rig.REFERENCE_HIP_HEIGHT,0)) if bool(model.get_meta("soldier_old_rig")) else (p-Vector3(0,SOLDIER_STAND_HEIGHT,0))*(Rig.REFERENCE_HIP_HEIGHT/SOLDIER_STAND_HEIGHT)
	rig.apply_global(delta,offset,LEG_BONES if has_player else [])
	if model.has_meta("arsenal_near") and not model.has_meta("arsenal_dropped"):
		# The weapon sits in the person's closed fist; the fist turns so that it points where the figure's does.
		var arsenal:=weapons();var id: String=arsenal.current(model)
		var aimed: bool=arsenal.family(id) in arsenal.AIMED
		for hand in ["hand_R","hand_L"]:
			if hand=="hand_L" and arsenal.hand_of(id,"")!="L":continue
			rig.close_fist(hand,delta[hand],aimed)

static var weapon_book: GDScript
static func weapons() -> GDScript:
	if weapon_book==null:weapon_book=load("res://scripts/weapon_arsenal.gd")
	return weapon_book

## An armed soldier on foot moves as a person of his own: the same blow, parry, step or stance as his
## simple figure (combat_moves.gd), from the people's library and in time with it. The rest of
## follow_soldier only serves riders and figures without such a movement.
static func follow_weapon_clip(model: Node3D,dt: float,metres: float) -> bool:
	if not model.has_meta("arsenal_near") or not model.has_meta("soldier_player"):return false
	var player: Variant=model.get_meta("soldier_player")
	if not is_instance_valid(player):return false
	var arsenal:=weapons();var family: String=arsenal.family(arsenal.current(model))
	var state:=str(model.get_meta("soldier_anim","idle"));var fallen:=state=="death"
	var clip:="";var at:=-1.0;var pace:=false
	if state=="combat":
		var figure: Variant=model.get_meta("arsenal_player") if model.has_meta("arsenal_player") else null
		if not is_instance_valid(figure):return false
		var name:=str(figure.current_animation) if str(figure.current_animation)!="" else str(figure.assigned_animation)
		if not name.begins_with("arms/"):return false
		clip="w_"+name.trim_prefix("arms/");at=figure.current_animation_position if str(figure.current_animation)!="" else 0.0
	elif model.has_meta("arsenal_dropped") and not fallen:clip={"walk":"walk_hurt","march":"walk","run":"panic"}.get(state,"idle");pace=state in ["walk","march","run"]
	elif state in ["walk","march"]:clip="w_%s_carry"%family;pace=true
	elif state=="run":clip="w_%s_run"%family;pace=true
	elif state=="hit":clip="w_%s_hit"%family
	elif state in ["brace","shield_wall"]:clip="w_%s_hold_%s"%[family,"brace" if state=="brace" else "wall"]
	elif state.begins_with("attack"):clip="w_%s_ready"%family
	elif fallen and not bool(model.get_meta("soldier_old_rig",false)):clip="death"
	elif state in ["idle","cheer"]:clip="w_%s_stand"%family
	else:return false
	if not player.has_animation(clip):
		if state in ["brace","shield_wall"]:clip="w_%s_ready"%family
		if not player.has_animation(clip):return false
	if str(player.assigned_animation)!=clip:
		var first:=str(player.assigned_animation)==""
		player.play(clip,0.0 if first or dt<=0.0 else 0.09 if clip.contains("_attack_") or clip.contains("_guard_") or clip.contains("_power_") else 0.22)
		if at>=0.0:player.seek(at,true)
		elif player.get_animation(clip).loop_mode!=Animation.LOOP_NONE:
			player.seek(fposmod(float(stable_hash(str(model.get_instance_id()))%100)*0.037,player.current_animation_length),true)
	if str(player.current_animation)=="":return true   # a finished fall stays as it lies
	if at>=0.0:
		var gap:=at-float(player.current_animation_position)
		if player.get_animation(clip).loop_mode!=Animation.LOOP_NONE:gap=wrapf(gap,-player.current_animation_length*0.5,player.current_animation_length*0.5)
		# The step also carries the change from the previous movement forward; a slow frame then only needs setting right.
		player.advance(gap if gap>0.0 and gap<=0.06 else maxf(0.0,dt))
		if str(player.current_animation)=="" or absf(at-float(player.current_animation_position))>0.005:player.seek(at,true)
	elif pace and metres>=0.0:
		if not model.has_meta("soldier_metre"):
			var bones: Skeleton3D=model.get_meta("soldier_rig").skeleton
			if bones.is_inside_tree():model.set_meta("soldier_metre",maxf(0.05,bones.global_basis.get_scale().y))
		player.advance(metres*player.current_animation_length/(Clips.stride(clip)*float(model.get_meta("soldier_metre",0.95))))
	else:player.advance(dt)
	return true

## Kindlate esemetega inimene (proovipildid, kujundaja).
static func create_with_items(body: String,ids: Array,seed:=0,team:=-1) -> Node3D:
	var root:=create(body,0,"",seed,team)
	root.set_meta("human_items",ids);dress(root,0,"")
	return root

static func is_dressed_soldier(model: Node) -> bool:
	return model!=null and model.has_meta("soldier_human")
