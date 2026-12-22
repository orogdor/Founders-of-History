extends SceneTree
## godot --headless --path . -s tests/armour_relief.gd
## Refit the same live model as the designer, not only a catalogue lookup.
const Humans=preload("res://scripts/human_factory.gd")
const Rules=preload("res://scripts/wardrobe_issue.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Rack=preload("res://scripts/equipment_fitting.gd")
const Art=preload("res://scripts/armour_relief.gd")
const KINDS:=["scout","bronze_axeman","infantry","man_at_arms","pikeman","line_infantry","modern_infantry"]
var checks:=0
var failures:=0
var max_faces:=0

func check(ok: bool,reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",reason)

func _initialize() -> void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func crest_of(actor: Node3D,kit: Dictionary) -> MeshInstance3D:
	var crest: MeshInstance3D
	var seen_mark:=false
	var head:=str(kit.head)+"_male"
	for piece: MeshInstance3D in actor.get_node("Body").get_meta("hc_garments",[]):
		var id:=str(piece.get_meta("tailor_piece",""))
		if id.is_empty():continue
		var shader:=piece.get_surface_override_material(0) as ShaderMaterial
		if shader==null:continue
		var controls: Variant=shader.get_shader_parameter("uDevice")
		if not controls is Vector4:continue
		if id==head:
			crest=piece.get_node_or_null("Crest") as MeshInstance3D
			check(controls.w==Art.CRESTS.find(kit.crest),"Brow motif "+head)
			check(piece.get_child_count()==1,"Single silhouette "+head)
			if crest!=null:
				check(crest.skin==piece.skin and crest.get_node_or_null(crest.skeleton)==piece.get_parent(),"Head binding "+head)
		elif controls.y==Art.DEVICES.find(kit.armour_mark):
			seen_mark=true
			check(shader.get_shader_parameter("armour_plates")!=null,"Device atlas "+id)
	check(seen_mark,"Visible garment receives motif "+str(kit))
	return crest

func inspect(crest: MeshInstance3D,head: String) -> void:
	var mesh:=crest.mesh
	var arrays:=mesh.surface_get_arrays(0)
	var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var valid:=positions.size()>0 and joints.size()==positions.size()*4 and weights.size()==joints.size()
	if valid:
		for i in positions.size():
			var joint:=joints[i*4]
			if weights[i*4]!=1. or str(crest.skin.get_bind_name(joint)).to_lower()!="head" or not positions[i].is_finite():
				valid=false;break
	check(valid,"Every added vertex follows the head "+head)
	max_faces=maxi(max_faces,positions.size()/3)
	check(mesh.get_surface_count()==1 and positions.size()<=3*240,"Draw and triangle budget "+head)
	check(mesh.get_aabb().end.y<2.10 and mesh.get_aabb().position.y>1.61,"Fits portrait "+head)

func check_military_fit() -> void:
	for id: String in ["mil_team_tunic_male","mil_mail_hauberk_male"]:
		var original:=Tailor.hide_set(3,"male",id)
		var tested:=original.duplicate()
		Art.overlap_cuffs([id],tested)
		check(tested.size()<original.size() and tested.size()>.80*original.size(),"Sleeve has a narrow overlap "+id)
		for key: int in original:
			if tested.has(key):continue
			check(absi((key & 8191)-4096)>410,"Preserve all core coverage")
	var civilian:=Tailor.hide_set(3,"male","med_linen_shirt_male").duplicate()
	var copy:=civilian.duplicate()
	Art.overlap_cuffs(["med_linen_shirt_male"],copy)
	check(copy==civilian,"Do not change civilian masking")
	var cuts:=["mil_plate_carrier_male","mil_camo_jacket_male"]
	check(Art.layer_order(cuts[0],cuts).is_empty() and cuts.size()==2,"Carrier is visible over the jacket")
	var cape:=Tailor.Wardrobe.military("spearman",0,Color.WHITE,"standard","standard",{"armour_mark":"wing"})
	check(cape.pieces.stone_fur_vest.f.armour_site==8,"Existing fur cape keeps its device below the overlap")

func run() -> void:
	Tailor.data()
	check_military_fit()
	for era in KINDS.size():
		var kind: String=KINDS[era]
		var actor:=Humans.create("man",era,"",380,0,kind)
		root.add_child(actor)
		check(actor.find_children("Crest","MeshInstance3D",true,false).is_empty(),"Old kit has no silhouette "+kind)
		for index in Rules.CAPS[era].size():
			var head: String=Rules.CAPS[era][index]
			for i in range(1,Art.CRESTS.size()):
				var base:={"head":head,"body":Rules.ARMOUR[era][(i+index)%Rules.ARMOUR[era].size()]}
				var kit:=base.duplicate()
				kit.crest=Art.CRESTS[i];kit.armour_mark=Art.DEVICES[i]
				check(Rules.clean(kind,kit)==kit,"Stable design fields "+kind)
				check(Rules.pattern_cost(kind,kit)==Rules.pattern_cost(kind,base),"Decoration has no cost "+kind)
				actor.set_meta("human_kit",kit)
				Humans.dress(actor,era)
				var crest:=crest_of(actor,kit)
				check(crest!=null,"Live crest "+head)
				if crest==null:continue
				inspect(crest,head)
				var geometry:=crest.mesh
				var tint:=crest.material_override
				kit.edging="undyed"
				Humans.dress(actor,era)
				var changed:=crest_of(actor,kit)
				check(changed==crest and changed.mesh==geometry and changed.material_override!=tint,"Recolour without duplicate "+head)
				kit.erase("crest")
				Humans.dress(actor,era)
				check(actor.find_children("Crest","MeshInstance3D",true,false).is_empty(),"Return to plain cap "+head)
		var sample:=Rules.generate(kind,748)
		var design:=Tailor.Wardrobe.military(kind,era,Color("d8c345"),"standard","standard",sample)
		var rack:=Node3D.new();root.add_child(rack)
		Rack.add_piece(rack,design.pieces[sample.head],era)
		var ornament:=rack.find_child("Crest",true,false) as MeshInstance3D
		check(ornament!=null and ornament.skin==null,"Static fitting form "+kind)
		rack.free();actor.free()
		await process_frame
	check(Art.shapes.size()<=Art.CACHE_LIMIT and Art.palettes.size()<=Art.CACHE_LIMIT,"Bounded caches")
	print("Armour relief: ",checks," checks, ",failures," failures. Largest crest: ",max_faces," triangles.")
	quit(1 if failures>0 else 0)
