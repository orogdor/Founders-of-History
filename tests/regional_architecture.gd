extends SceneTree

const Regional=preload("res://scripts/regional_architecture.gd")
const View=preload("res://scripts/detail_view.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
const Build=preload("res://data/build_rules.json")
const Streets=preload("res://scripts/historical_streets.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Courtyards=preload("res://scripts/household_courtyards.gd")
var checks:=0
var failures:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	var stock:={"wood":1000.,"clay":1000.,"stone":1000.,"plank":1000.}
	var cases:={"snow":"cold","snow_mountain":"cold","taiga":"cold","tundra":"cold","desert":"dry","mesa":"dry","jungle":"monsoon","lush_river":"wet","forest":"temperate","steppe":"temperate","grassland":"temperate","mountain":"temperate"}
	for biome:String in cases:
		check(Regional.climate(biome,.5,.5)==cases[biome],biome+" has a supported envelope profile")
	var source:=Sites.design("house@2",0,0)
	var old:=source.duplicate(true)
	var base:={"wood":7.,"clay":5.}
	var dry:=Regional.quote("house",2,source,base,stock,"dry")
	check(dry.design.get("roofForm")=="earthenShed" and dry.design.wallStyle=="mudbrick" and dry.cost.clay>base.clay,"A dry plain pays for more clay and uses a low earth roof")
	var freeze:=Regional.quote("house",2,source,base,stock,"cold")
	check(freeze.design.get("roofMat")=="roofplank" and freeze.design.roofHeight>source.roofHeight,"Cold timber construction has a higher weather-shedding roof")
	var no_clay:=Regional.quote("house",2,source,base,{"wood":99.},"dry")
	check(no_clay.cost==base and is_same(no_clay.design,source),"A shortage cannot create building materials")
	var stone_first:=Regional.quote("house",2,source,base,{"wood":2.,"plank":1.,"stone":10.},"temperate")
	check(stone_first.cost=={"wood":2.,"plank":1.,"stone":9.} and stone_first.design.rooms==source.rooms and stone_first.design.openings==source.openings and stone_first.design.regionalArchitectureV1.wallGood=="stone","A clay-starved starter house pays for actual rubble and a timber frame")
	var without_frame:=Regional.quote("house",2,source,base,{"wood":2.,"stone":100.},"temperate")
	check(without_frame.cost==base,"Masonry does not invent the starter house's doors or beams")
	var substitute:=Regional.quote("house",2,source,{"wood":10.},{"wood":6.,"stone":4.},"temperate")
	check(substitute.design.get("regionalArchitectureV1",{}).get("wallGood")=="stone" and substitute.cost=={"wood":6.,"stone":4.},"A temperate town can buy an actual substitute when a shell material is short")
	var no_cash:=Regional.quote("house",2,source,base,stock,"dry",1.)
	check(no_cash.cost==base and is_same(no_cash.design,source),"An unaffordable envelope falls back to the original offer")
	var early:=Sites.design("house",0,0)
	check(is_same(Regional.quote("house",0,early,base,stock,"cold").design,early),"Stone Age is untouched")
	check(source==old and dry.design.rooms==old.rooms and dry.design.openings==old.openings,"The shared template, plot geometry and entrances are unchanged")
	for zone:String in ["dry","cold","wet","monsoon"]:
		var starter:=Regional.quote("house",1,Sites.design("house@1",0,0),base,stock,zone)
		var cottage:={"ready":true,"ownerAuto":true,"houseDesignV354":starter.design}
		check(Courtyards.update(cottage,2),zone+" Bronze Age house renews without rebuilding the lot")
		var renewed:Dictionary=cottage.houseDesignV354
		check(renewed.id=="house@2" and renewed.regionalArchitectureV1==starter.design.regionalArchitectureV1 and renewed.get("roofForm")==starter.design.roofForm and renewed.wallStyle==Regional.wall_finish(str(starter.design.regionalArchitectureV1.wallGood),2),zone+" retains its paid wall material and climate roof through the Iron Age transition")
		if zone=="dry":check(renewed.get("roofMat")=="earth", "An earthen roof does not turn into a standard Roman tile roof at the age change")
	var earlier:Dictionary=dry.design.duplicate(true)
	earlier.merge({"roofMat":"romanTile","roofForm":"gable","renewedTileRoof":true},true)
	var occupied:={"ready":true,"ownerAuto":true,"houseDesignV354":earlier}
	check(Courtyards.update(occupied,2) and occupied.houseDesignV354.roofForm=="earthenShed" and not Courtyards.update(occupied,2),"An older automatic roof is repaired once on load")
	var manually_built:={"ready":true,"ownerAuto":false,"houseDesignV354":earlier}
	check(not Courtyards.update(manually_built,2),"A handcrafted roof is never migrated by the automatic refit")
	var view:=View.new()
	var eligible:=0
	for age:int in [1,2,3,4,5,6]:
		for kind:String in Regional.Economy.DATA.data.buildings:
			if int(Build.data.age.get(kind,0))>age:continue
			var plan:=View.Period.get_plan(View.designer_id(kind,age))
			if not Regional.applies(kind,age,plan):continue
			eligible+=1
			for zone:String in ["cold","dry","wet","monsoon"]:
				var package:=Regional.quote(kind,age,plan,{"wood":20.,"stone":8.},stock,zone)
				check(package.design.get("rooms")==plan.rooms and package.design.get("yard")==plan.get("yard") and Regional.Economy.can_afford(stock,package.cost),"%s %s %s preserves the footprint and has a funded bill"%[kind,age,zone])
	for zone:String in ["cold","dry","wet","monsoon"]:
		for kind:String in ["house","bakery","pottery_kiln"]:
			var plan:=source if kind=="house" else View.Period.get_plan(View.designer_id(kind,2))
			var design:Dictionary=Regional.quote(kind,2,plan,base,stock,zone).design
			var model:=view.create_designed_building(kind,2,design)
			check(model!=null and Parcels.mesh_bounds(model).size.y>1.0,zone+" "+kind+" renders as a full building")
			if model!=null:model.free()
	var tile_stack:=ResourceLoader.load("res://assets/house_items/romanTileStack.glb")
	check(tile_stack is PackedScene,"Blender tile stack is imported as a native reusable scene")
	var storage:=View.Period.get_plan(View.designer_id("warehouse",1))
	var supply:={"wood":20.,"stone":8.}
	var dry_storage:=Regional.quote("warehouse",1,storage,supply,stock,"dry")
	var scarce_storage:=Regional.quote("warehouse",1,storage,supply,{"wood":200.,"stone":200.},"dry")
	check(dry_storage.cost.get("clay",0)>0 and dry_storage.design.items.any(func(item):return item.type=="egyptianGrainBin") and scarce_storage.design.items.all(func(item):return item.type!="egyptianGrainBin"),"Dry Bronze Age stores only install sun-dried bins when the regional recipe paid for clay")
	var store_model:=view.create_designed_building("warehouse",1,dry_storage.design)
	check(store_model!=null and store_model.find_child("Item_egyptianGrainBin",true,false)!=null,"The clay storage bin is visible as a real prop in the finished warehouse")
	if store_model!=null:store_model.free()
	var market:={"age":2,"streetEra":2,"center":Vector2.ZERO,"slots":[],"gates":[],"market":Vector2(12.,8.)}
	var land:=PackedVector2Array([Vector2(-78.,-60.),Vector2(78.,-60.),Vector2(78.,60.),Vector2(-78.,60.)])
	var plaza:=Streets.Patterns.market_buffer(market,null)
	var lots:=Streets.frontages(market,null,land,Vector2.ZERO)
	check(lots.size()>25 and lots.all(func(lot):return not Parcels.box_of(Streets.Market.polygon(lot)).intersects(plaza)),"Iron Age residential lots leave the market square usable")
	var depths:={}
	var street_line:=true
	for lot:Dictionary in lots:
		depths[float(lot.depth)]=true
		var toward:=Vector2(sin(float(lot.angle)),cos(float(lot.angle)))
		var contact:=Vector2(lot.streetAddress.x,lot.streetAddress.z)
		var gap:=(contact-Vector2(lot.x,lot.z)).dot(toward)-float(lot.depth)*.5
		street_line=street_line and gap>=2.19 and gap<=4.08
	check(depths.has(12.8) and depths.size()>=4 and street_line,"Longer Pompeii-inspired plots reach back into the block, not forwards into the street")
	var commerce:={"age":2,"center":Vector2.ZERO,"market":Vector2.ZERO,"gates":[{"x":70.,"z":0.}]}
	var storefront:=Vector2(0.,22.)
	var cargo_yard:=Vector2(45.,11.)
	check(Streets.Patterns.near_trade_score(commerce,"taberna",storefront)<Streets.Patterns.near_trade_score(commerce,"taberna",cargo_yard) and Streets.Patterns.near_trade_score(commerce,"trade_yard",cargo_yard)<Streets.Patterns.near_trade_score(commerce,"trade_yard",storefront),"Retail faces the market and freight uses the side of a gate road")
	var level:=func(_point:Vector2):return {"passable":true,"height":3.}
	var hill:=func(point:Vector2):return {"passable":true,"height":point.x*.3}
	check(Streets.level_quarter(Vector2.ZERO,Vector2.RIGHT,level) and not Streets.level_quarter(Vector2.ZERO,Vector2.RIGHT,hill),"The Roman survey distinguishes a level grid from a hillside quarter")
	check(Streets.Patterns.profile(3).alley<Streets.Patterns.profile(4).alley,"Later street profiles distinguish medieval alleys and early modern blocks")
	var bronze_network:=Streets.ridge_lanes(Vector2.ZERO,Vector2.RIGHT,Rect2(-80.,-55.,160.,110.),0,level)
	var medieval_network:=Streets.ridge_lanes(Vector2.ZERO,Vector2.RIGHT,Rect2(-80.,-55.,160.,110.),0,level,true)
	check(medieval_network.size()>bronze_network.size(),"A compact medieval town has more connected lanes than a Bronze Age hill settlement")
	view.free()
	View.HousePlanModel.clear_cache()
	print("REGIONAL_ARCHITECTURE ",checks," checks, ",eligible," adaptable age/type pairs, ",failures," failures")
	quit(1 if failures else 0)
