extends RefCounted
## HumanCreatori inimesed mängus: Quaterniuse baaskeha (CC0) + kulmud, soeng, habe ja ajastu riided
## samal luustikul. Kasutab scripts/human_factory.gd (Humans.create, dress, dress_soldier).
##
## Failid: res://assets/people/hc/
##   base/base_<sugu>.glb, base/eyebrows_<sugu>.glb   keha (+ silmad) ja kulmud
##   hair/<soeng>.glb                                  soengud ja habe
##   outfits/<riietus>_<sugu>.glb                      riided; "BodyCut" asendab keha (kaetud kolmnurgad eemaldatud)
##   outfits/textures/<materjal>_<n>.jpg               riiete tekstuurivariandid
##   animations/hc_<sugu>.glb                          liigutusteek (tools/hc_anims.py)
## Võrkude nimed: "Helmet" peidab juuksed, habeme ja kulmud; "Hat" peidab soengu (habe jääb);
## "Shield" on kilp vasakul käel (ainult sõduritel nähtav).

const Paint=preload("res://scripts/character_paint.gd")
const DIR:="res://assets/people/hc/"
const CHILD_SCALE:=0.62
const CHILD_HEAD:=1.28

## Ajastu (0 kiviaeg, 1 pronksiaeg, 2 rauaaeg) -> riietuse valik soo järgi. Hilisematel ajastutel riideid veel pole.
const ERA_OUTFITS:=[
	{"male":["stone_hunter"],"female":["stone_hunter"]},
	{"male":["bronze_age"],"female":["bronze_age","greek_dress"]},
	{"male":["iron_light"],"female":["iron_dress"]},
]
## Väeliik -> riietus (mehed). Puuduvatel väeliikidel jääb sõduri senine mudel.
const UNIT_OUTFITS:={
	"scout":"stone_hunter","militia":"stone_hunter","stone_guard":"stone_hunter","slinger":"stone_hunter",
	"spearman":"stone_hunter","axeman":"stone_hunter","archer":"stone_hunter",
	"bronze_spearman":"greek_heavy","bronze_axeman":"greek_light","bronze_archer":"bronze_age","chariot":"greek_heavy",
	"bronze_cavalry":"iron_light","infantry":"iron_heavy","cavalry":"iron_heavy","iron_archer":"iron_light",
	"javelinman":"iron_light","battering_ram":"iron_light","siege_tower":"iron_light",
}

## The explorer wears the everyday outfit of the realm's current era.
static func scout_outfit(era:int)->String:
	return str(ERA_OUTFITS[clampi(era,0,ERA_OUTFITS.size()-1)].male[0])

const HAIR_STYLES:={"male":["hair_buzzed","hair_simpleparted"],"female":["hair_buzzedfemale","hair_buns","hair_long"]}
## Materjali nimi glTF-is -> tekstuurivariantide arv.
const OUTFIT_TEX:={
	"fur":4,"fur_light":3,"leather":3,"boot":3,"wool":4,"trim":3,"cord":3,"bronze":2,"shoe":3,
	"wool_hem":4,"bronze_disc":2,"linen":4,"linen_hem":4,"felt":3,"pelte":2,
	"bronze_armor":2,"crest":3,"aspis":3,"pteruges":2,
	"trousers":3,"apron":3,"shawl":3,"spiral":2,"mail":2,"iron":2,"shield_round":3,
}
## Materjalid, mis kasutavad teise materjali variandi numbrit (värvid klapivad).
const OUTFIT_TEX_LINK:={"wool_hem":"wool","bronze_disc":"bronze","linen_hem":"linen"}
const SHIELD_MATERIALS:=["shield_round","aspis"]
## Mängu valgus (ACES) teeb naha heledamaks kui HumanCreatoris: toon veidi tumedamaks.
const FACE_MARKS={"male":preload("res://assets/people/hc/base/face_marks_male.png"),"female":preload("res://assets/people/hc/base/face_marks_female.png")}
const SKIN_GAIN:=0.8
const SKIN_TONES:=["#dcae8d","#d9a988","#cf9c7b","#c48d6a","#b57d5c","#a8704f","#8a5538"]
const HAIR_COLORS:=["#151110","#2a1d15","#3f2a1c","#5c3f27","#7d5a36","#a8814e","#c9a66c","#7a2f16","#a3471f","#8c8c8c","#cfcfca"]

