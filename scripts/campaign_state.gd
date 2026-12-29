class_name CampaignState
extends RefCounted
const Research = preload("res://scripts/research_rules.gd")
const Economy = preload("res://scripts/economy_rules.gd")

static func create_game(seed: int, starts: Array,world_type:="tectonic") -> Dictionary:
	var research: Array = []
	var ages: Array = []
	var settlers: Array = []
	var units: Array = []
	var armies: Array = []
	var explored: Array = []
	for team in starts.size():
		var p: Dictionary = starts[team]
		research.append(Research.new_research())
		ages.append(0)
		settlers.append({"id":team,"team":team,"c":int(p.c),"r":int(p.r),"x":0,"z":0,"path":[],"landed":false,"localTarget":null})
		units.append({"kind":"scout","team":team,"hp":int(Economy.DATA.data.troops.scout.hp),"morale":100})
		armies.append({"team":team,"c":int(p.c),"r":int(p.r),"path":[]})
		explored.append({})
	return {"version":4,"unitBalanceVersion":99,"roadKeyCols":CampaignGrid.COLS,"hydrologyVersion":2,"tempo":"normal","strategyPacingV125":true,"researchBalanceVersion":2,"mapExpansionVersion":2,"worldScaleVersion":2,"geographyVersion":0 if world_type=="inland" else 4 if world_type=="continents" else 7,"coastalStartsVersion":1,"seed":seed,"type":world_type,"difficulty":"normal","time":0,"research":research,"ages":ages,"cities":[],"settlers":settlers,"nextSettler":starts.size(),"units":units,"explorerVersion":1,"armies":armies,"deployments":{},"explored":explored,"visionClock":0,"clock":0,"battle":null,"winner":null,"lakeOutletsV275":true,"naturalShoreV278":true}

static func apply_coastal_starts(state: Dictionary, coastal: Array) -> void:
	state.coastalStartPositions = coastal.duplicate(true)
	for team in coastal.size():
		var p: Dictionary = coastal[team]
		var a: Dictionary = state.settlers[team]
		var army: Dictionary = state.armies[team]
		a.c = int(p.c); a.r = int(p.r); a.x = 0; a.z = 0; a.path = []; a.landed = false; a.localTarget = null
		army.c = int(p.c); army.r = int(p.r); army.path = []

static func reveal(state: Dictionary, team: int, c: int, r: int, radius := 2) -> void:
	for dr in range(-radius,radius+1):
		for dc in range(-radius,radius+1):
			var x := c+dc
			var y := r+dr
			if x < 0 or x >= CampaignGrid.COLS or y < 0 or y >= CampaignGrid.ROWS or abs(dc)+abs(dr) > radius+1: continue
			var key := str(x)+":"+str(y)
			if not state.explored[team].has(key):
				state.explored[team][key] = 1
				if team == 0: state.visionRevision = int(state.get("visionRevision",0))+1

static func seed_from_text(value: String) -> int:
	# JS Array.from iterates Unicode code points; charCodeAt(0) yields a high
	# surrogate for non-BMP points. Arithmetic is unsigned 32-bit.
	var result := 0
	for i in value.length():
		var code := value.unicode_at(i)
		if code > 0xffff: code = 0xd800 + ((code-0x10000) >> 10)
		result = (result*31+code) & 0xffffffff
	return result

static func in_range(a: Dictionary,b: Dictionary,radius: int) -> bool:
	var dc:=absi(int(a.c)-int(b.c));var dr:=absi(int(a.r)-int(b.r))
	return dc<=radius and dr<=radius and dc+dr<=radius+1

# Derived from active berths at the normal visibility cadence. A destroyed
# or disabled beacon leaves the chart intact but no longer reveals units.
static func refresh_beacons(state:Dictionary)->void:
	var lights:=[]
	for city:Dictionary in state.cities:
		if int(state.ages[city.team])<2:continue
		for ctx:Dictionary in preload("res://scripts/district_context.gd").contexts(city):
			var sight:=0
			for building:Dictionary in ctx.economy.buildings:
				var tall:bool=building.type=="lighthouse"
				if not tall and (building.type!="dock" or not building.get("fittings",{}).has("beacon")):continue
				if not preload("res://scripts/port_operations.gd").active(building):continue
				sight=maxi(sight,preload("res://scripts/waterfront.gd").LIGHT_SIGHT if tall else 4)
			if sight>0:
				lights.append({"team":city.team,"c":ctx.c,"r":ctx.r,"sight":sight})
				reveal(state,int(city.team),int(ctx.c),int(ctx.r),sight)
	state.harborLights=lights

static func visible_now(state: Dictionary,team: int,where: Dictionary) -> bool:
	if not where.has("c") or not where.has("r"):return false
	if team==0 and state.get("playerHero") is Dictionary:
		var player:Dictionary=state.playerHero
		var place:Variant=player.get("location")
		if place is Dictionary and place.has("c") and place.has("r") and player.get("calling","")!="" and float(player.get("hp",0))>0. and in_range(place,where,0):return true
	for beacon in state.get("harborLights",[]):
		if int(beacon.team)==team and in_range(beacon,where,int(beacon.get("sight",4))):return true
	for city in state.get("cities",[]):
		if int(city.team)==team and in_range(city,where,maxi(2,int(city.get("radius",1)))):return true
	for band in state.get("settlers",[]):
		if int(band.team)==team and band.get("embarked")==null and in_range(band,where,2):return true
	for army in state.get("armies",[]):
		if int(army.team)==team and army.get("embarked")==null and in_range(army,where,2):return true
	for ship in state.get("ships",[]):
		if int(ship.team)==team and float(ship.get("hp",0))>0 and in_range(ship,where,3 if ship.kind=="dispatch" else 2):return true
	return false
