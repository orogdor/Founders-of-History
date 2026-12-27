extends RefCounted
## Rätsepa riided: rõivadisainerist (riidedisainer, tools/export_game.py) eksporditud rõivatükid.
##
## Failid: res://assets/people/hc/tailor/
##   catalog.json    pesad, iga ajastu (0 kiviaeg, 1 pronksiaeg, 2 rauaaeg) ja soo rõivavariandid, kangatabelid
##   <tükk>.glb      rõivatükk samal HC-luustikul; võrgu nime lõpp: main0 (kangas), metal1 (metall), over2 (oma kangaga osa)
## Tüki varjutaja: scripts/tailor_cloth.gdshader (muster, äärepael, õmblused, kudumisviis, kulumine).
##
## Kujundus (design): {"era":1,"sex":"male","custom":true,"pieces":{"<pesa>":{"id":"<tüki id>","f":{kangas}}}}
## Rätsepa majas salvestatud kujundused on hoone sõnastikus väljal "tailorOutfits" ("<ajastu>_<sugu>" -> kujundus).

const HC=preload("res://scripts/hc_body.gd")
const Layers=preload("res://scripts/garment_layers.gd")
const Town=preload("res://scripts/town_wardrobe.gd")
const Wardrobe=preload("res://scripts/period_wardrobe.gd")
const Relief=preload("res://scripts/armour_relief.gd")
const DIR:="res://assets/people/hc/tailor/"
const SHADER=preload("res://scripts/tailor_cloth.gdshader")
const HeadFit=preload("res://scripts/head_fit.gd")
const Attire=preload("res://scripts/attire.gd")

static var catalog: Dictionary={}
static var hide_sets: Dictionary={}
static var materials: Dictionary={}
static var cuts: Dictionary={}
static var centroid_keys: Dictionary={}
# Use the imported index buffers sooner on small projected figures.
# Keep the body and its clothing at the same detail threshold.
const CLOTHING_LOD_BIAS:=.48
const MAX_CUTS:=96
const MAX_MATERIALS:=384
## Detailvaates kasutatava linna välja antud riided ja elanike arv.
static var scene_record: Dictionary={}
static var climate: String="mild"

static func data() -> Dictionary:
	if catalog.is_empty():
		var text:=FileAccess.get_file_as_string(DIR+"catalog.json")
		var parsed: Variant=JSON.parse_string(text) if text!="" else null
		catalog=parsed if parsed is Dictionary else {"outfits":{},"slots":[],"tables":{}}
		Wardrobe.install(catalog)
		Town.install(catalog)
	return catalog

static func tables() -> Dictionary:
	return data().get("tables",{})

## JSON-i arvud on ujukomaarvud: ajastute loendis kontrolli nii.
static func era_ok(eras: Array,era: int) -> bool:
	if era>2 and (eras.has(2) or eras.has(2.0)) and eras.max()<=2:return true
	return float(era) in eras or era in eras

static func key_of(era: int,sex: String) -> String:
	return "%d_%s" % [era,sex]

static func has_era(era: int,sex: String) -> bool:
	return data().outfits.has(key_of(era,sex))

## Pesad [võti, nimi] selle ajastu ja soo jaoks (ainult need, millel on variante).
static func slots_for(era: int,sex: String) -> Array:
	var out: Array=[]
	var entry: Dictionary=data().outfits.get(key_of(era,sex),{})
	for s in data().slots:
		if entry.get("slots",{}).has(s[0]):out.append(s)
	return out

static func variants(era: int,sex: String,slot: String) -> Array:
	return data().outfits.get(key_of(era,sex),{}).get("slots",{}).get(slot,[])

static func variant(era: int,sex: String,id: String) -> Dictionary:
	if id=="":return {}
	data()
	if Attire.is_new(id) or Attire.on(era):
		var made:=Attire.successor(era,sex,id)
		if not made.is_empty():return made
	if Wardrobe.fitted.has(id):return Wardrobe.fitted[id]
	var entry: Dictionary=data().outfits.get(key_of(era,sex),{})
	for slot in entry.get("slots",{}):
		for v in entry.slots[slot]:
			if str(v.get("id",""))==id:return v
	return {}

## Ajastu standardriietus (iga pesa esimene variant).
static func standard(era: int,sex: String) -> Dictionary:
	var pieces: Dictionary={}
	for s in slots_for(era,sex):
		var list: Array=variants(era,sex,s[0])
		if list.is_empty():continue
		var v: Dictionary=list[0]
		pieces[s[0]]={"id":str(v.get("id","")),"f":v.get("f",{}).duplicate(true)}
	return {"era":era,"sex":sex,"custom":false,"pieces":pieces}

