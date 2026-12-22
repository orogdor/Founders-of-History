extends SceneTree
## Helmets and hats that hide the hair are drawn in around the bare scalp:
## narrower than before, never inside the head, brim height unchanged.
const Factory=preload("res://scripts/human_factory.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Rig=preload("res://scripts/human_rig.gd")
const Fit=preload("res://scripts/head_fit.gd")

var failures:=0
var checks:=0

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)

func points(mesh: Mesh) -> PackedVector3Array:
	var result:=PackedVector3Array()
	for s in mesh.get_surface_count():result.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	return result

func _initialize() -> void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	for sex: String in ["male","female"]:
		var model: Node3D=Factory.create("man" if sex=="male" else "woman",2,"",1,0,"infantry","standard","standard",{})
		root.add_child(model)
		var body:=Tailor.scalp_mesh(Rig.find_skeleton(model))
		check(body!=null,"%s body mesh found"%sex)
		var profile:=Fit.scalp(body,sex)
		var narrowed:=0
		for id: String in Tailor.Wardrobe.fitted:
			var v: Dictionary=Tailor.Wardrobe.fitted[id]
			if id.begins_with("h_") or str(v.get("slot",""))!="head" or not id.ends_with("_"+sex) or not bool(v.get("hides_hair",false)):continue
			var scene: Node=(load(Tailor.DIR+str(v.file)) as PackedScene).instantiate()
			for mi: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
				var before:=points(mi.mesh)
				var fitted:=Fit.fit(mi.mesh,"test|%s|%s"%[id,mi.name],body,sex)
				var after:=points(fitted)
				check(after.size()==before.size(),"%s keeps its vertices"%id)
				var lo_b:=Vector3(9,9,9);var hi_b:=-lo_b;var lo_a:=lo_b;var hi_a:=hi_b
				for p in before:lo_b=lo_b.min(p);hi_b=hi_b.max(p)
				for p in after:lo_a=lo_a.min(p);hi_a=hi_a.max(p)
				check(is_equal_approx(lo_a.y,lo_b.y) and is_equal_approx(hi_a.y,hi_b.y),"%s keeps its height"%id)
				if hi_a.x-lo_a.x<(hi_b.x-lo_b.x)*.97:narrowed+=1
				# Between the ears and the crown nothing may sit closer than the scalp.
				var inside:=0
				for i in after.size():
					var p:=after[i]
					if p.y<float(profile.top)-.10 or p.y>float(profile.top)-.025:continue
					var scalp_r:=Fit.scalp_radius(profile,p)
					var r:=Vector2(p.x-float(profile.cx),p.z-float(profile.cz)).length()
					var r_before:=Vector2(before[i].x-float(profile.cx),before[i].z-float(profile.cz)).length()
					if scalp_r>.02 and r<scalp_r*.995 and r<r_before-.0005:inside+=1
				check(inside<=after.size()/100,"%s stays outside the scalp (%d)"%[id,inside])
			scene.free()
		check(narrowed>=5,"%s helmets and hats are narrower (%d)"%[sex,narrowed])
		model.free()
	print("HEAD_FIT checks=%d failures=%d"%[checks,failures])
	quit(1 if failures>0 else 0)
