extends SceneTree
## From a authored forge spec through recruitment, saved queue, continued
## training and the actual detail battle renderer. No public game builds.
const Issue = preload("res://scripts/wardrobe_issue.gd")
const Tailor = preload("res://scripts/tailor_outfits.gd")
const Humans = preload("res://scripts/human_factory.gd")
const Sewing = preload("res://scripts/clothing_economy.gd")
const Recruit = preload("res://scripts/military_recruitment.gd")
const Train = preload("res://scripts/military_training.gd")
const Battle = preload("res://scripts/battle_state.gd")
const Factory = preload("res://scripts/battle_view.gd")
const Fitting = preload("res://scripts/equipment_fitting.gd")
const Profiles = preload("res://scripts/forge_profiles.gd")
const Fixture = preload("res://tests/recruitment_fixture.json")
const KIND := "man_at_arms"
const EXAMPLE := {
	"head":"mil_great_helm","body":"mil_plate_cuirass","helmet_front":"oval_eyes",
	"forge_helmet":{"crown":"bascinet","ornament":"brush","sides":"ram","height":65,"width":53,
		"opening":62,"v_opening":58,"tilt":46,"rounding":64,"spacing":60,"size":45,"angle":53,
		"ornament_finish":"dyed","ornament_shift":63,"polish":74,"metal_tone":"warm"},
	"armour_forge":{"mirror":false,"chest_curve":64,"chest_width":52,"left_width":66,"right_width":37,
		"left_count":4,"right_count":2,"hem_count":3,"hem_length":68,"hem_overlap":63,
		"cloth_tint":"forest","edge_tint":"ochre","mythic":true}
}
var checks:=0
var failures:=0
func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",message)

