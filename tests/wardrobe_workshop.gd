extends SceneTree
## Exercise clothing orders and recruitment across payment, persistence,
## completion, rendering, era gates, adjacent towns and the distance switch.
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Sewing=preload("res://scripts/clothing_economy.gd")
const Recruit=preload("res://scripts/military_recruitment.gd")
const Train=preload("res://scripts/military_training.gd")
const Battle=preload("res://scripts/battle_state.gd")
const Factory=preload("res://scripts/battle_view.gd")
var failures:=0
func check(test: bool,caption: String) -> void:
	if not test:
		failures+=1;printerr("FAIL ",caption)

func _initialize():
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func run() -> void:
	Tailor.data()
	for item: String in Tailor.Wardrobe.BOOK.data.items:
		var fabric: Dictionary=Tailor.Wardrobe.BOOK.data.items[item].f
		check(Tailor.tables().materials.has(fabric.mat),"Known material for "+item)
	var iron_foot:=Tailor.Wardrobe.military("infantry",2,Color.BISQUE)
	var mail: Dictionary=iron_foot.pieces.mhc_viking_tunic.f
	check(mail.mat=="iron" and Tailor.material_for(mail).get_shader_parameter("uPaint")==1,"Historic mail and textile use the source costume painting")
	for era in 7:
		var age_units: Array=Humans.config().units.keys().filter(func(k):return int(Humans.config().units[k].era)==era)
		for kind: String in age_units:
			var draft:=Recruit.Issue.clean(kind,{"head":Recruit.Issue.CAPS[era][-1],"body":Recruit.Issue.ARMOUR[era][-1],"lining":"fur","closure":"tie"})
			var design:=Tailor.Wardrobe.military(kind,era,Color("947932"),"field","standard",draft)
			check(not design.pieces.is_empty(),"Unit has an outfit "+kind)
			for piece: Dictionary in design.pieces.values():
				check(Tailor.variant(era,"male",piece.id).has("file"),"Fitted file "+piece.id)
			check(design.pieces.has(draft.head) and design.pieces.has(draft.body),"Helmet and body cut "+kind)
		var filtered:=Recruit.Issue.clean(age_units[0],{"head":"not_a_cut","body":"not_a_cut","closure":"zip","lining":"silk"})
		check(not filtered.has("head") and not filtered.has("body"),"Unrecognised patterns")
		check(filtered.has("closure")==(era>=5) and filtered.has("lining")==(era>=3),"Period fastenings and linings")
		var town:=make_town(era)
		test_clothing(era,town)
		await process_frame
	test_workwear()
	test_layers()
	test_necklines()
	test_training()
	print("WARDROBE_WORKSHOP_OK" if failures==0 else "WARDROBE_WORKSHOP_FAILED %d"%failures)
	quit(0 if failures==0 else 1)

func make_town(era: int) -> Dictionary:
	var stock: Dictionary={}
	for resource: String in Sewing.DATA.data.resource_names:stock[resource]=40.
	var shop:={"type":"tailor","ready":true,"hp":100,"assigned":1.,"efficiency":1.,"tailorOrderV1":1,"tailorOutfits":{}}
	for sex: String in ["male","female"]:
		var design:=Tailor.standard(era,sex)
		design.custom=true
		var slot: String="kuub" if not str(design.pieces.get("kuub",{}).get("id","")).is_empty() else "alus"
		design.pieces[slot].f.closure="toggle"
		design.pieces[slot].f.lining="fur"
		shop.tailorOutfits[Tailor.key_of(era,sex)]=design
	return {"team":0,"economy":{"realms":[{"pop":3,"resources":stock}],"buildings":[shop]}}

