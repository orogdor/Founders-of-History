class_name AITreasury
extends RefCounted
const Discoveries=preload("res://scripts/world_discoveries.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Era=preload("res://scripts/era_economy.gd")
const Needs=preload("res://scripts/city_needs.gd")
const Research=preload("res://scripts/research_rules.gd")

# Protect only the share not already available in other towns. The
# transition still pays once through EraEconomy, from the entire realm.
static func prepare_transition(state:Dictionary,team:int,towns:Array)->Dictionary:
	var study:Dictionary=state.research[team]
	var age:=int(state.ages[team])
	var lead:Dictionary=towns[0]
	for town:Dictionary in towns:
		town.erase("transitionReserve")
		if float(town.economy.realms[team].pop)>float(lead.economy.realms[team].pop):lead=town
	if age+1>=Research.DATA.data.era_ids.size():return {}
	var gate:=str(Research.DATA.data.era_ids[age+1])
	var wait:Variant=study.get("ageWait")
	if wait is Dictionary:gate=str(wait.id)
	elif study.get("active")!=gate and Research.missing_topics(study,gate,study.get("known",[]))>4:return {}
	var missing:=Era.age_deficit(state,team,gate)
	var costs:Dictionary=Era.DATA.data.era_materials.get(gate,{})
	for key:String in costs:
		var remaining:=float(costs[key])
		for town:Dictionary in towns:
			var stock:Dictionary=town.economy.realms[team].resources
			var have:=Era.edible_supply(stock) if key=="bread" else float(stock.get(key,0))
			var share:=minf(remaining,have)
			if share>0.:
				if not town.has("transitionReserve"):town.transitionReserve={}
				town.transitionReserve[key]=share
				remaining-=share
		if remaining>0.:
			if not lead.has("transitionReserve"):lead.transitionReserve={}
			lead.transitionReserve[key]=float(lead.transitionReserve.get(key,0))+remaining
	return missing

static func tick(state: Dictionary,dt: float) -> void:
	state.treasuryClockV280=float(state.get("treasuryClockV280",0))+dt
	if state.treasuryClockV280<30:return
	state.treasuryClockV280=0
	for team in range(1,state.ages.size()):
		var towns: Array=[]
		for city in state.cities:
			if int(city.team)==team and city.get("districtOf")==null:towns.append(city)
		if towns.is_empty():continue
		var trader:=preload("res://scripts/diplomacy_rules.gd").outlook(state,team)=="Merchant"
		var research: Dictionary=state.research[team];var wait: Variant=research.get("ageWait")
		var deficit:=prepare_transition(state,team,towns)
		for town in towns:
			var missing:Dictionary={}
			for resource in deficit:
				if float(town.get("transitionReserve",{}).get(resource,0))>float(town.economy.realms[team].resources.get(resource,0)):missing[resource]=deficit[resource]
			var village: Dictionary={};var best:=23
			for landmark in state.get("landmarks",[]):
				if Discoveries.village_type(landmark)!="traders":continue
				var d:=absi(int(landmark.c)-int(town.c))+absi(int(landmark.r)-int(town.r))
				if d<best:best=d;village=landmark
			if village.is_empty():continue
			state.explored[team][str(int(village.c))+":"+str(int(village.r))]=true
			var realm: Dictionary=town.economy.realms[team];var stock: Dictionary=realm.resources
			var buildings: Array=town.economy.buildings.duplicate()
			for district in town.get("districts",{}).values():buildings.append_array(district.get("economy",{}).get("buildings",[]))
			var lumber:=false;var quarry:=false
			for b in buildings:
				if not b.get("ready",false) or float(b.get("hp",0))<=0:continue
				var status:=str(b.get("status",""))
				if status.contains("accessible raw materials") or status.contains("deposit is exhausted"):continue
				if b.type=="lumber":lumber=true
				if b.type=="quarry":quarry=true
			var pop:=float(realm.get("pop",3));if pop==0:pop=3
			var hungry:=Needs.food_total(stock)<pop*(3 if trader else 2)
			var want_wood:=float(missing.get("wood",0))>0 or (float(stock.get("wood",0))<40 and not lumber)
			var want_stone:=float(missing.get("stone",0))>0 or (float(stock.get("stone",0))<25 and not quarry)
			if (hungry or want_wood or want_stone) and float(stock.get("gold",0))<12:
				if float(stock.get("wood",0))>=80 and not want_wood:Discoveries.trade_with_village(state,str(village.id),"sell_wood",team)
				elif float(stock.get("stone",0))>=80 and not want_stone:Discoveries.trade_with_village(state,str(village.id),"sell_stone",team)
			if (hungry or float(missing.get("bread",0))>0) and float(stock.get("gold",0))>=12:Discoveries.trade_with_village(state,str(village.id),"buy_food",team)
			if want_wood and float(stock.get("gold",0))>=12:Discoveries.trade_with_village(state,str(village.id),"buy_wood",team)
			if want_stone and float(stock.get("gold",0))>=12:Discoveries.trade_with_village(state,str(village.id),"buy_stone",team)
			# Processed materials the next age still lacks (planks, bronze,
			# iron...) are bought when the village sells them, so a realm
			# without the workshop is not held back for ever.
			for key:String in missing:
				if key in ["wood","stone","bread"] or float(stock.get("gold",0))<24:continue
				Discoveries.trade_with_village(state,str(village.id),"buy_"+key,team)
			if float(stock.get("wood",0))>=maxf(Economy.storage_limit(buildings,"wood")*.9,float(town.get("transitionReserve",{}).get("wood",0))+25.):Discoveries.trade_with_village(state,str(village.id),"sell_wood",team)
			if float(stock.get("stone",0))>=maxf(Economy.storage_limit(buildings,"stone")*.9,float(town.get("transitionReserve",{}).get("stone",0))+25.):Discoveries.trade_with_village(state,str(village.id),"sell_stone",team)
		var gold:=0.0
		for town in towns:gold+=float(town.economy.realms[team].resources.get("gold",0))
		if gold>=80 and research.active!=null and wait==null:Research.buy_research(state,team)