## Complete, editable suggestions for the selected body only. They are
## separate from the resident's wardrobe until a real order is issued.
static func ensemble(era: int,sex: String,style: int) -> Dictionary:
	var d:=standard(era,sex)
	var options: Dictionary=data().outfits[key_of(era,sex)].slots
	var pick:=int([35,111,250][style])+era*73
	var weather:="cold" if style==2 else "mild"
	Town.daily(d,options,pick,false,weather)
	if style==0:
		d.pieces.erase("pea")
		d.pieces.erase("ule")
	elif style==1:
		for slot in ["pea","ule"]:Town.put(d,options,slot,options[slot].size()-1)
	else:add_outerwear(d,weather)
	Town.colour(d,pick,Wardrobe.fitted)
	var swatches: Array=[]
	for dye in tables().dyes:
		if era_ok(dye[2],era):swatches.append(Color(dye[0]))
	Town.match_dyes(d,swatches)
	d.custom=true
	return d

## Näita välja antud partiisid. Vana salvestuse juba kantud rõivad
## jäävad nähtavaks ja on õnnelikkuse suhtes neutraalsed.
static func set_city(city: Dictionary) -> void:
	scene_record=town_record(city)

static func town_record(city: Dictionary) -> Dictionary:
	return preload("res://scripts/clothing_economy.gd").legacy_population(city,city.get("economy",{}).get("buildings",[]))

## Do not change issued clothes. Select weather protection for optional layers.
static func climate_for(biome:String,temp:float,moisture:float,clock:float,weather:Dictionary={})->String:
	if weather.is_empty():
		weather=preload("res://scripts/local_weather.gd").sample(0,Vector2i.ZERO,clock,biome,temp,moisture)
	if weather.temperature<.35 or weather.cover>.1:return "cold"
	if weather.amount>.38 or moisture>.74:return "wet"
	if biome in ["desert","mesa"] or weather.temperature>.76 and moisture<.46:return "hot"
	return "mild"

static func villager_design(app: Dictionary,era: int,seed:=0,job: String="",town: Variant=null,means:="") -> Dictionary:
	var sex:=str(app.sex)
	var key:=key_of(era,sex)
	var record: Dictionary=town_record(town) if town is Dictionary else scene_record
	var rank:=floori(float(posmod(hash("clothes:%d"%seed),1048576))*maxi(int(record.get("pop",0)),1)/1048576.)
	for lot: Dictionary in record.get("lots",[]):
		rank-=int(lot.get("count",0))
		if rank<0:
			var issued: Dictionary=lot.get("designs",{})
			if issued.has(key):
				var paid: Dictionary=issued[key]
				if climate not in ["cold","wet"] and (job.is_empty() or bool(app.get("child",false))):return paid
				# Keep every specified piece and dye. Optional empty slots can
				# take a removable working apron or coat over the order.
				var supplemented:=paid.duplicate(true)
				add_outerwear(supplemented,climate)
				if not bool(app.get("child",false)):dress_for_work(supplemented,job,climate)
				for slot: String in paid.get("pieces",{}):
					if not str(paid.pieces[slot].get("id","")).is_empty():supplemented.pieces[slot]=paid.pieces[slot]
				return supplemented
			break
	var pick:=int(app.get("pick",seed))
	var d:=standard(era,sex)
	Town.daily(d,data().outfits[key].slots,pick,bool(app.get("child",false)),climate)
	add_outerwear(d,climate)
	if not bool(app.get("child",false)):
		dress_for_work(d,job,climate)
	Town.colour(d,pick,Wardrobe.fitted,job)
	# Issued garments above retain the exact design purchased by the player.
	if means in ["Poor","Prosperous","Landed elite"]:
		for piece:Dictionary in d.pieces.values():
			var f:Dictionary=piece.f
			if f.get("mat","") in ["wood","bone","iron","bronze","steel"]:continue
			for field in ["c1","c2","c3","st"]:
				if not f.has(field):continue
				var tint:=Color(str(f[field]))
				if means=="Poor":tint=tint.lerp(Color("897760"),.44)
				elif means=="Landed elite" and field in ["c1","c2"]:
					var dye:Color=[Color("883744"),Color("314474"),Color("315945")][posmod(pick,3)]
					tint=tint.lerp(dye,.56 if field=="c2" else .28)
				elif field in ["c3","st"]:tint=tint.lerp(Color("e5bd69" if means=="Landed elite" else "bf985d"),.62 if era>0 else .22)
				else:tint=tint.darkened(.09)
				f[field]="#"+tint.to_html(false)
	return d

static func add_outerwear(d: Dictionary,weather: String) -> void:
	if weather not in ["cold","wet"] or not str(d.pieces.get("ule",{}).get("id","")).is_empty():return
	var best: Dictionary={}
	var score:=0
	var preference:=["fur","wool","felt","knit","twill","leather","linen","cotton"]
	if weather=="wet":preference=["oilcloth","leather","wool","felt","fur","twill","linen","cotton"]
	for v: Dictionary in variants(int(d.era),str(d.sex),"ule"):
		var id:=str(v.get("id",""))
		var rank:=preference.find(str(v.get("f",{}).get("mat","")))
		if id.is_empty() or rank<0 or v.get("light_wrap",false) or id.begins_with("work_hi_vis"):continue
		var weight:=(preference.size()-rank)*3
		if "coat" in id or "mantle" in id or "jacket" in id:weight+=2
		if weight>score:
			score=weight;best=v
	if not best.is_empty():d.pieces.ule={"id":best.id,"f":best.f.duplicate(true)}