func test_clothing(era: int,town: Dictionary) -> void:
	var shop: Dictionary=town.economy.buildings[0]
	var r:=Sewing.recipe(era,0,shop.tailorOutfits,3)
	check(r.work>Sewing.PERIOD and r.cost.has("wood") and r.cost.has("raw_hide"),"Tailoring bill and labour")
	var stock: Dictionary=town.economy.realms[0].resources
	stock.wood=0.
	check(not Sewing.tick(town,era,r.work,[shop]),"Missing toggles stop issue")
	stock.wood=5.
	check(not Sewing.tick(town,era,1.,[shop]) and is_equal_approx(shop.tailorProgressV1,1.),"Delivered fasteners allow the first second of real cutting")
	check(Sewing.tick(town,era,r.work,[shop]),"Supplied order completes after the paid pattern's work")
	check(is_equal_approx(stock.wood,5.-float(r.cost.wood)),"Only one payment")
	var saved: Dictionary=JSON.parse_string(JSON.stringify(town))
	var p:=Humans.resident("woman",era,"",42,saved);root.add_child(p)
	Tailor.set_city({})
	Humans.dress(p,era)
	var model: Node3D=p.get_node("Body")
	check(str(model.get_meta("hc_outfit","")).contains('"custom":true'),"Resident wears own town's paid lot")
	var design: Dictionary=saved.clothingV1.lots[0].designs[Tailor.key_of(era,"female")]
	var previous: Array=model.get_meta("hc_garments").duplicate()
	var changed:=design.duplicate(true)
	for piece: Dictionary in changed.pieces.values():
		if piece.has("f"):piece.f.c1="#9a4635"
	Tailor.apply(model,changed)
	check(previous==model.get_meta("hc_garments"),"Re-dye retains geometry")
	p.free()

func test_workwear() -> void:
	var woman:={"sex":"female","pick":15}
	var empty:={"clothingV1":{}}
	Tailor.climate="mild"
	var smith:=Tailor.villager_design(woman,3,15,"armor_workshop",empty)
	check(str(smith.pieces.pell.id).begins_with("work_leather_apron"),"Actual armour workshop wears its leather apron")
	var field:=Tailor.villager_design(woman,4,15,"flax_farm",empty)
	check(str(field.pieces.pea.id).begins_with("work_straw_hat"),"Renaissance flax worker has sun protection")
	var child:={"sex":"male","pick":11,"child":true}
	for seed_value in 18:
		child.pick=seed_value
		var everyday:=Tailor.villager_design(child,6,seed_value,"builder",empty)
		check(not str(everyday.pieces.get("pea",{}).get("id","")).begins_with("work_hard_hat"),"Children's everyday headwear")
	Tailor.climate="wet"
	var fisher:=Tailor.villager_design(woman,5,15,"fisher",empty)
	check(fisher.pieces.ule.f.mat=="oilcloth","Industrial fisher wears oilskin in a wet region")
	Tailor.climate="cold"
	var winter:=Tailor.villager_design(woman,3,15,"",empty)
	check(winter.pieces.ule.f.mat=="wool","Medieval outer wool")
	Tailor.climate="mild"
	check(Humans.tool_name("armor_workshop",3)=="iron_smith_hammer","Armour workshop uses a period craft tool")
	check(Humans.tool_name("gem_mine",5)=="steel_pick","Mine jobs share the introduced steel pick")
	check(Humans.tool_name("weaver",2)=="tailor_spindle","Weaver keeps the spindle")

