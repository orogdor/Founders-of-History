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
const DIR:="res://assets/people/hc/tailor/"
const SHADER=preload("res://scripts/tailor_cloth.gdshader")

static var catalog: Dictionary={}
static var hide_sets: Dictionary={}
static var materials: Dictionary={}
static var cuts: Dictionary={}
## Detailvaates kasutatava linna välja antud riided ja elanike arv.
static var scene_lots: Array=[]
static var scene_population:=0

static func data() -> Dictionary:
	if catalog.is_empty():
		var text:=FileAccess.get_file_as_string(DIR+"catalog.json")
		var parsed: Variant=JSON.parse_string(text) if text!="" else null
		catalog=parsed if parsed is Dictionary else {"outfits":{},"slots":[],"tables":{}}
	return catalog

static func tables() -> Dictionary:
	return data().get("tables",{})

## JSON-i arvud on ujukomaarvud: ajastute loendis kontrolli nii.
static func era_ok(eras: Array,era: int) -> bool:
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

## Näita välja antud partiisid. Vana salvestuse juba kantud rõivad
## jäävad nähtavaks ja on õnnelikkuse suhtes neutraalsed.
static func set_city(city: Dictionary) -> void:
	var record:=preload("res://scripts/clothing_economy.gd").legacy_population(city,city.get("economy",{}).get("buildings",[]))
	scene_lots=record.get("lots",[])
	scene_population=int(record.get("pop",0))

static func villager_design(app: Dictionary,era: int,seed:=0) -> Dictionary:
	var sex:=str(app.sex)
	var key:=key_of(era,sex)
	var rank:=floori(float(posmod(hash("clothes:%d"%seed),1048576))*maxi(scene_population,1)/1048576.)
	for lot: Dictionary in scene_lots:
		rank-=int(lot.get("count",0))
		if rank<0:
			var issued: Dictionary=lot.get("designs",{})
			if issued.has(key):return issued[key]
			break
	return varied(standard(era,sex),int(app.get("pick",0)))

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
		if mat in ["wool","linen","felt"] and not pool.is_empty() and rng.randf()<0.75:f.c1=pool[rng.randi()%pool.size()]
		elif mat in ["leather","fur","bast"] and not hide.is_empty() and rng.randf()<0.6:f.c1=hide[rng.randi()%hide.size()]
	return d

## Paneb kujunduse selga (eemaldab eelmised riided). Kehal peab olema meta "hc_app".
static func apply(model: Node3D,design: Dictionary) -> void:
	var skeleton:=HC.find_skeleton(model)
	if skeleton==null:return
	var tag:="tailor:"+JSON.stringify(design)
	if str(model.get_meta("hc_outfit",""))==tag:return
	for mesh in model.get_meta("hc_garments",[]):
		if is_instance_valid(mesh):
			mesh.get_parent().remove_child(mesh);mesh.queue_free()
	var app: Dictionary=model.get_meta("hc_app",{"sex":str(design.get("sex","male"))})
	var era:=int(design.get("era",0));var sex:=str(design.get("sex",app.get("sex","male")))
	var added: Array=[];var hidden_tris: Array=[];var hides_hair:=false
	var ids: Array=[]
	for slot in design.get("pieces",{}):
		var piece: Dictionary=design.pieces[slot]
		var v:=variant(era,sex,str(piece.get("id","")))
		if v.is_empty():continue
		ids.append(str(v.id))
		if bool(v.get("hides_hair",false)):hides_hair=true
		var f: Dictionary=piece.get("f",v.get("f",{}))
		for mi in HC.attach(skeleton,DIR+str(v.file),""):
			var role:="main";var over: Variant=null
			for m in v.get("meshes",[]):
				if str(m.name)==str(mi.name):role=str(m.role);over=m.get("over")
			mi.set_surface_override_material(0,material_for(f,role,over))
			mi.name="Tailor_"+str(mi.name)
			added.append(mi)
	ids.sort()
	var cut:=body_cut(skeleton,ids,era,sex)
	if cut!=null:
		HC.paint(cut,app);added.append(cut)
	for mesh in HC.meshes(skeleton):
		if mesh in added:continue
		var n:=str(mesh.name)
		if n=="Body":mesh.visible=cut==null
		elif n.begins_with("Hair_") and n!="Hair_Beard":mesh.visible=not hides_hair
		elif n=="Eyebrows" or n=="Hair_Beard":mesh.visible=true
	model.set_meta("hc_garments",added);model.set_meta("hc_outfit",tag)