const HOT_TRADES:=["smith","smelter","workshop","armor_workshop","bronze_foundry","steelworks","engineworks","master_workshop","armorer","armourer","mason","carpenter","potter","pottery_kiln","cartwright","tannery","builder","tailor"]
const FIELD_TRADES:=["farm","orchard","pasture","flax_farm","vegetable_garden","dye_garden","spice_garden","coffee_farm","cocoa_farm"]
const HELMET_TRADES:=["mine","quarry","coppermine","tinmine","gem_mine","coal","claypit","builder","lumber","saw","mason","steelworks","oilwell","refinery","engineworks"]
static func dress_for_work(d: Dictionary,job: String,weather: String) -> void:
	var age:=int(d.era)
	var craft:=job in HOT_TRADES
	if age<3:
		if craft:
			for v: Dictionary in variants(age,str(d.sex),"pell"):
				if str(v.get("id",""))!="":
					d.pieces.pell={"id":v.id,"f":v.f.duplicate(true)}
					break
		return
	if age<6 and craft:Wardrobe.set_item(d,"pell","work_leather_apron")
	if weather!="cold" and job in FIELD_TRADES and age in [3,4]:Wardrobe.set_item(d,"pea","work_straw_hat")
	if age==6 and job in HELMET_TRADES:
		Wardrobe.set_item(d,"pea","work_hard_hat")
		Wardrobe.set_item(d,"ule","work_hi_vis_vest")
	if age>=5 and weather=="wet" and (job in FIELD_TRADES or job in ["fisher","harbor","dock","forester"]):Wardrobe.set_item(d,"ule","work_oilskin_coat")

## Värvivariandid: kangastel looduslik värv ajastu värvidest, nahkadel nahatoon.
static func varied(design: Dictionary,seed: int) -> Dictionary:
	var d: Dictionary=design.duplicate(true)
	var rng:=RandomNumberGenerator.new();rng.seed=absi(hash("tailor:%d" % seed))
	var era:=int(d.era);var cloth: Array=[];var hide: Array=[]
	var dyes: Array=tables().get("dyes",[])
	for i in dyes.size():
		if not era_ok(dyes[i][2],era):continue
		if i<8:hide.append(dyes[i][0])
		else:cloth.append(dyes[i][0])
	for slot in d.pieces:
		var f: Dictionary=d.pieces[slot].f
		var mat:=str(f.get("mat","wool"))
		var pool: Array=cloth
		if mat=="linen":pool=cloth.filter(func(c):return Color(str(c)).get_luminance()>0.55)
		var pattern: Dictionary=Wardrobe.fitted.get(str(d.pieces[slot].id),{})
		var palette: Array=pattern.get("colors",[])
		if not bool(d.get("custom",false)) and pattern.has("cuts"):
			var hem:=posmod(seed,6)
			if hem in [2,3]:f.cut="short" if hem==2 else "full"
		if not palette.is_empty():
			f.c1=palette[rng.randi()%palette.size()]
			if slot in ["kuub","seelik","ule"] and mat in ["wool","linen","cotton"] and not cloth.is_empty() and rng.randf()<.25:f.c1=cloth[rng.randi()%cloth.size()]
		elif mat in ["wool","linen","felt"] and not pool.is_empty() and rng.randf()<0.75:f.c1=pool[rng.randi()%pool.size()]
		elif mat in ["leather","fur","bast"] and not hide.is_empty() and rng.randf()<0.6:f.c1=hide[rng.randi()%hide.size()]
	return d

static func recolour(mesh: MeshInstance3D,fabric: Dictionary,pattern: Dictionary,era:=9,hide:=Vector4(9,0,0,0),tuft:="#1a1410") -> void:
	if Attire.is_new(str(pattern.get("id",""))):
		mesh.set_surface_override_material(0,Attire.material(fabric,pattern,era,hide,tuft));return
	var overlay: Variant=mesh.get_meta("tailor_overlay") if mesh.has_meta("tailor_overlay") else null
	var next:=material_for(fabric,mesh.get_meta("tailor_role"),overlay,brush_plate(pattern))
	if next!=mesh.get_surface_override_material(0):mesh.set_surface_override_material(0,next)
	if pattern.get("slot","")=="head":Relief.fit(mesh,fabric)
	elif pattern.get("slot","") in ["armor","cuirass","torso","outer"]:
		preload("res://scripts/armour_forge.gd").fit(mesh,fabric)
	elif pattern.get("slot","")=="feet":
		preload("res://scripts/leg_guards.gd").fit(mesh,fabric,str(pattern.id))