func test_layers() -> void:
	var coverage: Dictionary=Tailor.Layers.book("female").med_wool_kirtle_female
	var keys:=Marshalls.base64_to_raw(coverage["keys"])
	var mask:=Marshalls.base64_to_raw(coverage.cuts.med_wool_kirtle_female.med_wool_mantle_female)
	var hidden_skirt:=0
	for face in range(keys.size()/6):
		if keys.decode_s16(face*6+2)<1100 and mask[face>>3]&(1<<(face&7)):hidden_skirt+=1
	check(hidden_skirt==0,"The wool mantle leaves a continuous skirt behind its open sides")
	var model:=Humans.create("woman",3,"",19)
	root.add_child(model)
	var body:=model.get_node("Body")
	var design:=Tailor.standard(3,"female")
	var body_gown: Dictionary=design.pieces.kuub
	design.pieces.erase("kuub")
	Tailor.apply(body,design)
	var chemise: MeshInstance3D=body.find_child("Tailor_med_linen_chemise",true,false)
	var exposed: int=chemise.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()
	design.pieces.kuub=body_gown
	for cut: String in ["short","","full"]:
		body_gown.f.cut=cut
		Tailor.apply(body,design)
		chemise=body.find_child("Tailor_med_linen_chemise",true,false)
		var remaining: int=chemise.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() if chemise!=null else 0
		check(remaining<exposed/2,"Chemise tucked under the "+cut+" kirtle")
		var gown: MeshInstance3D=body.find_child("Tailor_med_wool_kirtle",true,false)
		if cut!="":
			var morph:=gown.find_blend_shape_by_name(cut)
			check(morph>=0 and gown.get_blend_shape_value(morph)>.99,"Selected hem changes real geometry")
	design.pieces.erase("kuub")
	Tailor.apply(body,design)
	chemise=body.find_child("Tailor_med_linen_chemise",true,false)
	check(chemise.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()==exposed,"Removing the gown restores the complete underlayer")
	model.free()

	# Boots taper separate trouser legs. A skirt must keep its entire hem.
	var man:=Humans.create("man",5,"",4,0,"line_infantry")
	root.add_child(man)
	var trousers: MeshInstance3D=man.find_child("Tailor_mil_white_trousers",true,false)
	if trousers!=null:
		var tucked:=trousers.find_blend_shape_by_name("tuck_high")
		check(tucked>=0 and trousers.get_blend_shape_value(tucked)>.99,"Trousers slip inside the boot opening")
	else:check(false,"Line infantry wears trousers")
	man.free()
	var woman:=Humans.create("woman",5,"",3)
	root.add_child(woman)
	var skirt_design:=Tailor.standard(5,"female")
	var footwear: Dictionary=skirt_design.pieces.jalad
	skirt_design.pieces.erase("jalad")
	Tailor.apply(woman.get_node("Body"),skirt_design)
	var skirt: MeshInstance3D=woman.find_child("Tailor_ind_long_skirt",true,false)
	var before: Mesh=skirt.mesh
	skirt_design.pieces.jalad=footwear
	Tailor.apply(woman.get_node("Body"),skirt_design)
	skirt=woman.find_child("Tailor_ind_long_skirt",true,false)
	check(skirt.mesh==before,"Boots preserve every triangle of an undivided skirt")
	woman.free()

func head_triangles(skin_node: MeshInstance3D) -> int:
	var head:=-1
	for bind in skin_node.skin.get_bind_count():
		if str(skin_node.skin.get_bind_name(bind)).to_lower()=="head":head=bind
	if head<0:return -1
	var total:=0
	var arrays:=skin_node.mesh.surface_get_arrays(0)
	var joints: PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var face:=false
		for j in 3:
			var first:=indices[i+j]*4
			for k in range(first,first+4):
				if joints[k]==head and weights[k]>.10:face=true
		if face:total+=1
	return total

func test_necklines() -> void:
	for sex: String in ["man","woman"]:
		var citizen:=Humans.create(sex,3,"",19)
		root.add_child(citizen)
		var rig:=Tailor.HC.find_skeleton(citizen)
		var complete:=head_triangles(rig.get_node("Body"))
		var dressed:=head_triangles(rig.get_node("BodyCut"))
		check(complete>0 and complete==dressed,"A tunic neckline preserves the complete moving jaw on "+sex)
		var body_cut: MeshInstance3D=rig.get_node("BodyCut")
		check(not RenderingServer.mesh_get_surface(body_cut.mesh.get_rid(),0).get("lods",[]).is_empty(),"A masked body keeps distant geometry")
		citizen.free()

