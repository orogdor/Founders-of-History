extends SceneTree
const C=preload("res://scripts/city_culture.gd")
const E=preload("res://scripts/economy_rules.gd")
const Art=preload("res://scripts/culture_venues.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Town=preload("res://scripts/world_city_layout.gd")
var failures:=0
var buyer:Dictionary
var road:=true
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,what:String)->void:
	if not ok:failures+=1;printerr("CULTURE FAIL ",what)
func building(kind:String,staff:float=1.)->Dictionary:
	return {"type":kind,"team":0,"hp":100.,"ready":true,"assigned":staff,"efficiency":staff}
func make_city()->Dictionary:
	var e:=E.initial_state(3141,"tectonic",1)
	e.buildings=[building("hall"),building("house"),building("house"),building("house"),building("story_circle"),building("theater"),building("market"),building("tailor"),building("bridge")]
	e.realms[0].pop=8
	e.realms[0].growthProgress=0.
	e.realms[0].resources={"bread":110.,"gold":80.,"water":110.,"cloth_fiber":50.,"wool_cloth":40.,"cloth":40.,"iron":30.,"wood":60.}
	return {"team":0,"id":1,"name":"Ukuvere","c":3,"r":4,"foundedAt":120.,"economy":e}
func find_buyer(id:String)->Dictionary:
	return buyer if buyer.id==id else {}
func path(_a:Dictionary,_b:Dictionary,_team:int)->Variant:
	return [{"c":4,"r":4},{"c":3,"r":4}] if road else null
func run()->void:
	var city:=make_city()
	var bs:Array=city.economy.buildings
	var stock:Dictionary=city.economy.realms[0].resources
	buyer={"id":"village-3","c":4,"r":4,"villageEconomy":{"stock":{"gold":50.}}}
	C.tick(city,bs,1.,121.,find_buyer,path,0)
	check(C.score(city,bs).total==31,"founding, growth, bridge and staffed venue points")
	check(not C.remember(city,"bridge",140.),"a landmark cannot farm legend points")
	check(C.remember(city,"defence",180.),"repelled raid grants a story once")
	check(not C.remember(city,"defence",182.),"duplicate raid is not double scored")
	check(is_equal_approx(C.growth_bonus(city,bs,true,2.),.18),"growth converts point strength")
	check(C.growth_bonus(city,bs,false,2.)==0. and C.growth_bonus(city,bs,true,0.)==0.,"food, water and housing still gate growth")
	var base:=city.duplicate(true)
	base.erase("cultureV1")
	base.economy.buildings.filter(func(x):return x.type=="theater")[0].assigned=0.
	base.economy.buildings.filter(func(x):return x.type=="story_circle")[0].assigned=0.
	E.demographics_turn(base,base.economy,base.economy.buildings,false,2)
	E.demographics_turn(city,city.economy,bs,false,2)
	check(float(city.economy.realms[0].growthProgress)>float(base.economy.realms[0].growthProgress),"actual demographics progress increases")
	check(C.perform(city,bs,"defence").is_empty(),"play a genuine story")
	check(not C.perform(city,bs,"defence").is_empty(),"show cooldown")
	var fair:=C.host_fair(city,bs,2,188.,buyer)
	check(fair.get("order",false) and int(city.cultureV1.order.units)==10,"fair produces a named buyer's order")
	check(C.score(city,bs).events==14 and C.growth_bonus(city,bs,true,2.)==.2,"fair and show boost is capped")
	check(not C.host_fair(city,bs,2,188.,buyer).is_empty() and C.host_fair(city,bs,2,189.,buyer).has("error"),"fair cooldown prevents duplicate spending")
	check(not C.export_priority(city,bs),"residents come first by default")
	city.cultureV1.order.priority=true
	check(C.export_priority(city,bs),"player can switch their same tailor to export")
	var data:Dictionary=JSON.parse_string(JSON.stringify(city))
	city=data;bs=city.economy.buildings;stock=city.economy.realms[0].resources
	var material:=float(stock.wool_cloth)
	var gold:=float(stock.gold)
	var saved_progress:=float(city.cultureV1.order.progress)
	check(C.tick(city,bs,1.,190.,find_buyer,path,0).is_empty() and float(city.cultureV1.order.progress)>saved_progress,"order progress survives save serialization")
	road=false
	C.tick(city,bs,91.,281.,find_buyer,path,1)
	check(city.cultureV1.order.status=="route" and float(stock.gold)==gold and float(stock.wool_cloth)==material,"closed road delays collection and charges neither side")
	check(not C.export_priority(city,bs),"local clothes can resume while the completed order awaits the buyer")
	road=true
	check(C.tick(city,bs,1.,282.,find_buyer,path,2)=="order_done","reopened route completes export")
	check(not city.cultureV1.has("order") and int(buyer.fairOutfitsV1)==10,"real buyer receives all ten outfits")
	check(is_equal_approx(float(stock.gold),gold+C.ORDER_PRICE) and is_equal_approx(float(buyer.villageEconomy.stock.gold),50.-C.ORDER_PRICE),"gold is transferred, not created")
	check(float(stock.wool_cloth)<material and city.get("clothingV1",{}).is_empty(),"export spends wool, not worn outfits")
	C.tick(city,bs,1.,283.,find_buyer,path,2)
	check(is_equal_approx(float(stock.gold),gold+C.ORDER_PRICE) and int(buyer.fairOutfitsV1)==10,"a completed contract cannot pay twice")
	var expired:=make_city()
	var expired_buildings:Array=expired.economy.buildings
	buyer.villageEconomy.stock.gold=50.
	C.host_fair(expired,expired_buildings,2,1.,buyer)
	var quota_before:=float(expired.economy.realms[0].resources.wool_cloth)
	check(C.tick(expired,expired_buildings,721.,722.,find_buyer,path,0)=="order_expired","default resident priority lets an unworked order expire")
	check(quota_before==float(expired.economy.realms[0].resources.wool_cloth),"expired order did not consume fabric")
	venue_art()
	print("CITY_CULTURE failures=",failures)
	quit(failures)