static var scenes: Dictionary={}
static var textures: Dictionary={}
static var materials: Dictionary={}

static func enabled() -> bool:
	if OS.get_environment("FOH_NO_HC")!="":return false   # võrdluseks vana MPFB2 süsteemiga
	return ResourceLoader.exists(base_path("male")) and ResourceLoader.exists(base_path("female"))

## Jalalaba luu skaala (laius, pikkus, kõrgus): naine 26->23,5 cm pikk, 11,4->9,4 cm lai; mees veidi kitsam.
const FOOT_SCALE:={"female":Vector3(0.82,0.9,1.0),"male":Vector3(0.92,0.97,1.0)}

static func base_path(sex: String) -> String:
	return DIR+"base/base_%s.glb" % sex

static func anim_path(sex: String) -> String:
	return DIR+"animations/hc_%s.glb" % sex

static func outfit_path(id: String,sex: String) -> String:
	return DIR+"outfits/%s_%s.glb" % [id,sex]

static func packed(path: String) -> PackedScene:
	if not scenes.has(path):scenes[path]=load(path) if ResourceLoader.exists(path) else null
	return scenes[path]

static func sex_of(body: String) -> String:
	return "female" if body in ["woman","girl"] else "male"

static func is_child(body: String) -> bool:
	return body in ["boy","girl"]

## Püsiv välimus inimese seemnest (sama seeme -> sama inimene).
static func appearance(body: String,seed: int) -> Dictionary:
	var rng:=RandomNumberGenerator.new();rng.seed=absi(hash("hc:%d" % seed))
	var sex:=sex_of(body);var child:=is_child(body)
	var a:={"sex":sex,"child":child}
	# laius (x,z) seotud pikkusega: sõltumatu laius tegi osa inimesi lühikeseks ja jämedaks (paksud jalad, laiad puusad, suured jalalabad)
	a.height=rng.randf_range(0.94,1.05);a.build=a.height*rng.randf_range(0.97,1.04);a.head=rng.randf_range(0.97,1.04)
	a.skin=SKIN_TONES[rng.randi()%SKIN_TONES.size()]
	a.hair=HAIR_COLORS[rng.randi()%(HAIR_COLORS.size()-(2 if child else 0))]
	var styles: Array=HAIR_STYLES[sex]
	a.hair_style="" if (sex=="male" and rng.randf()<0.12) else str(styles[rng.randi()%styles.size()])
	a.beard=sex=="male" and not child and rng.randf()<0.45
	var tex:={}
	for m in OUTFIT_TEX:
		if not OUTFIT_TEX_LINK.has(m):tex[m]=rng.randi()%int(OUTFIT_TEX[m])
	a.tex=tex;a.shade=rng.randf_range(0.9,1.06)
	a.pick=rng.randi()
	return a

## Riietus ajastu järgi ("" = alusriided).
static func era_outfit(app: Dictionary,era: int) -> String:
	if era<0 or era>=ERA_OUTFITS.size():return ""
	var list: Array=ERA_OUTFITS[era][app.sex]
	return str(list[int(app.pick)%list.size()])

const PERIOD_HAIR:={
	"male":[["mh_short_messy","mh_curly_long"],["mh_short_messy","mh_curly_long"],["mh_short03","mh_curly_long"],["mh_bob_page","mh_curly_long"],["mh_bob_page","mh_short03"],["mh_short03","mh_short_messy"],["mh_short03","mh_short_messy"]],
	"female":[["mh_braid","mh_ponytail"],["mh_braid","mh_bun_braid"],["mh_braid","mh_curly_long"],["mh_bun_braid","mh_braid"],["mh_bun_braid","mh_curly_long"],["mh_bun_braid","mh_ponytail"],["mh_short_messy","mh_ponytail"]]
}