static func retained_pieces(model: Node3D,sex: String,ids: Array,tuck: String,patterns: Dictionary) -> Dictionary:
	var retained: Dictionary={}
	var old: Array=model.get_meta("tailor_ids",[])
	if old.is_empty():return retained
	var changes: Array=[]
	for key in old:
		if not ids.has(key):changes.append(key)
	for key in ids:
		if not old.has(key):changes.append(key)
	for key: String in ids:
		if not old.has(key):continue
		var id:=key.get_slice("~",0)
		if not patterns.has(id):continue
		if Wardrobe.fitted.has(id) and Layers.depends_on(sex,id,key.get_slice("~",1),changes):continue
		retained[id]=true
	var old_tuck: String=model.get_meta("tailor_tuck","")
	if old_tuck!=tuck:
		for m: MeshInstance3D in model.get_meta("hc_garments",[]):
			if not is_instance_valid(m) or m.mesh.get_blend_shape_count()==0:continue
			for fold: String in [old_tuck,tuck]:
				if fold!="" and m.find_blend_shape_by_name(fold)>=0:
					retained.erase(m.get_meta("tailor_piece",""))
	return retained

## Paneb kujunduse selga (eemaldab eelmised riided). Kehal peab olema meta "hc_app".
static func apply(model: Node3D,design: Dictionary) -> void:
	var skeleton:=HC.find_skeleton(model)
	if skeleton==null:return
	var tag:="tailor:"+JSON.stringify(design)
	var previous:=str(model.get_meta("hc_outfit",""))
	if previous==tag:return
	var app: Dictionary=model.get_meta("hc_app",{})
	var era:=int(design.get("era",0))
	var sex:=str(design.get("sex",app.get("sex","male")))
	var patterns: Dictionary={}
	var fabrics: Dictionary={}
	var boot_tuck:=""
	var hides_hair:=false
	var closed_helm:=false
	var covered_brow:=false
	var rim:=9.
	for slot: String in design.get("pieces",{}):
		var piece: Dictionary=design.pieces[slot]
		var v:=variant(era,sex,str(piece.get("id","")))
		if v.is_empty():continue
		patterns[v.id]=v
		if v.has("tuck"):boot_tuck=v.tuck
		fabrics[v.id]=piece.get("f",v.get("f",{})) if not Attire.is_new(v.id) else Attire.fabric(v,piece.get("f",{}),v.id==str(piece.get("id","")))
		hides_hair=hides_hair or bool(v.get("hides_hair",false))
		var head_front:=str(fabrics[v.id].get("helmet_front",""))
		closed_helm=closed_helm or head_front in Relief.HelmetFront.CLOSED or head_front=="corinthian"
		closed_helm=closed_helm or bool(v.get("closed",false))
		if v.has("rim"):rim=minf(rim,float(v.rim)-(0. if sex=="male" else .047))
		covered_brow=covered_brow or bool(v.get("helm",false))
		closed_helm=closed_helm or (str(v.id).begins_with("mil_great_helm_") and head_front.is_empty())
	var ids: Array=[]
	for id: String in patterns:
		var cut:=str(fabrics[id].get("cut",""))
		ids.append(id+"~"+cut if patterns[id].get("cuts",{}).has(cut) else id)
	ids.sort()
	var hides:=Attire.covers(patterns)
	var tuft:=str(design.get("tuft","#1a1410"))
	var shape:=sex+"|"+",".join(ids)
	var old_meshes: Array=model.get_meta("hc_garments",[])
	# Dye, wear, finish and trim changes keep the same skinned geometry.
	if previous.begins_with("tailor:") and model.get_meta("tailor_shape","")==shape:
		for mi: MeshInstance3D in old_meshes:
			if not is_instance_valid(mi) or not mi.has_meta("tailor_piece"):continue
			var piece: String=mi.get_meta("tailor_piece")
			recolour(mi,fabrics[piece],patterns[piece],era,hides[piece],tuft)
		for mesh in HC.meshes(skeleton):
			if str(mesh.name)=="Eyebrows" or str(mesh.name).begins_with("Hair_Beard"):mesh.visible=not closed_helm and not (covered_brow and str(mesh.name)=="Eyebrows")
		model.set_meta("hc_outfit",tag)
		return
	var retained:=retained_pieces(model,sex,ids,boot_tuck,patterns) if previous.begins_with("tailor:") else {}
	var added: Array=[]
	for mi: MeshInstance3D in old_meshes:
		if not is_instance_valid(mi):continue
		var piece: String=mi.get_meta("tailor_piece","")
		if retained.has(piece):
			recolour(mi,fabrics[piece],patterns[piece],era,hides[piece],tuft)
			added.append(mi)
		else:
			mi.get_parent().remove_child(mi)
			mi.queue_free()
	for id: String in patterns:
		if retained.has(id):continue
		var v: Dictionary=patterns[id]
		if Attire.is_new(id):
			for mi in Attire.hang(skeleton,str(v.file),.36 if str(v.f.get("mat",""))=="fur" else Attire.LOD_BIAS):
				mi.set_meta("tailor_piece",id);mi.set_meta("tailor_role","main")
				recolour(mi,fabrics[id],v,era,hides[id],tuft)
				mi.name="Tailor_"+str(mi.name);added.append(mi)
			continue
		for mi in HC.attach(skeleton,DIR+str(v.file),""):
			var role:="main"
			var over: Variant=null
			for surface: Dictionary in v.get("meshes",[]):
				if str(surface.name)==str(mi.name):
					role=str(surface.role);over=surface.get("over");break
			var cut_name:=str(fabrics[id].get("cut",""))
			if Wardrobe.fitted.has(id):
				var visible_mesh:=Layers.visible_mesh(mi.mesh,sex,id,cut_name,Relief.layer_order(id,ids))
				if visible_mesh==null:
					mi.free()
					continue
				mi.mesh=visible_mesh
				if v.get("slot","")=="head":
					mi.mesh=preload("res://scripts/portrait_fit.gd").hat(visible_mesh,id,sex)
			else:mi.mesh=Layers.early_mesh(mi.mesh,str(v.file),str(mi.name))
			# With the hair hidden, a helmet or hat is drawn in around the bare scalp.
			if v.get("slot","")=="head" and bool(v.get("hides_hair",false)):
				mi.mesh=HeadFit.fit(mi.mesh,"%s|%s|%s|%s"%[id,sex,cut_name,mi.name],scalp_mesh(skeleton),sex)
			if v.get("cuts",{}).has(cut_name):
				var index: int=mi.find_blend_shape_by_name(cut_name)
				if index>=0:mi.set_blend_shape_value(index,1.)
			if not boot_tuck.is_empty():
				var tuck_index: int=mi.find_blend_shape_by_name(boot_tuck)
				if tuck_index>=0:mi.set_blend_shape_value(tuck_index,1.)
			mi.lod_bias=CLOTHING_LOD_BIAS
			mi.set_meta("tailor_piece",id)
			mi.set_meta("tailor_role",role)
			if over!=null:mi.set_meta("tailor_overlay",over)
			recolour(mi,fabrics[id],v,era)
			mi.name="Tailor_"+str(mi.name)
			added.append(mi)
	var cut:=body_cut(skeleton,ids,era,sex)
	if cut!=null:
		HC.paint(cut,app);added.append(cut)
	for mesh in HC.meshes(skeleton):
		if mesh in added:continue
		var n:=str(mesh.name)
		if n=="Body":mesh.visible=cut==null
		elif n.begins_with("Hair_") and not n.begins_with("Hair_Beard"):
			mesh.visible=not hides_hair
			# Under a cap the hair still shows below the rim.
			if mesh.has_meta("heritage_hair"):mesh.set_surface_override_material(0,preload("res://scripts/hairdo.gd").material(str(app.get("hair","#3f2a1c")),rim))
		elif n=="Eyebrows" or n.begins_with("Hair_Beard"):mesh.visible=not closed_helm and not (covered_brow and n=="Eyebrows")
	model.set_meta("hc_garments",added)
	model.set_meta("hc_outfit",tag)
	model.set_meta("tailor_shape",shape)
	model.set_meta("tailor_ids",ids)
	model.set_meta("tailor_tuck",boot_tuck)