## Keha ilma rõivaste alla jäävate kolmnurkadeta (tükkide peitmisandmete ühend). Vahemälus tükkide kaupa.
static func body_cut(skeleton: Skeleton3D,ids: Array,era: int,sex: String) -> MeshInstance3D:
	var body: MeshInstance3D=null
	for c in skeleton.get_children():
		if c is MeshInstance3D and str(c.name)=="Body":body=c
	if body==null or body.mesh==null:return null
	var key:="%s|%s" % [sex,",".join(ids)]
	if not cuts.has(key):
		var hidden: Dictionary={}
		for id in ids:hidden.merge(hide_set(era,sex,str(id)))
		var src: Mesh=body.mesh;var mesh:=ArrayMesh.new()
		for s in src.get_surface_count():
			var arrays: Array=src.surface_get_arrays(s)
			var verts: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var idx: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			var kept:=PackedInt32Array()
			for t in range(0,idx.size(),3):
				var c:=(verts[idx[t]]+verts[idx[t+1]]+verts[idx[t+2]])/3.0
				if not hidden.has(tri_key(c)):kept.append_array([idx[t],idx[t+1],idx[t+2]])
			if kept.is_empty():continue
			arrays[Mesh.ARRAY_INDEX]=kept
			for k in [Mesh.ARRAY_TANGENT]:
				if arrays[k]!=null and arrays[k] is PackedFloat32Array and arrays[k].is_empty():arrays[k]=null
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			mesh.surface_set_material(mesh.get_surface_count()-1,src.surface_get_material(s))
		cuts[key]=mesh
	var mi:=MeshInstance3D.new();mi.name="BodyCut";mi.mesh=cuts[key]
	skeleton.add_child(mi);mi.skin=body.skin;mi.skeleton=NodePath("..")
	for s in body.mesh.get_surface_count():
		var m:=body.get_surface_override_material(s)
		if m!=null and s<mi.mesh.get_surface_count():mi.set_surface_override_material(s,m)
	return mi

static func tri_key(c: Vector3) -> int:
	return (roundi(c.x*1000.0)+4096)+(roundi(c.y*1000.0)+4096)*8192+(roundi(c.z*1000.0)+4096)*67108864

static func hide_set(era: int,sex: String,id: String) -> Dictionary:
	if not hide_sets.has(id):
		var hs: Dictionary={}
		var v:=variant(era,sex,id)
		var raw:=Marshalls.base64_to_raw(str(v.get("hide","")))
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
	if str(f.get("mat",""))in ["wool","linen"]:weave=int(t.get("weave_code",{}).get(str(f.get("weave","plain")),0))
	return {
		"uC1":rgb(c1),"uC2":rgb(str(f.get("c2","#444444"))),"uC3":rgb(str(f.get("c3","#dddddd"))),
		"uPat":int(t.get("pat_code",{}).get(str(f.get("pat","plain")),0)),"uScale":float(f.get("scale",0.06)),"uMat":int(m.get("code",0)),
		"uTrim":int(t.get("trim_code",{}).get(str(f.get("trim","none")),0)),"uTrimW":float(f.get("trimW",0.03)),
		"uT1":rgb(str(f.get("t1","#2f4f73"))),"uT2":rgb(str(f.get("t2","#d9cdb2"))),
		"uStitch":int(t.get("stitch_code",{}).get(str(f.get("stitch","none")),0)),"uStC":rgb(str(f.get("st","#cbb995"))),
		"uExtra":Vector4(extra[0],extra[1],extra[2],extra[3]) if extra is Array and extra.size()==4 else Vector4.ZERO,
		"uFab":Vector4(weave,float(f.get("wear",0.0)),0,0),
	}

static func material_for(f: Dictionary,role:="main",over: Variant=null) -> ShaderMaterial:
	var u: Dictionary
	if role=="metal":u=uniforms(f,str(f.get("metal","bronze")))
	elif role=="over" and over is Dictionary:
		var merged: Dictionary=f.duplicate();merged.merge(over,true);u=uniforms(merged)
	else:u=uniforms(f)
	var key:=var_to_str(u)
	if not materials.has(key):
		var mat:=ShaderMaterial.new();mat.shader=SHADER
		for k in u:mat.set_shader_parameter(k,u[k])
		materials[key]=mat
	return materials[key]