static func groom(model: Node3D,era: int,design: Dictionary={}) -> void:
	var app: Dictionary=model.get_meta("hc_app")
	if preload("res://scripts/attire.gd").on(era):
		groom_heritage(model,app,preload("res://scripts/hairdo.gd").pick(app,era,design));return
	var pick:=int(app.pick)
	var sex:=str(app.sex)
	var style:=str(app.hair_style)
	var hair_cut:=posmod(hash([pick,"parting"]),10)
	var facial:=posmod(hash([pick,"whiskers"]),6)
	var beard: String="hair_beard" if app.beard else ""
	if hair_cut>=4 and not style.is_empty():
		style="fitted/"+str(PERIOD_HAIR[sex][clampi(era,0,6)][hair_cut%2])+"_"+sex
	if app.beard and facial>=2:
		beard="fitted/"+("mh_moustache" if era>=4 and facial%2==0 else "mh_beard_goatee")+"_male"
	var tag:=style+"|"+beard
	if model.get_meta("groom_style","")==tag:return
	var skeleton:=find_skeleton(model)
	for mesh in model.get_meta("groom_meshes",[]):
		skeleton.remove_child(mesh);mesh.queue_free()
	var added: Array=[]
	for cut in [style,beard]:
		if cut.is_empty():continue
		for mesh in attach(skeleton,DIR+"hair/"+cut+".glb",""):
			if cut==beard:mesh.name="Hair_Beard"
			mesh.set_meta("groom_paint",Paint.groom_paint_name(cut,sex))
			paint(mesh,app)
			added.append(mesh)
	model.set_meta("groom_style",tag);model.set_meta("groom_meshes",added)
	# Reevaluate cap/helmet occlusion even if the clothes stayed the same.
	if model.has_meta("hc_outfit"):model.remove_meta("hc_outfit")

static func groom_heritage(model: Node3D,app: Dictionary,cut: Array) -> void:
	var tag:="h:"+str(cut[0])+"|"+str(cut[1])
	if model.get_meta("groom_style","")==tag:return
	var skeleton:=find_skeleton(model)
	for mesh in model.get_meta("groom_meshes",[]):
		skeleton.remove_child(mesh);mesh.queue_free()
	var added: Array=[]
	for i in 2:
		if str(cut[i]).is_empty():continue
		var file:="hair_%s_%s"%[cut[0],app.sex] if i==0 else "beard_"+str(cut[1])
		for mesh in preload("res://scripts/attire.gd").hang(skeleton,file+".glb",.24):
			mesh.name="Hair_New" if i==0 else "Hair_Beard"
			mesh.set_surface_override_material(0,preload("res://scripts/hairdo.gd").material(str(app.hair)))
			mesh.set_meta("heritage_hair",true);added.append(mesh)
	model.set_meta("groom_style",tag);model.set_meta("groom_meshes",added)
	if model.has_meta("hc_outfit"):model.remove_meta("hc_outfit")

## Loob keha sõlme (nimega "Body"), mille all on Armature/Skeleton3D. Skaala: meetrid / caller_scale.
static func build(body: String,seed: int,caller_scale: float,neutral:=false) -> Node3D:
	var app:=appearance(body,seed)
	if neutral:app.height=1.0;app.build=1.0;app.head=1.0   # sõdurid: käed peavad jõudma relvani
	var scene:=packed(base_path(app.sex))
	if scene==null:return null
	var model: Node3D=scene.instantiate();model.name="Body"
	var age:=CHILD_SCALE if app.child else 1.0
	model.scale=Vector3(app.build,app.height,app.build)*(age/caller_scale)
	var skeleton:=find_skeleton(model)
	if skeleton==null:
		model.free();return null
	for brows in attach(skeleton,DIR+"base/eyebrows_%s.glb" % app.sex,""):
		brows.mesh=preload("res://scripts/portrait_fit.gd").brows(brows.mesh,app)
		brows.set_meta("groom_paint","eyebrows_"+str(app.sex))
	model.set_meta("hc_app",app)
	var head:=skeleton.find_bone("Head")
	if head<0:head=skeleton.find_bone("head")
	if head>=0:skeleton.set_bone_pose_scale(head,Vector3.ONE*float(app.head)*(CHILD_HEAD if app.child else 1.0))
	# HC kehade jalalabad on liiga suured (naisel 26 x 11 cm): luu teljed X = laius, Y = pikkus (varvaste poole), Z = kõrgus
	var foot_scale: Vector3=FOOT_SCALE[app.sex]
	for bone in ["foot_l","foot_r"]:
		var fb:=skeleton.find_bone(bone)
		if fb>=0:skeleton.set_bone_pose_scale(fb,foot_scale)
	for mesh in meshes(skeleton):paint(mesh,app)
	return model

