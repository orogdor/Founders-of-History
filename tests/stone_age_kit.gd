extends SceneTree
## Stone Age kit: richer hides, ornaments that exist for the era, no clash
## with hoods or capes, and the new stone weapons build.
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Arsenal=preload("res://scripts/weapon_arsenal.gd")

var failures:=0
var checks:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func _initialize() -> void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	Tailor.data()
	for kind: String in ["scout","militia","stone_guard","slinger","spearman","axeman","archer"]:
		var design: Dictionary=Tailor.Wardrobe.military(kind,0,Color.RED)
		var ids: Array=[]
		for slot: String in design.pieces:
			var id:=str(design.pieces[slot].id)
			ids.append(id)
			check(not Tailor.variant(0,"male",id).is_empty(),"%s piece %s exists"%[kind,id])
		check(ids.has("0_male_kael_0"),"%s wears bone beads"%kind)
		check(ids.has("stone_hide_trousers_male"),"%s wears hide trousers, not a skirt"%kind)
		check(not ids.has("stone_hide_tunic_male") and not ids.has("stone_hide_loincloth_male"),"%s no longer wears the long tunic or loincloth"%kind)
		check(ids.has("stone_hide_jerkin_male") or ids.has("mil_hide_armor_male") or ids.has("mil_team_tunic_male"),"%s has a jerkin or hide armour"%kind)
		var team_coloured:=false
		for slot: String in design.pieces:
			if str(design.pieces[slot].f.get("c1",""))=="#"+preload("res://scripts/wardrobe_issue.gd").pigment(Color.RED).to_html(false):team_coloured=true
		check(team_coloured,"%s shows the team colour"%kind)
		var heads:=0
		var outers:=0
		for slot: String in design.pieces:
			var v:=Tailor.variant(0,"male",str(design.pieces[slot].id))
			var s:=str(v.get("slot",slot))
			if s in ["head","pea"]:heads+=1
			if s in ["outer","ule"]:outers+=1
		check(heads<=1 and outers<=1,"%s wears one head piece and one cape at most (%d, %d)"%[kind,heads,outers])
	var elite: Dictionary=Tailor.Wardrobe.military("archer",0,Color.RED,"standard","elite")
	check(str(elite.pieces.stone_hide_jerkin.f.trim)=="band","picked troops get a darker leather border")
	# The cut-to-body pieces exist and carry the body's own skin.
	for id: String in ["stone_hide_jerkin","stone_hide_trousers","stone_fur_mantle","stone_hide_belt"]:
		var v:=Tailor.variant(0,"male",id+"_male")
		check(not v.is_empty(),"%s is registered"%id)
		var scene: PackedScene=load(Tailor.DIR+str(v.get("file","")))
		var inst:=scene.instantiate() if scene!=null else null
		var mi: MeshInstance3D=inst.find_children("*","MeshInstance3D",true,false)[0] if inst!=null else null
		check(mi!=null and mi.skin!=null and mi.mesh.get_surface_count()==1,"%s is a skinned mesh"%id)
		if inst!=null:inst.free()
	check(Tailor.Wardrobe.military("infantry",2,Color.RED).pieces.size()>0 and not Tailor.Wardrobe.military("infantry",2,Color.RED).pieces.has("stone_kael"),"later eras are untouched")
	for id: String in ["spear_flint","spear_fire","club_wood","mace_stone","axe_stone","knife_flint"]:
		var mesh:=Arsenal.static_mesh(id,"R","")
		check(mesh!=null and mesh.get_surface_count()>0,"%s builds"%id)
	print("STONE_AGE_KIT checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)