func venue_art() -> void:
	var unique: Dictionary={}
	for age in range(7):
		var kind: String = "story_circle" if age<2 else "theater"
		var model:=Art.create(kind,age)
		var other:=Art.create(kind,age)
		var visual:=model.get_child(0) as MeshInstance3D
		var mesh:=visual.mesh as ArrayMesh
		var bounds:=mesh.get_aabb()
		var footprint: Array=Nav.FOOTPRINTS[kind]
		check(absf(bounds.position.x)<=float(footprint[0]) and bounds.end.x<=float(footprint[0]) and absf(bounds.position.z)<=float(footprint[1]) and bounds.end.z<=float(footprint[1]),"era %d fits the established navigation plot"%age)
		check(bounds.size.y>2.0 and bounds.size.y<7.5,"era %d has a correctly scaled silhouette"%age)
		check(mesh.get_surface_count()>=4 and mesh.get_surface_count()<=12 and model.get_child_count()==1,"era %d shares one mesh, batched by finish"%age)
		check(visual.mesh==other.get_child(0).mesh and visual!=other.get_child(0),"era %d reuses geometry, never shares scene nodes"%age)
		check(not unique.has(mesh.get_instance_id()),"era %d owns original geometry"%age)
		unique[mesh.get_instance_id()]=true
		var triangles:=0
		for surface in mesh.get_surface_count():
			var material:=mesh.surface_get_material(surface) as StandardMaterial3D
			var detail: Array=Art.DETAIL_BY_AGE.get(age,{}).get(material.resource_name,Art.DEFAULT_DETAIL.get(material.resource_name,[]))
			if not detail.is_empty():
				check(material.albedo_texture!=null and material.normal_texture!=null and material.normal_enabled,"era %d has matching painted colour and relief for %s"%[age,material.resource_name])
			triangles+=mesh.surface_get_array_index_len(surface)/3
		var mini:=Art.map_mesh(kind,age)
		var mini_triangles:=mini.surface_get_array_index_len(0)/3
		check(triangles>=240 and triangles<=4200 and mini_triangles<triangles and mini_triangles<550 and mini.get_surface_count()==1,"era %d artwork budget (%d detail / %d strategic triangles)"%[age,triangles,mini_triangles])
		var b:=building(kind)
		b.merge({"x":0.0,"z":0.0})
		var world:=Town.build([b],Vector3.ZERO,func(_p):return 0.0,Vector2i.ZERO,age)
		var world_visual:=world.get_child(0) as MultiMeshInstance3D
		check(world_visual.multimesh.mesh==mini,"era %d strategic town shows the venue rather than a generic house"%age)
		print("VENUE ",age," ",triangles," detail / ",mini_triangles," map triangles")
		world.free()
		model.free()
		other.free()
	check(Art.visual_age("story_circle",6)==1,"old courts remain in later towns")
	var site:=Art.create("story_circle",0)
	site.position=Vector3(10,5,-12)
	site.rotation.y=.73
	var height:=func(x: float,z: float):return 3.2+x*.072-z*.026
	Art.attach_court_ground(site,"story_circle",0,height)
	var ground:=site.get_node_or_null("CourtGroundFinish") as MeshInstance3D
	check(ground!=null,"outdoor court has a separate terrain-following surface")
	if ground!=null:
		var arrays:=ground.mesh.surface_get_arrays(0)
		var faded:=false
		var central:=false
		var conforms:=true
		for i in arrays[Mesh.ARRAY_VERTEX].size():
			var p: Vector3=site.transform*arrays[Mesh.ARRAY_VERTEX][i]
			conforms=conforms and absf(p.y-float(height.call(p.x,p.z))-.045)<.00001
			var a: float=arrays[Mesh.ARRAY_COLOR][i].a
			faded=faded or a<.01
			central=central or a>.7
		check(conforms and faded and central and ground.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"paint follows tilted terrain, with a transparent edge and no floating shadow")
	site.free()
