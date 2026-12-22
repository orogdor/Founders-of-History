extends RefCounted
## Weapons and shields of the first four ages (tools/heritage/attire/arms.py). Looks only: fighting values never change.
const Attire=preload("res://scripts/attire.gd")
const ERA:={"spear_flint":0,"spear_fire":0,"club_wood":0,"mace_stone":0,"axe_stone":0,"knife_flint":0,"sling":0,"bow_self":0,"throw_stone":0,"arrow":0,
	"spear_bronze":1,"axe_bronze":1,"khopesh":1,"mace_bronze":1,"sword_leaf":1,"bow_composite":1,
	"spear_iron":2,"javelin":2,"javelin_bundle":2,"gladius":2,"spatha":2,"axe_bearded":2,"seax":2,"bow_long":2,
	"halberd":3,"bill":3,"poleaxe":3,"arming_sword":3,"falchion":3,"mace_flanged":3,"warhammer":3,"crossbow":3,"lance":3}
## Stone, or painted cloth on the lance.
const FACE:={"spear_flint":["#8a8073",10],"knife_flint":["#a2937c",10],"axe_stone":["#6f7f68",10],"mace_stone":["#8f8a80",13],"throw_stone":["#7f7a70",13],"sling":["#7f7a70",13],"lance":["#e2dac6",0],"arrow":["#cfc6b0",0]}
const WOODS:={"spear_flint":"#a07c50","spear_fire":"#7a5533","club_wood":"#4f3622","mace_stone":"#74512f","axe_stone":"#7d5832","bow_self":"#8a5f36","bow_long":"#a8763f","spear_bronze":"#9a7a52","spear_iron":"#94754e","halberd":"#8d6e49","bill":"#74512f","poleaxe":"#523925","gladius":"#5a3d26","crossbow":"#6d4a2b","lance":"#94754e"}
## Shield shapes offered in each age; the first is the ordinary issue.
const SHIELDS:=[[],["bronze","hide","round"],["oval","round"],["heater","kite","round"]]
const SHIELD_NAMES:={"bronze":"Embossed bronze","hide":"Ox-hide","round":"Round planks","oval":"Long oval","kite":"Kite","heater":"Heater"}
const FIELDS:=["plain","halves","quarters","stripes","rays","swirl","border","chevrons"]
const FIELD_NAMES:={"plain":"One colour","halves":"Halves","quarters":"Quarters","stripes":"Stripes","rays":"Rays","swirl":"Swirl","border":"Border","chevrons":"Chevrons"}
const ISSUE:={"bronze_spearman":"bronze","bronze_axeman":"hide","infantry":"oval","javelinman":"round","man_at_arms":"heater","cavalry":"round","bronze_cavalry":"round","knight":"heater","militia":"hide"}
static var meshes: Dictionary={}
static var sources: Dictionary={}
static var paints: Dictionary={}

static func has(id: String) -> bool:return Attire.enabled and ERA.has(id)
static func offered(era: int,id: String) -> bool:return ERA.get(id,-1)==era and id not in ["arrow","throw_stone","javelin_bundle"]

## Weapons of the same handling that this unit's armourer can issue instead.
static func options(kind: String,era: int) -> Array:
	var arsenal:=preload("res://scripts/weapon_arsenal.gd");var families: Array=[];var out: Array=[]
	for id: String in arsenal.LOADOUTS.get(kind,{}).get("melee",[]):families.append(arsenal.family(id))
	for id: String in ERA:
		if offered(era,id) and arsenal.family(id) in families:out.append(id)
	return out

static func source(name: String) -> Mesh:
	if not sources.has(name):
		var scene: PackedScene=load(Attire.DIR+name+".glb");var node:=scene.instantiate();var found: Mesh=null
		for child in [node]+node.find_children("*","MeshInstance3D",true,false):
			if child is MeshInstance3D:found=child.mesh
		sources[name]=found;node.free()
	return sources[name]

static func moved(mesh: Mesh,at: Transform3D,material: Material) -> ArrayMesh:
	var out:=ArrayMesh.new();var a: Array=mesh.surface_get_arrays(0)
	a[Mesh.ARRAY_VERTEX]=at*(a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var basis:=at.basis.orthonormalized();var normals: PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	for i in normals.size():normals[i]=basis*normals[i]
	a[Mesh.ARRAY_NORMAL]=normals
	if a[Mesh.ARRAY_TANGENT]!=null:
		var t: PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
		for i in range(0,t.size(),4):
			var v:=basis*Vector3(t[i],t[i+1],t[i+2]);t[i]=v.x;t[i+1]=v.y;t[i+2]=v.z
		a[Mesh.ARRAY_TANGENT]=t
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);out.surface_set_material(0,material);return out