static func scalp_mesh(skeleton: Skeleton3D) -> Mesh:
	for c in skeleton.get_children():
		if c is MeshInstance3D and str(c.name)=="Body":return c.mesh
	return null

## Keha ilma rõivaste alla jäävate kolmnurkadeta (tükkide peitmisandmete ühend). Vahemälus tükkide kaupa.
static func body_cut(skeleton: Skeleton3D,ids: Array,era: int,sex: String) -> MeshInstance3D:
	var body: MeshInstance3D=null
	for c in skeleton.get_children():
		if c is MeshInstance3D and str(c.name)=="Body":body=c
	if body==null or body.mesh==null:return null
	# Accessories without skin masks do not need a separate body mesh.
	var covering_ids: Array=[]
	for id in ids:
		if not hide_set(era,sex,str(id)).is_empty():covering_ids.append(id)
	var key:="%s|%s" % [sex,",".join(covering_ids)]
	if not cuts.has(key):
		var hidden: Dictionary={}
		for id in covering_ids:hidden.merge(hide_set(era,sex,str(id)))
		Relief.overlap_cuffs(covering_ids,hidden)
		var src: Mesh=body.mesh;var mesh:=ArrayMesh.new()
		for s in src.get_surface_count():
			var arrays: Array=src.surface_get_arrays(s)
			var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var idx: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var mesh_key:="%d:%d"%[src.get_instance_id(),s]
			if not centroid_keys.has(mesh_key):
				var centers:=PackedInt64Array()
				centers.resize(idx.size()/3)
				for i in centers.size():
					var t:=i*3
					centers[i]=tri_key((verts[idx[t]]+verts[idx[t+1]]+verts[idx[t+2]])/3.)
				centroid_keys[mesh_key]=centers
			var centers: PackedInt64Array=centroid_keys[mesh_key]
			var kept:=PackedInt32Array()
			kept.resize(idx.size())
			var written:=0
			for i in centers.size():
				if hidden.has(centers[i]):continue
				var t:=i*3
				kept[written]=idx[t];kept[written+1]=idx[t+1];kept[written+2]=idx[t+2]
				written+=3
			kept.resize(written)
			kept=without_shoulders(without_islands(kept,verts),idx,verts)
			if kept.is_empty():continue
			arrays[Mesh.ARRAY_INDEX]=kept
			for k in [Mesh.ARRAY_TANGENT]:
				if arrays[k]!=null and arrays[k] is PackedFloat32Array and arrays[k].is_empty():arrays[k]=null
			var lods:=Layers.clipped_lods(src,s,kept,verts.size())
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
			mesh.surface_set_material(mesh.get_surface_count()-1,src.surface_get_material(s))
		if cuts.size()>=MAX_CUTS:cuts.erase(cuts.keys()[0])
		cuts[key]=mesh
	var mi:=MeshInstance3D.new();mi.name="BodyCut";mi.mesh=cuts[key]
	mi.lod_bias=CLOTHING_LOD_BIAS
	skeleton.add_child(mi);mi.skin=body.skin;mi.skeleton=NodePath("..")
	for s in body.mesh.get_surface_count():
		var m:=body.get_surface_override_material(s)
		if m!=null and s<mi.mesh.get_surface_count():mi.set_surface_override_material(s,m)
	return mi

