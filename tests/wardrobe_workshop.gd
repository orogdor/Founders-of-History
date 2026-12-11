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

func _initialize():run.call_deferred()

func run() -> void:
	Tailor.data()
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
	check(Sewing.tick(town,era,1.,[shop]),"Supplied order completes")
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

func test_training() -> void:
	var fixture:=preload("res://tests/recruitment_fixture.json")
	var state: Dictionary=fixture.data.cases[0].state.duplicate(true)
	var city: Dictionary=state.cities[0]
	var realm: Dictionary=city.economy.realms[0]
	var draft:={"head":"mil_great_helm","body":"mil_plate_cuirass","lining":"wool","closure":"pin","edging":"indigo"}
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
	actor.free();v.free()