static func vec(hex: String) -> Vector3:
	var c:=Color(hex);return Vector3(c.r,c.g,c.b)

static func base_material(era: int) -> ShaderMaterial:
	var m:=ShaderMaterial.new();m.shader=Attire.SHADER;Attire.maps(m);m.set_shader_parameter("uMud",0.);m.set_shader_parameter("uWear",.16)
	m.set_shader_parameter("uMetal",vec(["#b6935c","#b6935c","#8f959b","#b2b8bd"][era]));m.set_shader_parameter("uCord",vec("#b79f74"));m.set_shader_parameter("uStrap",vec("#5f3e26"));m.set_shader_parameter("uTuft",vec("#6a523c"));return m

## A weapon seated in the hand, as the arsenal's own meshes are.
static func weapon(id: String,grip: Transform3D,hand: String) -> ArrayMesh:
	var key:=id+hand
	if not meshes.has(key):
		var m:=base_material(ERA[id]);var face: Array=FACE.get(id,["#c9b48c",0])
		m.set_shader_parameter("uC1",vec(face[0]));m.set_shader_parameter("uC2",vec("#d8cfb8"));m.set_shader_parameter("uLayer",face[1]);m.set_shader_parameter("uWood",vec(WOODS.get(id,"#7a5633")))
		if id=="bow_composite":m.set_shader_parameter("uStrap",vec("#7a5a38"))
		meshes[key]=moved(source("arm_"+id),grip,m)
	return meshes[key]

## Bow tips in weapon space, for the drawn string.
const TIPS:={"bow_self":[.82,-.16],"bow_composite":[.62,-.02],"bow_long":[.95,-.17]}

# ------------------------------------------------------------------ shields
static func clean_shield(era: int,spec: Variant) -> Dictionary:
	var out: Dictionary={}
	if not spec is Dictionary or era<1 or era>3:return out
	if str(spec.get("shape","")) in SHIELDS[era]:out.shape=str(spec.shape)
	if str(spec.get("field","")) in FIELDS:out.field=str(spec.field)
	if str(spec.get("mark","")) in Attire.BADGES:out.mark=str(spec.mark)
	for k in ["c1","c2","c3"]:
		if Attire.is_colour(spec.get(k)):out[k]=spec[k]
	return out

static func shield(kind: String,era: int,team: int,draft: Dictionary) -> MeshInstance3D:
	var spec: Dictionary=draft.get("attire",{}).get("shield",{})
	var shape:=str(spec.get("shape",""))
	if shape.is_empty():
		shape=str(draft.get("shield",""))
		if shape not in SHIELDS[era]:shape=str(ISSUE.get(kind,"round"))
	var dye:="#"+Attire.livery(preload("res://scripts/match_setup.gd").tint(team)).to_html(false)
	var c1:=str(spec.get("c1",dye));var c2:=str(spec.get("c2","#d8c39a"));var c3:=str(spec.get("c3","#e8d9b0"))
	var field:=str(spec.get("field",{"bronze_axeman":"plain","cavalry":"quarters","bronze_cavalry":"rays","knight":"halves","infantry":"swirl","javelinman":"rays","man_at_arms":"halves"}.get(kind,"plain")))
	var mark:=str(spec.get("mark",{"sun":"ring","wing":"chevron","knot":"cross"}.get(str(draft.get("shield_mark",draft.get("armour_mark",""))),"none")))
	var key:="%s:%s:%s:%s:%s:%s"%[shape,c1,c2,c3,field,mark]
	if not paints.has(key):
		var m:=base_material(era)
		m.set_shader_parameter("uC1",vec(c1) if shape!="bronze" else vec("#b6935c"));m.set_shader_parameter("uC2",vec(c2));m.set_shader_parameter("uBadgeC",vec(c3))
		m.set_shader_parameter("uLayer",{"bronze":7,"hide":4}.get(shape,15));m.set_shader_parameter("uField",0 if shape=="bronze" else FIELDS.find(field)+1);m.set_shader_parameter("uBadge",int(Attire.BADGES[mark]))
		m.set_shader_parameter("uHideFace",1. if shape=="hide" else 0.);paints[key]=m
	var node:=MeshInstance3D.new();node.name="ArmorialShield";node.mesh=source("arm_shield_"+shape);node.material_override=paints[key];return node