## A few triangles of skin left over in the middle of the clothes would show through a lowered shoulder.
const ISLAND:=24
static func without_islands(kept: PackedInt32Array,verts: PackedVector3Array) -> PackedInt32Array:
	var same: Dictionary={};var parent:=PackedInt32Array();parent.resize(verts.size())
	for i in verts.size():
		var key:=verts[i].snapped(Vector3.ONE*.0002)
		if not same.has(key):same[key]=i
		parent[i]=same[key]
	var top:=func(v: int) -> int:
		while parent[v]!=v:
			parent[v]=parent[parent[v]];v=parent[v]
		return v
	for t in range(0,kept.size(),3):
		var a: int=top.call(kept[t])
		for k in [1,2]:
			var b: int=top.call(kept[t+k])
			if a!=b:parent[b]=a
	var count: Dictionary={}
	for t in range(0,kept.size(),3):
		var r: int=top.call(kept[t]);count[r]=int(count.get(r,0))+1
	var out:=PackedInt32Array()
	for t in range(0,kept.size(),3):
		if int(count[top.call(kept[t])])>ISLAND:out.append_array([kept[t],kept[t+1],kept[t+2]])
	return out if not out.is_empty() else kept

## A sleeved garment covers the whole shoulder: the last scraps of skin there go too.
static func without_shoulders(kept: PackedInt32Array,all: PackedInt32Array,verts: PackedVector3Array) -> PackedInt32Array:
	var place:=func(list: PackedInt32Array,t: int) -> int:
		var c:=(verts[list[t]]+verts[list[t+1]]+verts[list[t+2]])/3.
		if absf(c.x)<.15 or absf(c.x)>.31 or c.y<1.33:return 0
		return 1 if c.x>0. else 2
	var before:=[0,0,0];var after:=[0,0,0]
	for t in range(0,all.size(),3):before[place.call(all,t)]+=1
	for t in range(0,kept.size(),3):after[place.call(kept,t)]+=1
	var bare:=[true,before[1]==0 or after[1]*3>before[1],before[2]==0 or after[2]*3>before[2]]
	if bare[1] and bare[2]:return kept
	var out:=PackedInt32Array()
	for t in range(0,kept.size(),3):
		if bare[place.call(kept,t)]:out.append_array([kept[t],kept[t+1],kept[t+2]])
	return out

static func tri_key(c: Vector3) -> int:
	return (roundi(c.x*1000.0)+4096)+(roundi(c.y*1000.0)+4096)*8192+(roundi(c.z*1000.0)+4096)*67108864

static func hide_set(era: int,sex: String,id: String) -> Dictionary:
	if not hide_sets.has(id):
		var hs: Dictionary={}
		var parts:=id.split("~",true,1)
		var v:=variant(era,sex,parts[0])
		var covering: Dictionary=v.get("cuts",{}).get(parts[1],v) if parts.size()>1 else v
		var raw:=Marshalls.base64_to_raw(str(covering.get("hide","")))
		for i in range(0,raw.size()-5,6):
			var x:=raw.decode_s16(i);var y:=raw.decode_s16(i+2);var z:=raw.decode_s16(i+4)
			hs[(x+4096)+(y+4096)*8192+(z+4096)*67108864]=true
		hide_sets[id]=hs
	return hide_sets[id]

