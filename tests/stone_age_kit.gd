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
	Tailor.data()
	for kind: String in ["scout","militia","stone_guard","slinger","spearman","axeman","archer"]:
		var design: Dictionary=Tailor.Wardrobe.military(kind,0,Color.RED)
		var ids: Array=[]
		for slot: String in design.pieces:
			var id:=str(design.pieces[slot].id)
			ids.append(id)
			check(not Tailor.variant(0,"male",id).is_empty(),"%s piece %s exists"%[kind,id])
		check(ids.has("0_male_kael_0"),"%s wears bone beads"%kind)
		var trimmed:=0
		for slot: String in design.pieces:
			if str(design.pieces[slot].f.get("trim","none"))!="none":trimmed+=1
		check(trimmed>=2,"%s pieces carry edging (%d)"%[kind,trimmed])
		var heads:=0
		var outers:=0
		for slot: String in design.pieces:
			var v:=Tailor.variant(0,"male",str(design.pieces[slot].id))
			var s:=str(v.get("slot",slot))
			if s in ["head","pea"]:heads+=1
			if s in ["outer","ule"]:outers+=1
		check(heads<=1 and outers<=1,"%s wears one head piece and one cape at most (%d, %d)"%[kind,heads,outers])
	var elite: Dictionary=Tailor.Wardrobe.military("archer",0,Color.RED,"standard","elite")
	check(str(elite.pieces.stone_hide_tunic.f.trim)=="zigzag","picked troops get an ochre zigzag border")
	check(Tailor.Wardrobe.military("infantry",2,Color.RED).pieces.size()>0 and not Tailor.Wardrobe.military("infantry",2,Color.RED).pieces.has("stone_kael"),"later eras are untouched")
	for id: String in ["spear_flint","spear_fire","club_wood","mace_stone","axe_stone","knife_flint"]:
		var mesh:=Arsenal.static_mesh(id,"R","")
		check(mesh!=null and mesh.get_surface_count()>0,"%s builds"%id)
	print("STONE_AGE_KIT checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)
