class_name LumberProduction
extends RefCounted
const MineGear=preload("res://scripts/mine_gear.gd")
const Aside=preload("res://scripts/aside.gd")
const Batch=preload("res://scripts/production_batch.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
var roster: Dictionary={}
const Clothing=preload("res://scripts/clothing_economy.gd")
# Metres an unskilled gatherer will walk on one tile, corner to corner.
const GATHER_REACH:=300.
const REMOTE_LOAD:=12.
const Gather=preload("res://scripts/gather_rules.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Econ=preload("res://scripts/economy_rules.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Minerals=preload("res://scripts/mineral_sites.gd")
const Fisheries=preload("res://scripts/fishery.gd")
const Bonuses=preload("res://scripts/production_bonuses.gd")
const FarmingScript=preload("res://scripts/farming.gd")
const ForestryScript=preload("res://scripts/forestry.gd")
# Work speed, not batch size: carrying, finite deposits, storage and
# household consumption stay unchanged.
const WOOD_WORK_FACTOR:=1.35
const STONE_WORK_FACTOR:=0.8
const PRIMARY_FOOD_WORK_FACTOR:=1.12
var delivery_points: Array[Vector2]=[]
var farm_sim=FarmingScript.new()
var worker_navs: Dictionary={}
var cargo_navs: Dictionary={}
var next_cargo_id:=1
var seen_revision: int=-1

func synchronize(base: LocalNavigation,world: Dictionary,buildings: Array) -> void:
	base.bind_world(world)
	base.rebuild(buildings,world.resources)
	worker_navs.clear();cargo_navs.clear()
	farm_sim.worker_navs.clear()
	seen_revision=int(world.get("revision",0))

func actor_nav(cache: Dictionary,key: String,base: LocalNavigation) -> LocalNavigation:
	if not cache.has(key):cache[key]=base.clone_for_agent()
	var nav: LocalNavigation=cache[key]
	nav.trail_time=base.trail_time
	return nav

static func team_cargo(cargo: Array,team: int) -> Array:
	var result: Array=[]
	for item in cargo:
		if item.team==team:result.append(item)
	return result

var city_wide_buildings: Array=[]

static func tick_resources(state: Dictionary,world: Dictionary,buildings: Array,economy_time: float,dt: float,tile:=Vector2i(-1,-1),nav:LocalNavigation=null) -> bool:
	Aside.breathe()
	var changed:=ForestryScript.natural_regrowth(state,world,dt,buildings,nav)>0
	# Wild game breeds, feeds wolves and returns only while some is left.
	var wolves:=GamePopulation.wolves_near(state,tile.x,tile.y) if tile.x>=0 else 0
	if GamePopulation.tick(world,economy_time,dt,wolves,float(state.get("time",economy_time))):changed=true
	for resource in world.resources:
		if resource.get("cleared",false):
			if not resource.get("removed",false) or float(resource.get("amount",0))>0:
				resource.removed=true;resource.amount=0;world.revision=int(world.get("revision",0))+1;changed=true
			resource.erase("respawnAt")
			continue
		if resource.get("kind","")=="game":continue
		if resource.has("respawnAt") and float(resource.respawnAt)<=economy_time:
			if resource.kind=="tree" and (ForestryScript.occupied(resource,buildings) or ForestryScript.on_road(resource,world,state.time,nav)):
				resource.respawnAt=economy_time+90.
				continue
			resource.removed=false
			resource.amount=resource.get("capacity",96)
			resource.erase("respawnAt")
			world.revision=int(world.get("revision",0))+1
			changed=true
	return changed

const LandMarket=preload("res://scripts/land_market.gd")
const GamePopulation=preload("res://scripts/game_population.gd")

func tick(state: Dictionary,city: Dictionary,base: LocalNavigation,dt: float,cells: Array,basic_dt: float=-1.0,harvest:float=1.,output_plan:Dictionary={}) -> bool:
	Aside.breathe()
	delivery_points.clear()
	var owner_city:=LandMarket.Budget.parent_of(state,city)
	var changed:=false
	var world: Dictionary=city.world
	var economy: Dictionary=city.economy
	var realm: Dictionary=economy.realms[city.team]
	var stores := Econ.storage_counts(city_wide_buildings if not city_wide_buildings.is_empty() else economy.buildings)
	var real_dt:=dt
	var rate:=Shifts.RECIPE_RATE if roster.has("workPhases") else 1.
	var attendance:Dictionary=output_plan.get("attendance",{})
	var farm_rate:float=output_plan.get("crop",harvest*rate/4.5*PRIMARY_FOOD_WORK_FACTOR)
	var on_shift:=func(kind:String)->float:
		if not attendance.has(kind):attendance[kind]=Shifts.available(roster,kind,float(state.get("time",0)),real_dt)
		return float(attendance[kind])
	# Goods in transit and living resources keep their normal clock.
	var terrain_modifiers:=Bonuses.terrain(cells,city)
	changed=tick_resources(state,world,economy.buildings,economy.time,dt,Vector2i(int(city.get("c",-1)),int(city.get("r",-1))),base)
	# On reload, continue above all persisted cargo IDs so their paths stay separate.
	for cargo in economy.cargo:
		if cargo.has("portCargoId"):next_cargo_id=maxi(next_cargo_id,int(cargo.portCargoId)+1)
	for key in world.get("workers",{}):
		var worker:Dictionary=world.workers[key]
		# DistrictBuilders.attach registers the actual builder here for local
		# queries. Its shift and action were already set by construction.
		if worker.get("kind","")=="builder":continue
		var kind:="gather_"+str(key).trim_prefix("basic:") if str(key).begins_with("basic:") else str(worker.get("kind",""))
		worker.offDuty=on_shift.call(kind)<=0. and kind!="market_woman"
		worker.working=false
		worker.moving=false
		if worker.get("kind")=="farm":
			# A full store skips farm_sim.work. Keep the assigned crew at
			# rest instead of blinking them on for each brief sale of grain.
			# Active farms still select their visible crew in Farming.work.
			var index:=int(worker.get("building",-1))
			var farm:Dictionary=economy.buildings[index] if index>=0 and index<economy.buildings.size() else {}
			var slot:=int(str(key).get_slice(":",2))
			worker.visible=worker.get("visible",false) and not worker.offDuty and farm.get("type","")=="farm" \
				and farm.get("ready",false) and not farm.get("disabled",false) and float(farm.get("hp",0))>0. \
				and slot<minf(4.,float(farm.get("assigned",0.)))
	if int(world.get("revision",0))!=seen_revision:synchronize(base,world,economy.buildings)
	for well in economy.buildings:
		if well.type!="well" or not well.get("ready",false) or well.get("disabled",false) or float(well.get("hp",0))<=0:continue
		dt=on_shift.call(str(well.type))
		if dt<=0:
			well.status="Off-work hours"
			continue
		var pending_water:=0.0
		for cargo in economy.cargo:
			if cargo.team==city.team and cargo.key=="water":pending_water+=cargo.amount
		var water_full:=float(realm.resources.get("water",0))+pending_water>=Econ.storage_limit_for_counts(stores,"water")
		var well_assigned:=float(well.get("assigned",0))
		if well_assigned>0 and float(realm.resources.get("water",0))+pending_water<Econ.storage_limit_for_counts(stores,"water"):
			var hall_for_worker: Variant=null
			for b in economy.buildings:
				if b.type=="hall" and b.get("ready",false):hall_for_worker=b;break
			if hall_for_worker!=null:
				if not world.has("workers"):world.workers={}
				var worker_id:="job:"+str(economy.buildings.find(well))
				if not world.workers.has(worker_id):
					var start: Variant=base.nearest(shift_start(hall_for_worker,well))
					if start!=null:world.workers[worker_id]={"x":start.x,"z":start.z,"team":city.team,"kind":"well"}
				if world.workers.has(worker_id):
					var worker: Dictionary=world.workers[worker_id]
					var nav:=actor_nav(worker_navs,worker_id,base)
					var bonus: float=Bonuses.workplace(state,city,"well",terrain_modifiers,city_wide_buildings)
					var work_dt: float=dt*well.efficiency*bonus
					if nav.move(worker,Nav.door(well),work_dt,3.0,true):
						worker.working=true;worker.action="water"
						worker.heading=atan2(well.x-worker.x,well.z-worker.z)
						well.status="Produces water"
						well.timer=float(well.get("timer",0))+work_dt*rate/4.5*float(well.get("fixtureOutput",1.))
						var definition: Dictionary=Econ.DATA.data.buildings.well
						if well.timer+0.00000001>=float(definition.cycle):
							well.timer=maxf(0,well.timer-definition.cycle)
							var p:=Nav.door(well)
							economy.cargo.append({"x":p.x,"z":p.z,"key":"water","amount":definition.rate,"parent":well.get("parent",0),"team":city.team,"portCargoId":next_cargo_id})
							next_cargo_id+=1;changed=true
		elif water_full:well.status="Water store full"
		else:well.status="Waiting for workers"
	for fisher in economy.buildings:
		if fisher.type!="fisher" or not fisher.get("ready",false) or fisher.get("disabled",false) or float(fisher.get("hp",0))<=0:continue
		dt=on_shift.call(str(fisher.type))
		if dt<=0:
			fisher.status="Off-work hours"
			continue
		var full:=not Econ.food_production_allowed(realm.resources,team_cargo(economy.cargo,city.team),"fish",float(Econ.DATA.data.buildings.fisher.rate),Econ.storage_limit_for_counts(stores,"fish"))
		var fisher_assigned:=float(fisher.get("assigned",0))
		if fisher_assigned>0 and not full:
			var bonus: float=Bonuses.workplace(state,city,"fisher",terrain_modifiers,city_wide_buildings)
			var amount:=Fisheries.harvest(cells,state,city,fisher,Econ.DATA.data.buildings.fisher,dt*fisher.efficiency*bonus,base,rate*PRIMARY_FOOD_WORK_FACTOR*float(fisher.get("fixtureOutput",1.)))
			if amount>0:
				var p:=Nav.door(fisher)
				economy.cargo.append({"x":p.x,"z":p.z,"key":"fish","amount":amount,"sellerFamily":fisher.get("ownerFamily","") if fisher.has("tenure") else "","parent":fisher.get("parent",0),"team":city.team,"portCargoId":next_cargo_id})
				next_cargo_id+=1;changed=true
		elif full:fisher.status="Food store full"
		else:fisher.status="Waiting for workers"
	for hunter in economy.buildings:
		if hunter.type!="hunter" or not hunter.get("ready",false) or hunter.get("disabled",false) or float(hunter.get("hp",0))<=0:continue
		dt=on_shift.call(str(hunter.type))
		if dt<=0:
			hunter.status="Off-work hours"
			continue
		var food_full:=not Econ.food_production_allowed(realm.resources,team_cargo(economy.cargo,city.team),"meat",float(Econ.DATA.data.buildings.hunter.rate),Econ.storage_limit_for_counts(stores,"meat"))
		var hunter_assigned:=float(hunter.get("assigned",0))
		if hunter_assigned>0 and not food_full:
			var bonus: float=Bonuses.workplace(state,city,"hunter",terrain_modifiers,city_wide_buildings)
			var nav:=actor_nav(worker_navs,str(economy.buildings.find(hunter)),base)
			var amount:=Gather.gather_tree(economy,world,hunter,dt*hunter.efficiency*bonus,nav,rate/4.5*PRIMARY_FOOD_WORK_FACTOR*float(hunter.get("fixtureOutput",1.)))
			if amount>0:
				var p:=Nav.door(hunter)
				economy.cargo.append({"x":p.x,"z":p.z,"key":"meat","amount":amount,"sellerFamily":hunter.get("ownerFamily","") if hunter.has("tenure") else "","parent":hunter.get("parent",0),"team":city.team,"portCargoId":next_cargo_id,"textileSource":"hunter"})
				next_cargo_id+=1;changed=true
		elif food_full:hunter.status="Food store full"
		else:hunter.status="Waiting for workers"
	for farm in economy.buildings:
		if farm.type!="farm" or not farm.get("ready",false) or farm.get("disabled",false) or float(farm.get("hp",0))<=0:continue
		dt=on_shift.call(str(farm.type))
		if dt<=0:
			farm.status="Off-work hours"
			continue
		var full:=not Econ.food_production_allowed(realm.resources,team_cargo(economy.cargo,city.team),"grain",float(Econ.DATA.data.buildings.farm.rate),Econ.storage_limit_for_counts(stores,"grain"))
		if float(farm.get("assigned",0))>0 and not full:
			var bonus: float=Bonuses.workplace(state,city,"farm",terrain_modifiers,city_wide_buildings)
			var work_dt:=dt*float(farm.efficiency)*bonus
			farm.timer=float(farm.get("timer",0))+farm_sim.work(state,city,farm,work_dt,base)*farm_rate*float(farm.get("fixtureOutput",1.))
			var definition: Dictionary=Econ.DATA.data.buildings.farm
			if farm.timer+0.00000001>=float(definition.cycle):
				farm.timer=maxf(0,farm.timer-definition.cycle)
				var p:=Nav.door(farm)
				var fields:=farm_sim.fields_for_farm(city,farm)
				var plot:Dictionary=fields[int(farm.get("harvestNumber",0))%fields.size()] if not fields.is_empty() else {}
				farm.harvestNumber=int(farm.get("harvestNumber",0))+1
				var producer:Dictionary=plot if plot.has("tenure") else farm
				economy.cargo.append({"x":p.x,"z":p.z,"key":"grain","amount":definition.rate,"sellerFamily":producer.get("ownerFamily","") if producer.has("tenure") else "","parent":farm.get("parent",0),"team":city.team,"portCargoId":next_cargo_id})
				next_cargo_id+=1;changed=true
		elif full:farm.status="Food store full"
		else:farm.status="Waiting for workers"
	for building in economy.buildings:
		if building.type not in ["saw","mill","bakery","pottery_kiln","mason","bronze_foundry","cartwright","coal","smelter","smith","vegetable_garden","orchard","dairy","spice_garden","coffee_farm","flax_farm","silk_farm","dye_garden","cocoa_farm","rubber_farm","weaver","jeweler","silk_weaver","perfumery","chocolatier","electronics_factory","pasture","printer","nitrate","powdermill","steelworks","engineworks","refinery","powerplant","autofactory","watermill","windmill","master_workshop","armor_workshop"] or not building.get("ready",false) or building.get("disabled",false) or float(building.get("hp",0))<=0:continue
		dt=on_shift.call(str(building.type))
		if dt<=0:
			building.status="Off-work hours"
			continue
		var definition: Dictionary=Econ.DATA.data.buildings[building.type]
		var key: String=definition.out
		var ingredients: Dictionary=definition.get("input",{})
		var incoming:=0.0
		for cargo in economy.cargo:
			if cargo.team==city.team and cargo.key==key:incoming+=float(cargo.amount)
		var cap:=Econ.storage_limit_for_counts(stores,key)
		var full:=not Econ.food_production_allowed(realm.resources,team_cargo(economy.cargo,city.team),key,float(definition.rate),cap,ingredients) if key in Econ.DATA.data.food_keys else float(realm.resources.get(key,0))+incoming>=cap
		if full:building.status="Store full";continue
		if not LandMarket.supply(owner_city,building,ingredients,false):building.status="Waiting for raw materials or purchase money";continue
		if float(building.get("assigned",0))<=0:building.status="Waiting for workers";continue
		var hall_for_worker: Variant=null
		for b in economy.buildings:
			if b.type=="hall" and b.get("ready",false):hall_for_worker=b;break
		if hall_for_worker==null:continue
		if not world.has("workers"):world.workers={}
		var worker_id:="job:"+str(economy.buildings.find(building))
		if not world.workers.has(worker_id):
			var start: Variant=base.nearest(shift_start(hall_for_worker,building))
			if start!=null:world.workers[worker_id]={"x":start.x,"z":start.z,"team":city.team,"kind":building.type}
		if not world.workers.has(worker_id):continue
		var worker: Dictionary=world.workers[worker_id]
		var nav:=actor_nav(worker_navs,worker_id,base)
		var work_dt:=dt*float(building.efficiency)*(1.+float(building.get("skillBonus",0)))*Bonuses.workplace(state,city,building.type,terrain_modifiers,city_wide_buildings)
		if building.type=="pasture":
			work_dt*=clampf(float(building.get("mythicHerd",6))/6.0,0.0,1.0)
			if work_dt<=0:building.status="The herd is empty · restock it from the building menu";continue
		if not nav.move(worker,Nav.door(building),work_dt,3.0,true):building.status="The worker is on the way";continue
		if float(building.get("fixtureOutput",1.))<=0.:building.status="Needs a forge or an oven";continue
		if building.type in ["vegetable_garden","orchard","spice_garden","coffee_farm","flax_farm","dye_garden","cocoa_farm","rubber_farm"]:
			work_dt*=harvest
		worker.working=work_dt>0.0
		worker.action={"saw":"saw","mill":"mill","bakery":"bake","pottery_kiln":"pottery","mason":"dress_stone",
			"weaver":"weave","silk_weaver":"weave",
			"vegetable_garden":"farm","orchard":"farm","spice_garden":"farm","coffee_farm":"farm",
			"flax_farm":"farm","silk_farm":"farm","dye_garden":"farm","cocoa_farm":"farm","rubber_farm":"farm",
			"pasture":"herd","master_workshop":"saw","armor_workshop":"forge","smith":"forge",
			"bronze_foundry":"forge","smelter":"forge","steelworks":"forge","watermill":"mill","windmill":"mill",
			"cartwright":"saw","coal":"dig","nitrate":"dig","powdermill":"mill","printer":"study",
			"dairy":"pottery","chocolatier":"bake"}.get(building.type,"work")
		worker.heading=atan2(building.x-worker.x,building.z-worker.z)
		building.status="Producing";building.timer=float(building.get("timer",0))+work_dt*rate/4.5*float(building.get("fixtureOutput",1.))
		if building.timer+0.00000001>=float(definition.cycle):
			building.timer=maxf(0,building.timer-definition.cycle)
			LandMarket.supply(owner_city,building,ingredients,true)
			if key=="power":
				realm.resources.power=minf(cap,float(realm.resources.get("power",0))+float(definition.rate));changed=true;continue
			var p:=Nav.door(building)
			economy.cargo.append({"x":p.x,"z":p.z,"key":key,"amount":definition.rate,"sellerFamily":building.get("ownerFamily","") if building.has("tenure") else "","parent":building.get("parent",0),"team":city.team,"portCargoId":next_cargo_id})
			next_cargo_id+=1;changed=true
	for study in economy.buildings:
		if study.type not in ["study","scriptorium","library","academy","school","university","monastery","chapel","observatory","public_school","high_school","polytechnic","laboratory"] or not study.get("ready",false) or study.get("disabled",false) or float(study.get("hp",0))<=0:continue
		dt=on_shift.call(str(study.type))
		if dt<=0:
			study.status="Off-work hours";study.researchActivity=0
			continue
		if float(study.get("assigned",0))<=0:study.researchActivity=0;study.status="Waiting for workers";continue
		var hall_for_worker: Variant=null
		for b in economy.buildings:
			if b.type=="hall" and b.get("ready",false):hall_for_worker=b;break
		if hall_for_worker==null:continue
		if not world.has("workers"):world.workers={}
		var worker_id:="job:"+str(economy.buildings.find(study))
		if not world.workers.has(worker_id):
			var start: Variant=base.nearest(shift_start(hall_for_worker,study))
			if start!=null:world.workers[worker_id]={"x":start.x,"z":start.z,"team":city.team,"kind":study.type}
		if not world.workers.has(worker_id):continue
		var worker: Dictionary=world.workers[worker_id];var nav:=actor_nav(worker_navs,worker_id,base)
		var work_dt:=dt*float(study.efficiency)*Bonuses.workplace(state,city,study.type,terrain_modifiers,city_wide_buildings)
		var arrived:=nav.move(worker,Nav.door(study),work_dt,3.0,true)
		study.researchActivity=1.0 if arrived and work_dt>0 else 0.0
		study.status="Scholars are researching" if arrived else "Scholars are heading to work"
		if arrived:worker.working=true;worker.action="study";worker.heading=atan2(study.x-worker.x,study.z-worker.z)
	for lumber in economy.buildings:
		if lumber.type!="lumber" or not lumber.get("ready",false) or lumber.get("disabled",false) or float(lumber.get("hp",0))<=0:continue
		dt=on_shift.call(str(lumber.type))
		if dt<=0:
			lumber.status="Off-work hours"
			continue
		var stock: Dictionary=realm.resources
		var pending_wood:=0.0
		for cargo in economy.cargo:
			if cargo.team==city.team and cargo.key=="wood":pending_wood+=cargo.amount
		var wood_full:=float(stock.get("wood",0))+pending_wood>=Econ.storage_limit_for_counts(stores,"wood")
		var assigned: float=lumber.get("assigned",0)
		if assigned>0 and float(stock.get("wood",0))+pending_wood<Econ.storage_limit_for_counts(stores,"wood"):
			var bonus: float=Bonuses.workplace(state,city,"lumber",terrain_modifiers,city_wide_buildings)
			var worker_dt: float = dt*lumber.efficiency*bonus
			var id:=str(economy.buildings.find(lumber))
			var nav:=actor_nav(worker_navs,id,base)
			# Only shorten felling time. The actual walk, finite tree yield
			# and the haul from the lumber yard still constrain supply.
			var amount:=Gather.gather_tree(economy,world,lumber,worker_dt,nav,rate/4.*WOOD_WORK_FACTOR*float(lumber.get("fixtureOutput",1.)))
			if amount>0:
				var p:=Nav.door(lumber)
				economy.cargo.append({"x":p.x,"z":p.z,"key":"wood","amount":amount,"sellerFamily":lumber.get("ownerFamily","") if lumber.has("tenure") else "","parent":lumber.get("parent",0),"team":city.team,"portCargoId":next_cargo_id,"textileSource":"lumber"})
				next_cargo_id+=1;changed=true
		elif wood_full:lumber.status="Store full: Wood"
		else:lumber.status="Waiting for workers"
	for mine in economy.buildings:
		if not Minerals.TYPES.has(mine.type) or not mine.get("ready",false) or mine.get("disabled",false) or float(mine.get("hp",0))<=0:continue
		dt=on_shift.call(str(mine.type))
		if dt<=0:
			mine.status="Off-work hours"
			continue
		var definition: Dictionary=Econ.DATA.data.buildings[mine.type]
		var output: String=definition.out
		var incoming:=0.0
		for cargo in economy.cargo:
			if cargo.team==city.team and cargo.key==output:incoming+=float(cargo.amount)
		var full:=float(realm.resources.get(output,0))+incoming>=Econ.storage_limit_for_counts(stores,output)
		var ingredients: Dictionary=definition.get("input",{})
		if float(mine.get("assigned",0))>0 and not full and LandMarket.supply(owner_city,mine,ingredients,false):
			var hall_for_worker: Variant=null
			for b in economy.buildings:
				if b.type=="hall" and b.get("ready",false):hall_for_worker=b;break
			if hall_for_worker!=null:
				if not world.has("workers"):world.workers={}
				var worker_id:="job:"+str(economy.buildings.find(mine))
				if not world.workers.has(worker_id):
					var start: Variant=base.nearest(shift_start(hall_for_worker,mine))
					if start!=null:world.workers[worker_id]={"x":start.x,"z":start.z,"team":city.team,"kind":mine.type}
				if world.workers.has(worker_id):
					var worker: Dictionary=world.workers[worker_id]
					var nav:=actor_nav(worker_navs,worker_id,base)
					worker.working=false
					var work_dt: float=dt*float(mine.efficiency)*Bonuses.workplace(state,city,mine.type,terrain_modifiers,city_wide_buildings)
					if nav.move(worker,Nav.door(mine),work_dt,3.0,true):
						worker.working=true;worker.action="dig" if mine.type=="claypit" and state.ages[city.team]==0 else "mine"
						worker.heading=atan2(mine.x-worker.x,mine.z-worker.z)
						var mined:=Minerals.harvest(world,mine,definition,work_dt,rate/4.5*(STONE_WORK_FACTOR if output=="stone" else 1.0)*float(mine.get("fixtureOutput",1.))*MineGear.bonus(mine))
						if mined>0:
							LandMarket.supply(owner_city,mine,ingredients,true)
							var p:=Nav.door(mine)
							economy.cargo.append({"x":p.x,"z":p.z,"key":output,"amount":mined,"traceGood":world.get("traceGood",""),"sellerFamily":mine.get("ownerFamily","") if mine.has("tenure") else "","parent":mine.get("parent",0),"team":city.team,"portCargoId":next_cargo_id})
							next_cargo_id+=1;changed=true
		elif full:mine.status="Store full: "+str(Econ.DATA.data.resource_names.get(output,output))
		elif not LandMarket.supply(owner_city,mine,ingredients,false):mine.status="Waiting for raw materials or purchase money"
		else:mine.status="Waiting for workers"
	for forester in economy.buildings:
		if forester.type!="forester" or not forester.get("ready",false) or forester.get("disabled",false) or float(forester.get("hp",0))<=0:continue
		dt=on_shift.call(str(forester.type))
		if dt<=0:
			forester.status="Off-work hours"
			continue
		if float(forester.get("assigned",0))<=0:forester.status="Waiting for workers";continue
		var id:=str(economy.buildings.find(forester));var nav:=actor_nav(worker_navs,id,base)
		var work_dt:=dt*float(forester.efficiency)*Bonuses.workplace(state,city,"forester",terrain_modifiers,city_wide_buildings)
		ForestryScript.plant(economy,world,forester,work_dt,nav,rate*float(forester.get("fixtureOutput",1.)))
	dt=real_dt
	if tick_basic(city,base,city.get("basicAssigned",{}),basic_dt if basic_dt>=0 else dt,state,stores,attendance if basic_dt==real_dt else {}):changed=true
	if int(world.get("revision",0))!=seen_revision:synchronize(base,world,economy.buildings);changed=true
	var hall: Variant=null
	for b in economy.buildings:
		if b.type=="hall" and b.get("ready",false):hall=b;break
	if hall==null:return changed
	for cargo in economy.cargo.duplicate():
		if not Econ.DATA.data.resource_names.has(cargo.get("key","")):continue
		if not cargo.has("portCargoId"):cargo.portCargoId=next_cargo_id;next_cargo_id+=1
		var id:=str(int(cargo.portCargoId))
		var nav:=actor_nav(cargo_navs,id,base)
		var depot_type: String="warehouse" if cargo.key in Econ.DATA.data.material_keys else ("cellar" if cargo.key in Econ.DATA.data.food_keys else "")
		var depot: Variant=null
		if not depot_type.is_empty():
			for b in economy.buildings:
				if b.type==depot_type and b.team==cargo.team and b.get("ready",false) and float(b.get("hp",0))>0:depot=b;break
		var parent_index: int=int(cargo.get("parent",-1))
		var target: Dictionary=depot if depot!=null else (economy.buildings[parent_index] if parent_index>=0 and parent_index<economy.buildings.size() else hall)
		if target.get("virtual",false):
			# The town hall stands on another tile. The load leaves by the
			# side facing the town and never heads for the middle of this one.
			# A new wall or building can close the way out later.
			if not cargo.get("exit") is Dictionary or int(cargo.get("pathFailure",0))>0 or (cargo.exit.has("open") and not nav.is_open(cargo.exit.x,cargo.exit.z)):
				cargo.exit=leave_for_town(city,base,cargo)
				if cargo.has("pathFailure"):
					cargo.erase("pathFailure")
					cargo.exitTries=int(cargo.get("exitTries",0))+1
					if cargo.exitTries>3:cargo.exit.erase("open")
			if nav.move(cargo,cargo.exit,dt,4.0,true) or not cargo.exit.has("open"):
				if unload(city,owner_city,realm,stores,cargo,id):changed=true
			continue
		var entry:Variant=Nav.door(target)
		if target.type in ["hall","warehouse","cellar"] and (int(cargo.get("pathFailure",0))>0 or not nav.is_open(entry.x,entry.z)):
			entry=nav.loading_bay(target,cargo)
			if entry==null and depot!=null:
				entry=nav.loading_bay(hall,cargo)
			if entry==null:
				cargo.moving=false
				continue
		if nav.move(cargo,entry,dt,4.0,true):
			if depot==null and target.has("parent") and target.parent!=null:
				cargo.parent=target.parent
				continue
			if unload(city,owner_city,realm,stores,cargo,id):changed=true
	return changed

const Village=preload("res://scripts/village_economy.gd")

func unload(city:Dictionary,owner_city:Dictionary,realm:Dictionary,stores:Variant,cargo:Dictionary,id:String)->bool:
	Aside.breathe()
	var changed:=false
	var key: String=cargo.key
	var used: float=Econ.food_storage_total(realm.resources) if key in Econ.DATA.data.food_keys else float(realm.resources.get(key,0))
	var free:=maxf(0,Econ.storage_limit_for_counts(stores,key)-used)
	var unloaded:=minf(float(cargo.amount),Village.capacity(city,free))
	var public_share:=LandMarket.deliver(owner_city,str(cargo.get("sellerFamily","")),key,unloaded)
	Village.deposit(city,realm.resources,key,public_share)
	cargo.amount-=unloaded
	if unloaded>0:
		record_delivery(realm,city.economy.time,key,unloaded)
		if cargo.has("traceGood"):
			var finds:=Minerals.byproduct(cargo.traceGood,key,unloaded)
			for good in finds:
				var share:=LandMarket.deliver(owner_city,str(cargo.get("sellerFamily","")),good,finds[good])
				Village.deposit(city,realm.resources,good,share)
				record_delivery(realm,city.economy.time,good,finds[good])
		if cargo.has("textileSource"):
			Clothing.collected(realm.resources,str(cargo.textileSource),unloaded,float(realm.get("pop",0)))
		delivery_points.append(Vector2(cargo.x,cargo.z))
		changed=true
	if cargo.amount<=0.00001:city.economy.cargo.erase(cargo);cargo_navs.erase(id)
	else:cargo.status="Store full"
	return changed

# A new hand walks in from the hall. On a neighbouring tile there is none,
# so the crew starts at the workplace it was sent to.
static func shift_start(hall:Dictionary,workplace:Dictionary)->Dictionary:
	return Nav.door(workplace if hall.get("virtual",false) else hall)

# "open" is missing when the load stands on enclosed or flooded ground. The
# crew then hands it over where it is, so nothing is ever stranded.
static func leave_for_town(city:Dictionary,nav:LocalNavigation,from:Dictionary)->Dictionary:
	var town:Dictionary=city.get("townSide",{"x":0.,"z":0.})
	var way:Variant=nav.town_exit(from,Vector2(town.x,town.z))
	if way==null:return {"x":from.x,"z":from.z}
	return {"x":way.x,"z":way.z,"open":true}

func tick_basic(city: Dictionary,base: LocalNavigation,assigned: Dictionary,dt: float,state: Dictionary,stores: Variant=null,attendance:Dictionary={}) -> bool:
	Aside.breathe()
	var economy: Dictionary=city.economy
	var world: Dictionary=city.world
	var stock: Dictionary=economy.realms[city.team].resources
	if stores == null:stores = Econ.storage_counts(city_wide_buildings if not city_wide_buildings.is_empty() else economy.buildings)
	var hall: Variant=null
	for b in economy.buildings:
		if b.type=="hall" and b.get("ready",false):hall=b;break
	if hall==null:return false
	var definitions: Dictionary={"berries":{"type":"berries","kind":"berry","rate":6,"cycle":8},"wood":{"type":"lumber","kind":"tree","rate":8,"cycle":6},"stone":{"type":"quarry","kind":"stone","rate":6,"cycle":6},"clay":{"type":"claypit","kind":"clay","rate":6,"cycle":9}}
	var changed:=false
	var remote:=city.has("districtOf")
	for key in ["berries","wood","stone","clay"]:
		var count: float=assigned.get(key,0)
		var rate:=Shifts.RECIPE_RATE if roster.has("workPhases") else 1.
		var shift:="gather_"+str(key)
		var work_seconds:=float(attendance[shift]) if attendance.has(shift) else Shifts.available(roster,shift,float(state.get("time",0)),dt)
		if count<=0 or work_seconds<=0:continue
		var used: float=Econ.food_storage_total(stock) if key=="berries" else float(stock.get(key,0))
		var free:=maxf(0,Econ.storage_limit_for_counts(stores,key)-used)
		if free<=0:continue
		if not remote and city.get("gatherAway",{}).has(key):continue
		if remote and city.get("basicHaul",{}).has(key):
			if carry_home(city,stock,key,work_seconds,free):changed=true
			continue
		var d: Dictionary=definitions[key]
		# A party shares one trip. Larger baskets require proportionally
		# more picking time and still draw the whole load from the bush.
		if key=="berries" and count>=1.5:
			d.rate=12.
			d.cycle=16.
		if remote:
			# Everyone who walks that far brings a full back load. It takes
			# as much cutting or picking for each unit as it does at home.
			var load:=REMOTE_LOAD*maxf(1.,ceilf(count))
			d.cycle=float(d.cycle)*load/float(d.rate)
			d.rate=load
		var basic: Dictionary={"type":d.type,"resourceKind":d.kind,"workerKey":"basic:"+key,"team":city.team,"x":hall.x,"z":hall.z,"reach":GATHER_REACH}
		if remote:
			var camp:=town_edge(city,base)
			if camp.is_empty():continue
			basic.merge({"x":camp.x,"z":camp.z,"landEntry":{"x":camp.x,"z":camp.z}},true)
		var bonus: float=Bonuses.basic(state,city,"basic_stone" if key=="stone" else d.type)
		var nav:=actor_nav(worker_navs,"basic:"+key,base)
		# An untrained gatherer can supply a small founding camp. Stone
		# and wood still take longer than berries and require a real haul.
		var effort:=3. if key=="berries" else 4. if key=="wood" else 5.
		var amount:=Gather.gather_tree(economy,world,basic,work_seconds*count/effort*bonus,nav,rate/4.5*(WOOD_WORK_FACTOR if key=="wood" else STONE_WORK_FACTOR if key in ["stone","clay"] else PRIMARY_FOOD_WORK_FACTOR),work_seconds,d)
		if amount>0 and remote:
			# From here the load is carried over the neighbouring ground to
			# the hall, and the gatherer has to come all the way back.
			var walk:=Vector2(basic.x,basic.z).distance_to(Vector2(city.townSide.x,city.townSide.z))/3.
			if not city.has("basicHaul"):city.basicHaul={}
			city.basicHaul[key]={"amount":amount,"out":walk,"back":walk}
			world.workers[basic.workerKey].visible=false
			continue
		if amount>0:
			var delivered:=minf(amount,free)
			stock[key]=float(stock.get(key,0))+delivered
			if amount>delivered:
				# A second producer can fill the store during the return
				# journey. Keep the rest at the hall until space opens.
				var carrier:Dictionary=world.workers[basic.workerKey]
				carrier.phase="return"
				carrier.carried=amount-delivered
			record_delivery(economy.realms[city.team],economy.time,key,delivered)
			if key in ["berries","wood"]:
				Clothing.collected(stock,"berries" if key=="berries" else "lumber",delivered,float(economy.realms[city.team].get("pop",0)))
			var worker: Dictionary=world.workers[basic.workerKey]
			delivery_points.append(Vector2(worker.x,worker.z))
			changed=true
	return changed

func carry_home(city:Dictionary,stock:Dictionary,key:String,seconds:float,free:float)->bool:
	Aside.breathe()
	var haul:Dictionary=city.basicHaul[key]
	if float(haul.amount)<=0.:
		haul.back=float(haul.back)-seconds
		if haul.back<=0.:
			city.basicHaul.erase(key)
			var worker:Variant=city.world.get("workers",{}).get("basic:"+key)
			if worker is Dictionary:worker.visible=true
		return false
	haul.out=float(haul.out)-seconds
	if haul.out>0.:return false
	var delivered:=minf(float(haul.amount),free)
	haul.amount=float(haul.amount)-delivered
	stock[key]=float(stock.get(key,0))+delivered
	var realm:Dictionary=city.economy.realms[city.team]
	record_delivery(realm,city.economy.time,key,delivered)
	if key in ["berries","wood"]:
		Clothing.collected(stock,"berries" if key=="berries" else "lumber",delivered,float(realm.get("pop",0)))
	return true

# The spot on this tile's edge where gatherers from the town come and go.
var edge_camp:Dictionary={}
var edge_revision:=-1
func town_edge(city:Dictionary,nav:LocalNavigation)->Dictionary:
	if edge_revision==nav.revision:return edge_camp
	if not edge_camp.is_empty() and nav.is_open(edge_camp.x,edge_camp.z):return edge_camp
	edge_revision=nav.revision
	edge_camp={}
	var town:Dictionary=city.get("townSide",{"x":0.,"z":0.})
	var start:Variant=nav.nearest({"x":clampf(town.x,-108.,108.),"z":clampf(town.z,-93.,93.)},60)
	if start!=null:edge_camp=leave_for_town(city,nav,start)
	return edge_camp

static func record_delivery(realm: Dictionary,seconds: float,key: String,amount: float) -> void:
	if amount<=0:return
	if not realm.has("deliveryHistory"):realm.deliveryHistory={}
	var minute:=str(floori(seconds/60))
	if not realm.deliveryHistory.has(minute):realm.deliveryHistory[minute]={}
	realm.deliveryHistory[minute][key]=float(realm.deliveryHistory[minute].get(key,0))+amount
	for old in realm.deliveryHistory.keys():
		if int(old)<floori(seconds/60)-5:realm.deliveryHistory.erase(old)