# ---- kangas -> varjutaja parameetrid (sama mis disaineri clothUniforms) ----

static func rgb(hex: String,fallback:="#888888") -> Vector3:
	var c:=Color(hex if hex.begins_with("#") else fallback)
	return Vector3(c.r,c.g,c.b)

static func uniforms(f: Dictionary,metal_override:="") -> Dictionary:
	var t:=tables();var mats: Dictionary=t.get("materials",{})
	if metal_override!="":
		var mm: Dictionary=mats.get(metal_override,mats.get("bronze",{}))
		var c:=rgb(str(mm.get("metal","#cfc4a8")))
		return {"uC1":c,"uC2":c,"uC3":c,"uPat":0,"uScale":0.05,"uMat":int(mm.get("code",6)),"uTrim":0,"uTrimW":0.0,"uT1":Vector3.ZERO,"uT2":Vector3.ZERO,"uStitch":0,"uStC":Vector3.ZERO,"uExtra":Vector4.ZERO,"uFab":Vector4(0,float(f.get("wear",0.0)),0,0)}
	var m: Dictionary=mats.get(str(f.get("mat","wool")),mats.get("wool",{}))
	var c1:=str(f.get("c1","#888888"))
	if m.has("metal") and (c1=="" or c1=="#9a3b2a"):c1=str(m.metal)
	var extra: Variant=f.get("extra")
	var weave:=0
	if str(f.get("mat",""))in ["wool","linen","cotton","twill","denim"]:weave=int(t.get("weave_code",{}).get(str(f.get("weave","plain")),0))
	return {
		"uPaint":clampi(int(f.get("paint",0)),0,3),"uFinish":clampi(int(f.get("surface",0)),0,5),"uBuild":Vector2(int(preload("res://scripts/garment_construction.gd").FASTENINGS.get(str(f.get("closure","none")),{}).get("code",0)),int(preload("res://scripts/garment_construction.gd").LININGS.get(str(f.get("lining","none")),{}).get("code",0))),"uCut":int(f.get("cutDetail",0)),"uC1":rgb(c1),"uC2":rgb(str(f.get("c2","#444444"))),"uC3":rgb(str(f.get("c3","#dddddd"))),
		"uPat":int(t.get("pat_code",{}).get(str(f.get("pat","plain")),0)),"uScale":float(f.get("scale",0.06)),"uMat":int(m.get("code",0)),
		"uTrim":int(t.get("trim_code",{}).get(str(f.get("trim","none")),0)),"uTrimW":float(f.get("trimW",0.03)),
		"uT1":rgb(str(f.get("t1","#2f4f73"))),"uT2":rgb(str(f.get("t2","#d9cdb2"))),
		"uStitch":int(t.get("stitch_code",{}).get(str(f.get("stitch","none")),0)),"uStC":rgb(str(f.get("st","#cbb995"))),
		"uExtra":Vector4(extra[0],extra[1],extra[2],extra[3]) if extra is Array and extra.size()==4 else Vector4.ZERO,
		"uFab":Vector4(weave,float(f.get("wear",0.0)),float(f.get("panel",0)),float(f.get("embroidery",0))),
	}

## Positive plates use the fitted metre UVs. Negative plates use the
## original designer's cut and its packed bind-space vertex coordinates.
static func brush_plate(v: Dictionary) -> int:
	var id:=str(v.get("id",""))
	var fitted:=v.has("slot")
	var slot:=str(v.get("slot",id.get_slice("_",2)))
	var fabric: Dictionary=v.get("f",{})
	var kind:=str(v.get("type",""))
	var plate:=0
	match slot:
		"shirt","alus","torso","kuub":
			plate=2 if ("gown" in id or "robe" in id or "kirtle" in id or kind=="dress") else 1
			if "gambeson" in id:plate=9
			elif id.begins_with("mod_") or id.begins_with("ind_"):plate=15
		"outer","ule":
			plate=12 if fabric.get("mat")=="fur" else 3
			if "surcoat" in id:plate=2
			elif "coat" in id or "jacket" in id or "vest" in id:plate=15
		"legs","puksid","saared":plate=2 if "skirt" in id or "kilt" in id else 4
		"seelik":plate=5 if kind=="loincloth" else 2
		"underwear":plate=5
		"apron","pell":plate=5
		"feet","jalad":plate=6
		"belt","voo":plate=7
		"head","pea":
			plate=11 if fabric.get("mat") in ["steel","iron","bronze","composite"] else 8
			if kind=="headband":plate=7
		"armor","cuirass":
			plate=10 if fabric.get("mat") in ["iron","steel","bronze"] else 9
			if "mail" in id:plate=2 if "hauberk" in id else 1
		"armarm":plate=16
		"socks":plate=17 if "plate" in id else 4
		"jewelry","kaed":
			if "armband" in id or kind=="armguards":plate=18
		"shield":plate=13
	return plate if fitted else -plate