func run() -> void:
	Tailor.data()
	profiles()
	campaign()
	print("PRECISION_CAMPAIGN checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)

func profiles() -> void:
	var age_map: Dictionary={}
	for kind: String in Issue.UNITS.data.units:
		var age:=Issue.era_of(kind)
		for cut: String in Issue.CAPS[age]:
			if Issue.HelmetFront.options(cut).is_empty():continue
			age_map[cut]=age
			var allowed: Array=Profiles.helmet_options(cut)
			check(not allowed.is_empty(),cut+" has recognizable compatible presets")
			for id: String in allowed:
				var p:=Issue.clean(kind,Profiles.helmet({"head":cut},cut,id))
				check(p.get("head","")==cut and p.has("forge_helmet"),"compatible preset "+cut+" "+id)
				var result:=Tailor.Wardrobe.military(kind,age,Color.DIM_GRAY,"standard","standard",p)
				check(result.pieces[cut].f.has("forge_helmet") and result.pieces[cut].f.mat==Issue.PATTERNS.data.items[cut].f.mat,"mesh material remains the ordered cut "+cut)
		for body: String in Issue.ARMOUR[age]:
			if not Issue.ArmourForge.supports(body):continue
			var allowed:=Profiles.armour_options(body)
			for id: String in Profiles.ARMOURS:
				if id not in allowed:
					check(Profiles.armour({"body":body},body,id)=={"body":body},"incompatible design has no effect: "+body+" / "+id)
			for id: String in allowed:
				var p:=Issue.clean(kind,Profiles.armour({"body":body},body,id))
				var result:=Tailor.Wardrobe.military(kind,age,Color.DIM_GRAY,"standard","standard",p)
				var target: Array=result.pieces.keys().filter(func(item):return result.pieces[item].f.has("armour_forge"))
				check(target==[body],"one visible ordered piece in "+kind+" "+body+" "+id)
				check(result.pieces[body].f.mat==Issue.PATTERNS.data.items[body].f.mat,"material cannot change with the profile")
	check(age_map.size()>=6,"supported historic cuts across the simulated eras")

func campaign() -> void:
	var draft:=Issue.clean(KIND,EXAMPLE)
	var before_save:=draft.duplicate(true)
	check(draft.forge_helmet.sides=="ram" and draft.forge_helmet.ornament=="brush","distinct top and side decorations")
	check(draft.armour_forge.right_width==37,"per-side setting")
	var state: Dictionary=Fixture.data.cases[0].state.duplicate(true)
	var city: Dictionary=state.cities[0]
	var realm: Dictionary=city.economy.realms[0]
	state.nextArmyId=4;state.ages[0]=3;state.research[0].known=["armor_craft"]
	for type: String in ["armor_workshop","hall"]:
		city.economy.buildings.append({"type":type,"team":0,"ready":true,"hp":100,"x":4,"z":1})
	for k: String in Sewing.DATA.data.resource_names:realm.resources[k]=30.
	realm.resources.steel=0.
	var before: Dictionary=realm.duplicate(true)
	var denied:=Recruit.queue_land_unit(state,city,KIND,"elite","dress",draft)
	check(denied.has("error") and city.training.is_empty() and realm==before,"no cosmetic bypass of missing stock")
	realm.resources.steel=30.
	var quote:=Recruit.troop_cost(Sewing.DATA.data.troops[KIND],"elite","dress",Issue.pattern_cost(KIND,draft))
	var order:=Recruit.queue_land_unit(state,city,KIND,"elite","dress",draft)
	check(order.has("unit"),"authorized actual recruitment "+str(order.get("error","")))
	if not order.has("unit"):return
	for key: String in quote:check(is_equal_approx(float(realm.resources[key]),30.-float(quote[key])),"quote equals paid cost for "+key)
	var saved: Dictionary=JSON.parse_string(JSON.stringify(state))
	var city_reopened: Dictionary=saved.cities[0]
	check(Issue.clean(KIND,city_reopened.training[0].kitPattern)==before_save,"authored kit decoded after reopening the campaign")
	var stand:=Node3D.new();root.add_child(stand)
	var pieces: Dictionary=Tailor.Wardrobe.military(KIND,3,Color.DIM_GRAY,"dress","elite",draft).pieces
	Fitting.add_piece(stand,pieces.mil_great_helm,3)
	Fitting.add_piece(stand,pieces.mil_plate_cuirass,3)
	check(stand.find_child("HelmetFront",true,false)!=null,"forge shapes also appear on real fitting stand")
	check(stand.find_child("ArmourForge",true,false)!=null,"layered armour appears on fitting stand")
	stand.free()
	city_reopened.trainingAgent={"x":4.,"z":1.}
	city_reopened.training[0].progress=city_reopened.training[0].total
	var outcome:=Train.new().tick(saved,city_reopened,null,0.)
	check(outcome.has("completed") and Issue.clean(KIND,saved.units.back().kitPattern)==before_save,"training produces unit with authored shape")
	var battle:=Battle.create({"c":10,"r":10},saved.units)
	var squad: Dictionary=battle.squads[0]
	check(Issue.clean(KIND,squad.kitPattern)==before_save and squad.kitIssue=="dress","battle inherits the actual commissioned appearance")
	var v:=Factory.new()
	var info:=v.soldier_scene(squad.kind,squad.team)
	var actor: Node3D=info.scene.instantiate()
	root.add_child(actor)
	check(Humans.dress_soldier(actor,squad.kind,squad.team,71,info.scale,squad.kitIssue,squad.grade,squad.kitPattern),"battle presentation dresses the actual unit")
	var helmet:=actor.find_child("HelmetFront",true,false) as MeshInstance3D
	var cuirass:=actor.find_child("ArmourForge",true,false) as MeshInstance3D
	check(helmet!=null and helmet.mesh.get_meta("helmet_form","")=="oval_eyes","battle uses authored eye geometry")
	check(cuirass!=null and cuirass.skin!=null,"battle skinned armour not just workshop accessory")
	actor.free();v.free()