## Paneb riietuse selga (eemaldab eelmise). shield: kas kilp on nähtav. team>=0: kilp meeskonna värvi.
static func dress(model: Node3D,outfit: String,shield:=false,team:=-1) -> void:
	var skeleton:=find_skeleton(model)
	if skeleton==null:return
	if str(model.get_meta("hc_outfit",""))==outfit+":%s:%d" % [shield,team]:return
	for mesh in model.get_meta("hc_garments",[]):
		if is_instance_valid(mesh):
			mesh.get_parent().remove_child(mesh);mesh.queue_free()
	var app: Dictionary=model.get_meta("hc_app")
	var added: Array=[]
	if outfit!="":added=attach(skeleton,outfit_path(outfit,app.sex),"")
	for mesh in added:
		paint(mesh,app,team)
		if str(mesh.name) in ["Shield","Aspis","Pelte"]:mesh.visible=shield
	model.set_meta("hc_garments",added);model.set_meta("hc_outfit",outfit+":%s:%d" % [shield,team])
	var names: Dictionary={}
	for mesh in added:names[str(mesh.name)]=true
	for mesh in meshes(skeleton):
		if mesh in added:continue
		var n:=str(mesh.name)
		if n=="Body":mesh.visible=not names.has("BodyCut")
		elif n=="Eyebrows":mesh.visible=not names.has("Helmet")
		elif n=="Hair_Beard":mesh.visible=not names.has("Helmet")
		elif n.begins_with("Hair_"):mesh.visible=not (names.has("Helmet") or names.has("Hat"))

## Lisab .glb faili nahastatud võrgud luustikule. Tagastab lisatud võrgud.
static func attach(skeleton: Skeleton3D,path: String,_unused: String) -> Array:
	var scene:=packed(path)
	if scene==null:
		push_warning("HumanCreator: puudub "+path);return []
	var inst: Node=scene.instantiate();var out: Array=[]
	for node in all_children(inst):
		if node is MeshInstance3D:out.append(node)
	for mi in out:
		var skin: Skin=mi.skin
		mi.get_parent().remove_child(mi);mi.owner=null
		skeleton.add_child(mi);mi.transform=Transform3D.IDENTITY;mi.skin=skin;mi.skeleton=NodePath("..")
	inst.free()
	return out

## Materjalid: nahk ja juuksed toonitakse, riietel valitakse tekstuurivariant. Koopiad jagatakse inimeste vahel.
static func portrait_variant(app: Dictionary) -> int:
	# Leave creases off children. Silver-haired adults have one of two
	# weathered complexions. Hair, eyes and freckles vary independently.
	var tone:=posmod(hash([int(app.pick),"portrait"]),4)
	if app.child:return tone
	return 4+tone%2 if app.hair in ["#8c8c8c","#cfcfca"] else tone