# Width in metres, reverse panel, and whether the sleeve has its own painting.
const BRUSH_CUTS:=[
	Vector3(.56,0,0),Vector3(.56,24,1),Vector3(.69,25,1),Vector3(.69,26,0),
	Vector3(.47,27,0),Vector3(.56,5,0),Vector3(.47,30,0),Vector3(.56,7,0),
	Vector3(.28,29,0),Vector3(.56,24,1),Vector3(.56,28,0),Vector3(.28,29,0),
	Vector3(.69,12,0),Vector3(.56,13,0),Vector3(.56,14,0),Vector3(.56,31,1),
	Vector3(.56,28,0),Vector3(.17,28,0),Vector3(.56,7,0)
]
# Ground by the material code in the tailor catalogue. The two mixes stay in
# display-pigment space until the shader hands the result to the renderer.
const BRUSH_GROUNDS:=[0,1,2,3,0,6,4,6,5,1,5,5,6,0,2,7,7,7]
const SHADOW_PIGMENT:=[
	Vector3(.43,.48,.62),Vector3(.51,.55,.63),Vector3(.47,.39,.45),Vector3(.36,.34,.39),
	Vector3(.31,.38,.48),Vector3(.47,.44,.58),Vector3(.43,.48,.62),Vector3(.49,.53,.58)
]
const RAISED_PIGMENT:=[
	Vector3(.30,.23,.145),Vector3(.25,.235,.195),Vector3(.35,.225,.135),Vector3(.39,.30,.21),
	Vector3(.45,.50,.53),Vector3(.38,.34,.28),Vector3(.30,.23,.145),Vector3(.225,.235,.24)
]

static func bind_brush(material: ShaderMaterial,plate: int,surface: int) -> void:
	var shape: Vector3=BRUSH_CUTS[clampi(absi(plate),0,BRUSH_CUTS.size()-1)]
	var ground: int=BRUSH_GROUNDS[clampi(surface,0,BRUSH_GROUNDS.size()-1)]
	var shade: Vector3=SHADOW_PIGMENT[ground]
	var light: Vector3=RAISED_PIGMENT[ground]
	var gain:=1.
	if surface==11: # velvet pile
		shade=Vector3(.32,.33,.41)
		light=Vector3(.23,.18,.23)
	elif surface==14: # oiled cloth
		light=Vector3(.26,.26,.23)
		gain=1.08
	elif surface==2:gain=.83
	material.set_shader_parameter("brush_cut",Vector4(1./shape.x,shape.y,shape.z,ground))
	material.set_shader_parameter("brush_front",10 if absi(plate) in [16,17] else (7 if absi(plate)==18 else absi(plate)))
	material.set_shader_parameter("brush_shadow",shade)
	material.set_shader_parameter("brush_raised",Vector4(light.x,light.y,light.z,gain))

static func material_for(f: Dictionary,role:="main",over: Variant=null,plate:=0) -> ShaderMaterial:
	var u: Dictionary
	if role=="metal":u=uniforms(f,str(f.get("metal","bronze")))
	elif role=="over" and over is Dictionary:
		var merged: Dictionary=f.duplicate();merged.merge(over,true);u=uniforms(merged)
	else:u=uniforms(f)
	u.uPlate=plate if role!="metal" else 0
	if f.has("armour_fit"):u.uArmourFit=f.armour_fit
	if f.has("armour_site"):
		u.uDevice=Relief.device(f)
		u.uLivery=rgb(f.armour_dye)
	# Uniforms contain only values and are never mutated after binding.
	# Avoid formatting every colour and vector as text on each lookup.
	u.make_read_only()
	var key:=u
	if not materials.has(key):
		var mat:=ShaderMaterial.new();mat.shader=SHADER
		bind_brush(mat,int(u.uPlate),int(u.uMat))
		mat.set_shader_parameter("stroke_atlas",preload("res://assets/painted/people/costume_brushwork.png"))
		mat.set_shader_parameter("armour_plates",preload("res://assets/painted/people/weave_house.png"))
		mat.set_shader_parameter("facings",preload("res://assets/painted/people/facings.svg"))
		mat.set_shader_parameter("cut_details",preload("res://assets/people/hc/tailor/fitted/cut_details.png"))
		if int(u.get("uPaint",0))>0:mat.set_shader_parameter("costume_paint",preload("res://assets/people/hc/tailor/fitted/costume_paint.png"))
		for k in u:mat.set_shader_parameter(k,u[k])
		if materials.size()>=MAX_MATERIALS:materials.erase(materials.keys()[0])
		materials[key]=mat
	return materials[key]
