extends SceneTree
# Targeted check: actual ClothingEconomy progress/payment -> allocated,
# arrived resident -> cached swatch attached to their own native skeleton.
const Clothing=preload("res://scripts/clothing_economy.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Sewing=preload("res://scripts/tailor_motion.gd")
const Human=preload("res://scripts/human_factory.gd")
const Motion=preload("res://scripts/human_motion.gd")
const Clips=preload("res://scripts/human_clips.gd")
const Village=preload("res://scripts/village_life.gd")
class FixtureHost extends Node:
	var game: Dictionary={}
	var city_runtimes: Dictionary={}
	var paused:=false
	var simulation_paused:=false
	var menu_open:=false
	var detail_mode:=true
	var city_created:=false

class FlatDetail extends Node3D:
	var people_spacing=preload("res://scripts/person_spacing.gd").new()
	var worker_models: Dictionary={}
	func step_support(_x: float,_z: float,_y: float) -> float:return .30

var failures:=0
func _initialize()->void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	call_deferred("run")
func check(result: bool, label: String) -> void:
	if not result:
		failures+=1
		push_error(label)
func run()->void:
	var economy:=Econ.initial_state(31,"tectonic",1)
	var old_shop:={"type":"tailor","x":11.,"z":1.,"hp":350.,"ready":true,"assigned":1.,"tailorOrderV1":1}
	var newer:={"type":"tailor","x":32.,"z":27.,"hp":350.,"ready":true,"assigned":1.,"tailorOrderV1":5}
	economy.buildings=[old_shop,newer]
	var city:={"id":1,"c":1,"r":1,"team":0,"economy":economy}
	var stock: Dictionary=economy.realms[0].resources
	stock.cloth_fiber=0.;stock.raw_hide=0.;stock.cloth=0.
	var watched:Array[Dictionary]=[]
	var probe:=func(b: Dictionary):watched.append(b)
	check(not Clothing.tick(city,0,.5,economy.buildings,true,probe) and watched.is_empty() and float(newer.get("tailorProgressV1",0.))==0.,"Missing cloth pauses the cutting work and its animation.")
	stock.cloth_fiber=80.;stock.raw_hide=80.;stock.tanned_hide=80.;stock.cloth=80.
	var initial_cloth:=float(stock.cloth_fiber)
	check(not Clothing.tick(city,0,.5,economy.buildings,true,probe),"A partial lot must not claim completion.")
	check(watched.size()==1 and is_same(watched[0],newer),"Only the actual newest funded order marks the producing shop.")
	check(float(stock.cloth_fiber)==initial_cloth and float(newer.tailorProgressV1)>0.,"No cloth spent or clothes issued before a real completed lot.")
	if watched.is_empty():
		quit(1)
		return
	var present:={"id":6,"jobKind":"tailor","workTile":[1,1],"workerKey":"job:1"}
	var old_person:=present.duplicate(true);old_person.workerKey="job:0"
	check(is_same(Sewing.active_building(watched[0],present,economy.buildings,Vector2i.ONE,"work",false,.20,true),newer),"The existing assigned and arrived resident gets the job animation.")
	check(Sewing.active_building(watched[0],old_person,economy.buildings,Vector2i.ONE,"work",false,.20,true).is_empty(),"Old workshop's resident does not duplicate the active clothes job.")
	check(Sewing.active_building(watched[0],present,economy.buildings,Vector2i.ONE,"work",true,1.20,true).is_empty(),"No sewing while walking.")
	check(Sewing.active_building(watched[0],present,economy.buildings,Vector2i.ONE,"home",false,.20,true).is_empty(),"The activity does not carry into home/leisure or night.")
	check(Sewing.active_building(watched[0],present,economy.buildings,Vector2i(1,2),"work",false,.20,true).is_empty(),"The active tailors don't duplicate onto another district or city tile.")
	var actor:=Human.create("man",0,"",1234)
	root.add_child(actor)
	var motion:=Motion.new()
	motion.apply(actor,43.,false,"sew")
	Sewing.show(actor,true,43.)
	var swatch: Dictionary=actor.get_meta("sewing_swatch",{})
	check(not swatch.is_empty() and swatch.cloth.visible and swatch.cloth.get_parent().get_parent() is BoneAttachment3D,"Working cloth is attached to the existing resident's real hand rig.")
	if not swatch.is_empty():
		var ink:=swatch.cloth as Node3D
		var before:=ink.rotation
		Sewing.show(actor,true,43.)
		check(ink.rotation.is_equal_approx(before),"The same paused clock and clip time retain the prop pose.")
		motion.apply(actor,43.25,false,"sew")
		Sewing.show(actor,true,43.25)
		check(not ink.rotation.is_equal_approx(before),"The sleeve moves with the actual stitch cycle.")
		var paid: Dictionary=Clothing.Construction.workpiece({"3_female":{"pieces":{"kuub":{"id":"gown","f":{"mat":"wool","c1":"#425f76"}}}}},3,.15)
		Sewing.show(actor,true,43.25,paid)
		check(swatch.stage==0 and swatch.has("cutter") and swatch.fabric.c1=="#425f76","Cutting uses the supplied design and the cutter attached to the worker")
		var cut_mesh: Mesh=swatch.cloth.mesh
		paid.stage=2
		Sewing.show(actor,true,43.25,paid)
		check(swatch.stage==2 and swatch.cloth.mesh!=cut_mesh and not swatch.cutter.visible,"Finishing has its own joined shape and puts away the cutting tool")
		Sewing.show(actor,false,43.25)
		check(not ink.visible and (not swatch.has("needle") or not swatch.needle.visible),"The held props clear when the resident leaves.")
	check(Clips.activity_pose("sew",.18).poses!=Clips.activity_pose("sew",.65).poses,"Sewing has a distinct changing body pose.")
	exercise_resident_view(city,newer,present)
	watched.clear()
	check(Clothing.tick(city,0,400.,economy.buildings,true,probe),"Real order completion runs through ClothingEconomy, not the presentation hook.")
	check(watched.is_empty() and float(stock.cloth_fiber)<initial_cloth and int(Clothing.summary(city,3).count)==3,"Finished order consumes real cloth and no longer claims ongoing work.")
	actor.queue_free()
	await process_frame
	print("TAILOR_ANIMATION failures=",failures)
	quit(failures)


func exercise_resident_view(city: Dictionary, workshop: Dictionary, present: Dictionary) -> void:
	var host:=FixtureHost.new()
	root.add_child(host)
	host.game={"time":60.,"ages":[0],"cities":[city]}
	host.city_runtimes={"1":{"workingTailor":workshop}}
	var flat:=FlatDetail.new()
	host.add_child(flat)
	var villager:=Village.new()
	flat.add_child(villager)
	villager.set_process(false)
	var person:=present.duplicate(true)
	var at:=preload("res://scripts/local_navigation.gd").door(workshop)
	person.merge({"x":at.x,"z":at.z,"at":59.95,"phase":0.,"home":[at.x+1.,at.z+2.],"job":[at.x,at.z]})
	city.residentLife={"people":[person],"homes":[person.home],"square":[0,7]}
	# Save files load numeric identifiers as floats. A district outside
	# the city lets us exercise setup before attaching this single-worker fixture.
	villager.setup(host,"city:1.0",Vector2i(9,9),[],0)
	check(villager.site_id=="city:1","Reloaded city shares the integer key for its paid orders and its residents")
	villager.site=city
	villager.tile_site=city
	villager.site_tile=Vector2i.ONE
	villager.team=0
	villager.refresh_people()
	villager._process(.05)
	var figure: Node3D=villager.actors[0].figure
	var attached: Dictionary=figure.get_meta("sewing_swatch",{})
	check(villager.actors.size()==1 and person.activity=="work" and not attached.is_empty() and attached.cloth.visible,"The actual settlement renderer sews with its pre-existing scheduled resident, not a second production model.")
	host.city_runtimes["1"].erase("workingTailor")
	host.game.time=60.06
	villager._process(.05)
	check(not attached.is_empty() and not attached.cloth.visible,"No work signal clears the swatch through the real VillageLife action hook.")
	var original_body:=figure.get_node("Body")
	host.game.ages[0]=3
	villager.refresh_people()
	check(villager.actors[0].figure==figure and figure.get_node("Body")==original_body,"Changing era keeps this resident and skeleton")
	check(int(figure.get_meta("human_era",-1))==3 and str(original_body.get_meta("hc_outfit","")).contains("med_"),"A resident already on screen wears the new period")
	host.queue_free()