func test_training() -> void:
	var fixture:=preload("res://tests/recruitment_fixture.json")
	var state: Dictionary=fixture.data.cases[0].state.duplicate(true)
	var city: Dictionary=state.cities[0]
	var realm: Dictionary=city.economy.realms[0]
	var polished:={"head":"mil_great_helm","surface":"burnished"}
	var dark:={"head":"mil_great_helm","surface":"darkened"}
	var standard:={"head":"mil_great_helm"}
	check(Recruit.Issue.fitting_time("man_at_arms","standard",polished)>Recruit.Issue.fitting_time("man_at_arms","standard",standard),"Burnishing consumes workshop time")
	check(Recruit.Issue.pattern_cost("man_at_arms",dark).get("wood",0.)>0.,"Dark finish consumes fuel")
	check(not Recruit.Issue.clean("scout",{"surface":"burnished"}).has("surface"),"Hide cannot take the metal finish")
	check(Recruit.Issue.clean("infantry",{"head":"mil_spangenhelm"}).get("head","")=="mil_negau_bronze","Legacy Iron Age helmet maps to current period cut")
	var result:=Tailor.Wardrobe.military("man_at_arms",3,Color.BISQUE,"standard","standard",dark)
	var fabric: Dictionary=result.pieces.mil_great_helm.f
	check(Tailor.material_for(fabric).get_shader_parameter("uFinish")==3,"Ordered finish reaches the worn metal surface")
	var draft:={"head":"mil_great_helm","body":"mil_plate_cuirass","lining":"wool","closure":"pin","edging":"indigo","helmet_front":"tapered"}
	state.nextArmyId=4;state.ages[0]=3;state.research[0].known=["armor_craft"]
	for type: String in ["armor_workshop","hall"]:
		city.economy.buildings.append({"type":type,"team":0,"ready":true,"hp":100,"x":4,"z":1})
	for k: String in Sewing.DATA.data.resource_names:realm.resources[k]=30.
	realm.resources.steel=0.
	var before: Dictionary=realm.duplicate(true)
	var fail:=Recruit.queue_land_unit(state,city,"man_at_arms","elite","dress",draft)
	check(fail.has("error") and realm==before and city.training.is_empty(),"Rejected equipment order is atomic")
	realm.resources.steel=30.
	var price:=Recruit.troop_cost(Sewing.DATA.data.troops.man_at_arms,"elite","dress",Recruit.Issue.pattern_cost("man_at_arms",draft))
	var order:=Recruit.queue_land_unit(state,city,"man_at_arms","elite","dress",draft)
	check(order.has("unit"),"Recruitment accepts paid historical kit: "+str(order.get("error","")))
	if not order.has("unit"):return
	for k: String in price:check(is_equal_approx(float(realm.resources[k]),30.-float(price[k])),"Projected and actual price "+k)
	var craft_time:=Recruit.Issue.fitting_time("man_at_arms","dress",draft)*Train.Econ.tempo_factor(state)
	check(is_equal_approx(float(order.unit.equipmentWork),craft_time),"Custom kit budgets fitting time")
	check(Recruit.Issue.stage(order.unit)==TranslationServer.translate("Preparing equipment"),"Order begins at the outfitter")
	order.unit.progress=craft_time
	check(Recruit.Issue.stage(order.unit)==TranslationServer.translate("Unit training"),"Practice starts after fitting")
	state=JSON.parse_string(JSON.stringify(state));city=state.cities[0]
	city.trainingAgent={"x":4.,"z":1.}
	city.training[0].progress=city.training[0].total
	var outcome:=Train.new().tick(state,city,null,0.)
	check(outcome.has("completed") and state.units.back().kitPattern==draft,"Training preserves chosen kit")
	var battle:=Battle.create({"c":10,"r":10},state.units)
	var squad: Dictionary=battle.squads[0]
	check(squad.kitPattern==draft and squad.kitIssue=="dress","Battle inherits the campaign loadout")
	var v:=Factory.new()
	var info:=v.soldier_scene(squad.kind,squad.team)
	var actor: Node3D=info.scene.instantiate();root.add_child(actor)
	check(Humans.dress_soldier(actor,squad.kind,squad.team,71,info.scale,squad.kitIssue,squad.grade,squad.kitPattern),"Battle actor dressed")
	var body: Node3D=actor.get_meta("soldier_human").get_node("Body")
	check(str(body.get_meta("hc_outfit","")).contains("mil_great_helm_male"),"Battle actor uses ordered helmet")
	var variant:=actor.find_child("HelmetFront",true,false) as MeshInstance3D
	check(variant!=null and variant.mesh.get_meta("helmet_form","")=="tapered","Saved eye shape reaches the issued and worn battle helmet")
	actor.free();v.free()