static func paint(mesh: MeshInstance3D,app: Dictionary,team:=-1) -> void:
	if mesh.mesh==null or mesh.has_meta("heritage_hair"):return
	var n:=str(mesh.name).to_lower()
	var role:="keep"
	if n=="body" or n=="bodycut":role="skin"
	elif n.contains("eye") and not n.contains("brow"):role="eyes"
	elif n.contains("hair") or n.contains("brow") or n.contains("beard"):role="hair"
	for s in mesh.mesh.get_surface_count():
		var mat:=mesh.get_active_material(s)
		if not mat is BaseMaterial3D:continue
		var mname:=str(mat.resource_name)
		var key:="";var color:=Color.WHITE;var tex: Texture2D=null
		var finish_path := ""
		if role=="skin":
			color=Color(str(app.skin))*SKIN_GAIN
			color.a=1.0
			key="skin:%s:%d:%s" % [app.skin,portrait_variant(app),app.child]
		elif role=="hair":
			color=Color(str(app.hair))
			key="hair:%s:%s:%s" % [app.hair,n.contains("brow"),n.contains("brow") and app.child]
			key+=":"+str(mesh.get_meta("groom_paint",""))
		elif role=="eyes":
			key="iris:%d" % posmod(int(app.pick),Paint.IRIS.size())
		elif role=="keep" and OUTFIT_TEX.has(mname):
			var vkey: String=OUTFIT_TEX_LINK.get(mname,mname)
			var v:=int(app.tex.get(vkey,0))%int(OUTFIT_TEX[mname])
			finish_path=DIR+"outfits/textures/%s_%d" % [mname,v]
			tex=texture(finish_path+".jpg")
			var sh:=snappedf(float(app.shade),0.02);color=Color(sh,sh,sh)
			if team>=0 and mname in SHIELD_MATERIALS:
				color=preload("res://scripts/wardrobe_issue.gd").pigment(preload("res://scripts/match_setup.gd").tint(team)).lerp(Color("bfb49a"),0.22)
			key="%s:%d:%s" % [mname,v,color.to_html(false)]
		else:continue
		key="%d:%s" % [mat.get_instance_id(),key]
		if not materials.has(key):
			if role=="skin":
				var painted_skin:=ShaderMaterial.new()
				painted_skin.shader=Paint.SKIN_SHADER
				painted_skin.set_shader_parameter("skin_map",Paint.SKIN[app.sex])
				Paint.Relief.bind_shader(painted_skin,Paint.SKIN[app.sex],&"skin_height",Paint.ROOT+"skin_"+str(app.sex)+".webp")
				painted_skin.set_shader_parameter("complexion",Vector3(color.r,color.g,color.b))
				painted_skin.set_shader_parameter("face_marks",FACE_MARKS[app.sex])
				painted_skin.set_shader_parameter("face_variant",float(portrait_variant(app)))
				painted_skin.set_shader_parameter("portrait_wash",preload("res://assets/painted/people/portrait_wash.svg"))
				painted_skin.set_shader_parameter("young_face",bool(app.child))
				if mat.normal_texture!=null:
					painted_skin.set_shader_parameter("skin_normal",mat.normal_texture)
					painted_skin.set_shader_parameter("has_skin_normal",true)
				painted_skin.set_shader_parameter("brush",Paint.SWATCHES.cloth)
				materials[key]=painted_skin
			elif role=="eyes":
				materials[key]=Paint.eye(int(app.pick))
			elif role=="hair":
				materials[key]=Paint.hair(mat,color,n.contains("brow"),bool(app.child),str(mesh.get_meta("groom_paint","")))
			elif tex!=null:
				var variant:=int(app.tex.get(OUTFIT_TEX_LINK.get(mname,mname),0))
				materials[key]=Paint.garment(mname,tex,texture(finish_path+"_height.png"),color,variant)
			else:
				var copy: BaseMaterial3D=mat.duplicate()
				copy.albedo_color=color
				copy.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
				copy.roughness=0.92
				copy.metallic_specular=0.19
				materials[key]=copy
		mesh.set_surface_override_material(s,materials[key])


static func texture(path: String) -> Texture2D:
	if not textures.has(path):textures[path]=load(path) if ResourceLoader.exists(path) else null
	return textures[path]

static func meshes(node: Node) -> Array:
	var out: Array=[]
	for c in all_children(node):
		if c is MeshInstance3D:out.append(c)
	return out

static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:return node
	for child in node.get_children():
		var r:=find_skeleton(child)
		if r!=null:return r
	return null

static func all_children(node: Node) -> Array:
	var out: Array=[]
	for child in node.get_children():
		out.append(child);out.append_array(all_children(child))
	return out
