extends RefCounted

const Builder=preload("res://scripts/builder_sim.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Shifts=preload("res://scripts/resident_shifts.gd")
const Layout=preload("res://scripts/historic_city_layout.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const District=preload("res://scripts/district_context.gd")
const Market=preload("res://scripts/land_market.gd")

const Blocks=preload("res://scripts/urban_blocks.gd")
const Streets=preload("res://scripts/historical_streets.gd")
const TOWN_LOT:=Streets.LOT

static func revisit_core(runtime:Dictionary,revision:int,now:float)->bool:
	if int(runtime.frontageCursor)<runtime.frontages.size() or runtime.frontages.is_empty():return false
	return int(runtime.get("frontagePropertyRevision",-1))!=revision or now>=float(runtime.nextFrontageSurvey)

static func inner_frontages(layout:Dictionary,reserve:Variant,polygon:=PackedVector2Array(),offset:=Vector2.ZERO)->Array:
	if polygon.is_empty():polygon=layout.inner
	if polygon.size()<3:return []
	return Streets.frontages(layout,reserve,polygon,offset)

# Once the core is occupied, extend its gate roads with short two-sided rows.
static func gate_frontages(layout:Dictionary)->Array:
	var result:Array=[]
	if layout.inner.size()<3:return result
	for distance:float in [16.,26.96,37.92,48.88]:
		for gate:Dictionary in layout.gates:
			var opening:=Vector2(gate.x,gate.z)
			var road:=Vector2.DOWN.rotated(-Layout.Profile.angle(gate))
			if road.dot(opening-layout.center)<0.:road=-road
			for side:float in [-1.,1.]:
				var shoulder:=road.orthogonal()*side
				var at:=opening+road*distance+shoulder*9.
				if absf(at.x)>100 or absf(at.y)>84:continue
				var lot:={"type":"house","x":at.x,"z":at.y,"angle":atan2(-shoulder.x,-shoulder.y),"width":TOWN_LOT.x,"depth":TOWN_LOT.y,"streetHome":true,"plannedByCity":true,"interest":0.,"clipped":false,"yardDepth":1.8}
				if not Geometry2D.is_point_in_polygon(at,layout.inner) and Layout.placement_error(layout,lot).is_empty():
					var curb:=opening+road*distance
					lot.streetAddress={"lane":"gate-road%d_%d"%[roundi(opening.x),roundi(opening.y)],"station":distance,"x":curb.x,"z":curb.y}
					result.append(lot)
	return result

# Index the survey once. When a household breaks ground, offer its two
# neighbours first if their doors still face the same surveyed stretch.
static func row_index(entries:Array,tile:Vector2i)->Dictionary:
	var index:Dictionary={}
	for entry:Dictionary in entries:
		if entry.has("tile") and entry.tile!=tile:continue
		var lot:Dictionary=entry.get("lot",entry)
		var cell:=Vector2i((Vector2(lot.x,lot.z)/8.).floor())
		if not index.has(cell):index[cell]=[]
		index[cell].append(lot)
	return index

# Polygonal titles can flare out behind the house. The ends of their
# surveyed curb are stable even when the yard is wide or asymmetrical.
static func curb_span(address:Dictionary,axis:Vector2)->PackedVector2Array:
	var start:Variant=address.get("from")
	var finish:Variant=address.get("to")
	if not start is Dictionary or not finish is Dictionary:return PackedVector2Array()
	if not start.has_all(["x","z"]) or not finish.has_all(["x","z"]):return PackedVector2Array()
	var a:=Vector2(start.x,start.z)
	var b:=Vector2(finish.x,finish.z)
	if not a.is_finite() or not b.is_finite() or a.distance_to(b)<1.8 or absf(a.direction_to(b).dot(axis))<.99:return PackedVector2Array()
	return PackedVector2Array([a,b] if a.dot(axis)<=b.dot(axis) else [b,a])

static func curb_side(current:PackedVector2Array,next:PackedVector2Array)->float:
	if current[0].distance_squared_to(next[1])<=.25:return -1.
	if current[1].distance_squared_to(next[0])<=.25:return 1.
	return 0.

static func row_ends(buildings:Array,index:Dictionary,hamlet:bool)->Array:
	var ends:Array=[]
	var occupied:Dictionary={}
	for b:Dictionary in buildings:
		if b.get("hp",0)>0 and not b.get("virtual",false):
			occupied[Vector2i(roundi(b.x),roundi(b.z))]=true
	for i in range(buildings.size()-1,-1,-1):
		var b:Dictionary=buildings[i]
		var address:Dictionary=b.get("streetAddress",{})
		if address.is_empty() or not b.get("streetHome",false) or b.get("hp",0)<=0:continue
		var yaw:=float(b.get("buildingRotationV228",0.))
		var axis:=Vector2.RIGHT.rotated(-yaw)
		var frontage:=curb_span(address,axis)
		var occupied_width:=TOWN_LOT.x
		# Street houses stand on the front line of their plot, not at its
		# centre. Measure neighbours from the plot itself.
		var base:=Vector2(b.x,b.z)
		var parcel:=preload("res://scripts/house_site_plans.gd").saved_parcel(b)
		if parcel.size()>=3:
			var left:=INF
			var right:=-INF
			var back:=INF
			var front:=-INF
			var inward:=Vector2.DOWN.rotated(-yaw)
			for vertex:Vector2 in parcel:
				var projection:float=(vertex-Vector2(b.x,b.z)).dot(axis)
				left=minf(left,projection);right=maxf(right,projection)
				var depth_at:float=(vertex-Vector2(b.x,b.z)).dot(inward)
				back=minf(back,depth_at);front=maxf(front,depth_at)
			occupied_width=clampf(right-left,4.,24.)
			if b.get("houseDesignV354",{}).has("streetLineV1"):base+=axis*(left+right)*.5+inward*(back+front)*.5
		if frontage.size()==2:
			occupied_width=frontage[0].distance_to(frontage[1])
			var curb_mid:=(frontage[0]+frontage[1])*.5
			base+=axis*(curb_mid-base).dot(axis)
		for hand:float in [-1.,1.]:
			var shift:=axis*hand*((occupied_width+TOWN_LOT.x)*.5+.01)
			var at:=base+shift
			var key:=Vector2i(at.round())
			if frontage.is_empty() and occupied.has(key):continue
			var cell:=Vector2i((at/8.).floor())
			var door:=Vector2(address.x,address.z)+shift
			var best:Dictionary={}
			var distance:=INF
			for dx in range(-2,3):
				for dz in range(-2,3):
					for lot:Dictionary in index.get(cell+Vector2i(dx,dz),[]):
						var lane:String=("hamlet/" if hamlet else "")+str(lot.streetAddress.lane)
						if lane!=address.lane or absf(angle_difference(lot.angle,yaw))>.12:continue
						var next_front:=curb_span(lot.streetAddress,axis)
						if frontage.size()==2 and next_front.size()==2:
							if curb_side(frontage,next_front)!=hand:continue
							if occupied.has(Vector2i(Vector2(lot.x,lot.z).round())):continue
							var join_point:=frontage[0] if hand<0. else frontage[1]
							var next_point:=next_front[1] if hand<0. else next_front[0]
							var gap:=join_point.distance_to(next_point)-.6
							if gap<distance:distance=gap;best=lot
							continue
						# Surveyed plots have different widths. Compare each one
						# with the place it would take beside this house.
						var reach:=axis*hand*((occupied_width+float(lot.width))*.5+.18)
						var d:=(base+reach).distance_to(Vector2(lot.x,lot.z))
						var reach_limit:=float(lot.width)*.5+1.
						if d>=distance or d>reach_limit or (Vector2(address.x,address.z)+reach).distance_to(Vector2(lot.streetAddress.x,lot.streetAddress.z))>reach_limit:continue
						distance=d
						best=lot
			if best.is_empty():continue
			if best.has("urbanZone"):
				var surveyed:=best.duplicate(true)
				surveyed.streetAddress.lane=address.lane
				ends.append(surveyed)
				occupied[Vector2i(Vector2(surveyed.x,surveyed.z).round())]=true
				continue
			# Titles of different widths meet at the side without intersecting.
			shift=axis*hand*((occupied_width+float(best.width))*.5+.01)
			at=base+shift
			door=Vector2(address.x,address.z)+shift
			key=Vector2i(at.round())
			if occupied.has(key):continue
			var next:=best.duplicate(true)
			next.x=at.x
			next.z=at.y
			next.angle=yaw
			next.streetAddress.x=door.x
			next.streetAddress.z=door.y
			next.streetAddress.lane=address.lane
			# Lean against this house unless it left its side passage toward
			# the new plot; then keep the party wall on the far side.
			next.partyHand=hand if float(b.get("houseDesignV354",{}).get("partyWallSide",0.))==-hand else -hand
			ends.append(next)
			occupied[key]=true
	return ends

# Other surveys can revisit the same row end. Let the next family try a
# different address while a rejected parcel waits for the next survey.
# Which side of its plot a new street house should stand against. A built
# neighbour whose party wall stands on the shared boundary is joined; a
# neighbour that left its side passage toward this plot is answered with a
# party wall on the far side, so the row keeps pairs of houses with a passage
# between pairs whatever order they are built in. Without such neighbours the
# surveyed side is kept.
static func lean_side(lot:Dictionary,buildings:Array,fallback:float)->float:
	var yaw:=float(lot.get("angle",0.))
	var axis:=Vector2.RIGHT.rotated(-yaw)
	var inward:=Vector2.DOWN.rotated(-yaw)
	var centre:=Vector2(float(lot.x),float(lot.z))
	var address:Dictionary=lot.get("streetAddress",{})
	var frontage:=curb_span(address,axis)
	var join:=0.
	var away:=0.
	for b:Dictionary in buildings:
		if b.get("type","")!="house" or float(b.get("hp",1.))<=0:continue
		var plan:Dictionary=b.get("houseDesignV354",{})
		if not plan.get("streetLineV1",false):continue
		if Vector2(b.x,b.z).distance_squared_to(centre)>900.:continue
		if absf(angle_difference(float(b.get("buildingRotationV228",0.)),yaw))>.15:continue
		var neighbor_address:Dictionary=b.get("streetAddress",{})
		var neighbor_front:=curb_span(neighbor_address,axis)
		if frontage.size()==2 and neighbor_front.size()==2:
			if address.get("lane")!=neighbor_address.get("lane"):continue
			var curb_hand:=curb_side(frontage,neighbor_front)
			if curb_hand==0.:continue
			var wall_side:=float(plan.get("partyWallSide",0.))
			if plan.get("denseRow",false) or wall_side==-curb_hand:join=curb_hand
			elif wall_side==curb_hand and away==0.:away=-curb_hand
			continue
		var parcel:=preload("res://scripts/house_site_plans.gd").saved_parcel(b)
		if parcel.size()<3:continue
		var low:=INF;var high:=-INF;var middle:=Vector2.ZERO
		for v:Vector2 in parcel:
			var along:=(v-centre).dot(axis)
			low=minf(low,along);high=maxf(high,along);middle+=v
		middle/=parcel.size()
		if absf((middle-centre).dot(inward))>3.:continue
		var hand:=signf((low+high)*.5)
		var gap:=low-float(lot.width)*.5 if hand>0. else -float(lot.width)*.5-high
		if absf(gap)>.3:continue
		var side:=float(plan.get("partyWallSide",0.))
		if plan.get("denseRow",false):join=hand
		elif side==-hand:join=hand
		elif side==hand and away==0.:away=-hand
	if join!=0.:return join
	if away!=0.:return away
	return fallback

static func defer_plot(runtime:Dictionary,lot:Dictionary,now:float)->void:
	var rejected:Dictionary=runtime.get("deferredHousePlots",{})
	for key:Vector2i in rejected.keys():
		if float(rejected[key])<=now:rejected.erase(key)
	rejected[Vector2i(Vector2(lot.x,lot.z).round())]=now+180.
	runtime.deferredHousePlots=rejected

# Automatically surveyed suburban listings wait while the inner town
# still needs infill. Player-drawn listings remain under player control.
static func defer_outer_offer(lot:Dictionary,ctx:Dictionary,parent:Dictionary,layout:Dictionary,core_first:bool)->bool:
	if not core_first or lot.get("type","")!="house" or not lot.get("plannedByCity",false):return false
	var offset:=Vector2((int(ctx.c)-int(parent.c))*225.,(int(ctx.r)-int(parent.r))*195.)
	return not Layout.inside_any(layout,Vector2(lot.x,lot.z)+offset)

static func offer(host:Node,city:Dictionary)->void:
	if not city.get("residentialGrowth",true) or not preload("res://scripts/housing_rules.gd").builds_allowed(city):return
	var team:=int(city.team)
	var realm:Dictionary=city.economy.realms[team]
	if float(realm.pop)<4 or city.get("familyAccounts",{}).is_empty():return
	var buildings:=District.all_buildings(city)
	var homes:=0
	var pending:=0
	var has_food:=false
	var has_timber:=false
	var contexts:Array=[city]
	for b:Dictionary in buildings:
		if float(b.get("hp",0))<=0:continue
		if b.type=="house":
			homes+=1
			if not b.get("ready",false):pending+=1
		elif b.get("ready",false):
			if b.type in ["hunter","fisher","farm"]:has_food=true
			if b.type=="lumber":has_timber=true
	# Separate households can work on their own homes at the same time.
	# Keep the village queue short and open one more site per twenty people.
	var parallel_homes:=clampi(1+floori(float(realm.pop)/20.),3,5)
	if homes==0 or not has_food or not has_timber or pending>=parallel_homes:return
	if homes>=ceili(float(realm.pop)*.76)+2:return
	for district:Dictionary in city.get("districts",{}).values():
		if host.district_is_county(district):continue
		if district.economy.buildings.any(func(b):return b.type in ["hall","warehouse"] and b.get("ready",false) and b.get("hp",0)>0 and not b.get("virtual",false) and not b.get("disabled",false)):
			contexts.append(district)
	# When several households are looking, show them a choice of street plots.
	# Each listing still needs a buyer and counts toward the construction limit.
	var age:=int(host.game.ages[team])
	var layout:=Layout.context(city,age)
	var town_outline:Array=Layout.outline(city.get("stoneDefensePlanV166",city.get("defensePlanV139",{})))
	var core_first:bool=age>=1 and layout.inner.size()>=3 and preload("res://scripts/historic_urban.gd").growth_phase(city,age,town_outline)=="core"
	var listings:=0
	for ctx:Dictionary in District.contexts(city):
		for lot:Dictionary in ctx.get("landOffers",[]):
			if lot.type!="house" or defer_outer_offer(lot,ctx,city,layout,core_first):continue
			if lot.get("plannedByCity",false):listings+=1
			pending+=1
	var wanted_listings:=clampi(ceili((float(realm.pop)-homes)/9.),1,3)
	if listings>=wanted_listings or pending>=parallel_homes:return
	var budget:Dictionary=realm.resources
	if float(budget.get("wood",0))<4 and float(budget.get("stone",0))<5 and float(budget.get("plank",0))<5:return
	var cursor:=int(city.get("residentialSurvey",0))
	# Try the centre first. Use an inhabited district when central land is full.
	var core_runtime:Dictionary=host.ensure_city_runtime(city)
	var reserve:Variant=city.get("marketReserve") if layout.market==null else null
	var town_tiles:Dictionary={}
	for district:Dictionary in District.contexts(city):
		if not host.district_is_county(district):town_tiles[Vector2i(district.c,district.r)]=district
	var center_tile:=Vector2i(city.c,city.r)
	town_tiles[center_tile]=city
	# Keep the founding street direction through later extensions and save/load.
	if not city.has("foundingStreet"):
		var seed_value:=hash([int(host.game.seed),center_tile])
		city.foundingStreet={"bearing":Streets.bearing(layout.center,layout.gates,seed_value),"seed":seed_value,"age":age,"compactV1":true}
	layout.parcelBlocks=age>=1
	layout.streetBearing=float(city.foundingStreet.bearing)
	layout.streetSeed=int(city.foundingStreet.seed)
	layout.streetEra=int(city.foundingStreet.age)
	layout.compactStreets=bool(city.foundingStreet.get("compactV1",false))
	var terrain_cache:Dictionary={}
	layout.streetGround=func(point:Vector2):return host.ai_defense_terrain(city,point.x,point.y,terrain_cache)
	var stamp:=hash([host.game.get("terrainRevision",0),host.game.get("crossingRevision",0),layout.center,layout.market,layout.packedOutlines,layout.slots,age,reserve,town_tiles.keys(),city.foundingStreet])
	if core_runtime.get("frontageStamp")!=stamp:
		core_runtime.frontageStamp=stamp
		core_runtime.frontages=[]
		core_runtime.surveyTiles=town_tiles.keys()
		core_runtime.surveyTileIndex=0
		core_runtime.frontageCursor=0
	if int(core_runtime.get("surveyTileIndex",0))<core_runtime.get("surveyTiles",[]).size():
		var survey_tile:Vector2i=core_runtime.surveyTiles[core_runtime.surveyTileIndex]
		core_runtime.surveyTileIndex+=1
		var offset:=Vector2(survey_tile-center_tile)*Vector2(225.,195.)
		for outline:PackedVector2Array in layout.packedOutlines:
			var quarter:=layout if outline==layout.inner else layout.merged({"streetEra":age},true)
			var surveys:Array=[quarter]
			# Retain the established house-sized frontage survey as infill
			# between polygon titles that are too narrow for a period house.
			if age>0:surveys.append(quarter.merged({"parcelBlocks":false},true))
			for survey:Dictionary in surveys:
				for lot:Dictionary in inner_frontages(survey,reserve,outline,offset):
					lot.streetAddress.lane=("core/" if outline==layout.inner else "borough/")+str(lot.streetAddress.lane)
					core_runtime.frontages.append({"tile":survey_tile,"lot":lot})
		if core_runtime.surveyTileIndex<core_runtime.surveyTiles.size():return
		core_runtime.mappedFrontages=core_runtime.frontages.size()
		core_runtime.wornSurveyDone=false
		core_runtime.frontageCursor=0
		core_runtime.nextFrontageSurvey=0.
		core_runtime.frontagePropertyRevision=int(city.get("propertyRevision",0))
	var frontages:Array=core_runtime.frontages
	# A completed building or a changed land offer can free or create a usable
	# protected plot. Revisit the core immediately instead of sending the next
	# family outside while an old survey result waits for its timer.
	var property_revision:=int(city.get("propertyRevision",0))
	if revisit_core(core_runtime,property_revision,float(host.game.time)):
		core_runtime.frontageCursor=0
		core_runtime.wornSurveyDone=false
		core_runtime.frontagePropertyRevision=property_revision
	if layout.inner.size()>=3 and int(core_runtime.frontageCursor)>=int(core_runtime.mappedFrontages) and not core_runtime.wornSurveyDone:
		frontages.resize(core_runtime.mappedFrontages)
		for lot:Dictionary in Streets.worn_frontages(layout,core_runtime.nav,host.game.time):
			frontages.append({"tile":center_tile,"lot":lot})
		if core_first:
			var obstacles:=District.physical_buildings(city,city)
			for lot:Dictionary in Streets.curtain_plots(obstacles,layout.inner):
				frontages.append({"tile":center_tile,"lot":lot})
		if not core_first:
			for lot:Dictionary in gate_frontages(layout):
				frontages.append({"tile":center_tile,"lot":lot})
		core_runtime.frontageCursor=core_runtime.mappedFrontages
		core_runtime.wornSurveyDone=true
	var survey_frontages:=int(core_runtime.frontageCursor)<frontages.size()
	if core_first and not survey_frontages:return
	var tile:Vector2i=frontages[int(core_runtime.frontageCursor)].tile if survey_frontages else center_tile
	var ctx:Dictionary=town_tiles[tile] if survey_frontages else contexts[posmod(cursor,contexts.size())]
	var runtime:Dictionary=host.ensure_city_runtime(ctx)
	if not survey_frontages:
		if runtime.get("hamletStamp")!=stamp:
			var offset:=Vector2(Vector2i(ctx.c,ctx.r)-center_tile)*Vector2(225.,195.)
			var box:=Rect2(Streets.TILE.position+offset,Streets.TILE.size)
			var border:=PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)])
			runtime.hamletLots=Streets.frontages(layout,reserve,border,offset).filter(func(lot):return not Layout.inside_any(layout,Vector2(lot.x,lot.z)+offset))
			runtime.hamletStamp=stamp
			runtime.hamletCursor=0
		if runtime.hamletLots.is_empty():
			city.residentialSurvey=cursor+1
			return
	var obstacles:=District.physical_buildings(city,ctx)
	var row_stamp:=[stamp,survey_frontages,frontages.size() if survey_frontages else runtime.hamletLots.size()]
	if runtime.get("rowStamp")!=row_stamp:
		runtime.rowStamp=row_stamp
		runtime.rowIndex=row_index(frontages if survey_frontages else runtime.hamletLots,tile)
		runtime.erase("rowOccupancy")
	var occupancy:int=ctx.economy.buildings.size()
	if runtime.get("rowOccupancy")!=occupancy:
		runtime.rowOccupancy=occupancy
		runtime.rowEnds=row_ends(ctx.economy.buildings,runtime.rowIndex,not survey_frontages)
		runtime.rowCursor=0
	var row_attempts:=mini(8,runtime.rowEnds.size()-int(runtime.rowCursor))
	# Keep this small survey separate from the cached street network.
	var wall_attempts:=0
	if is_same(ctx,city) and not layout.inner.is_empty():
		var wall_stamp:=[obstacles.size(),city.get("propertyRevision",0),stamp]
		if runtime.get("curtainLotStamp")!=wall_stamp:
			runtime.curtainLotStamp=wall_stamp
			runtime.curtainLots=Streets.curtain_plots(obstacles,layout.inner)
		# Compact towns fill their streets from the centre first. Plots
		# against the curtain come once the surveyed streets are full.
		if not runtime.curtainLots.is_empty() and (not layout.get("compactStreets",false) or not survey_frontages):wall_attempts=2
	var parcels:Array[Dictionary]=[]
	var boundaries_ready:=false
	var plaza:=Streets.Patterns.market_buffer(layout,reserve)
	for attempt in wall_attempts+row_attempts+(mini(32,frontages.size()-int(core_runtime.frontageCursor)) if survey_frontages else 8):
		var lot:Dictionary
		if attempt<row_attempts:
			lot=runtime.rowEnds[runtime.rowCursor]
			runtime.rowCursor+=1
		elif attempt<row_attempts+wall_attempts:
			var slot:int=int(runtime.get("curtainSurvey",0))%runtime.curtainLots.size()
			runtime.curtainSurvey=slot+1
			lot=runtime.curtainLots[slot].duplicate(true)
		elif survey_frontages:
			var frontage:Dictionary=frontages[int(core_runtime.frontageCursor)]
			if frontage.tile!=tile:break
			lot=frontage.lot.duplicate()
			core_runtime.frontageCursor+=1
			if int(core_runtime.frontageCursor)>=frontages.size():core_runtime.nextFrontageSurvey=float(host.game.time)+90.
		else:
			lot=runtime.hamletLots[runtime.hamletCursor].duplicate(true)
			runtime.hamletCursor=(int(runtime.hamletCursor)+1)%runtime.hamletLots.size()
			if runtime.hamletCursor==0:city.residentialSurvey=cursor+1
			lot.streetAddress.lane="hamlet/"+str(lot.streetAddress.lane)
		var point:=Vector2(lot.x,lot.z)
		if float(runtime.get("deferredHousePlots",{}).get(Vector2i(point.round()),0.))>float(host.game.time):continue
		if absf(point.x)>100 or absf(point.y)>84 or not runtime.nav.is_site_open(point.x,point.y):continue
		if lot.has("streetAddress"):
			if not runtime.nav.is_open(lot.streetAddress.x,lot.streetAddress.z) or not runtime.nav.reachable(lot,lot.streetAddress):continue
		var global_site:Dictionary={"type":"house","x":point.x+(int(ctx.c)-int(city.c))*225.,"z":point.y+(int(ctx.r)-int(city.r))*195.}
		if reserve is Dictionary and absf(global_site.x-reserve.x)<18. and absf(global_site.z-reserve.z)<17.:continue
		if not survey_frontages or attempt<wall_attempts+row_attempts or str(lot.streetAddress.lane).begins_with("wallside/"):
			if lot.has("outline"):global_site.outline=lot.outline
			global_site.angle=lot.angle
			global_site.width=lot.width
			global_site.depth=lot.depth
			global_site.wallBacked=str(lot.streetAddress.lane).begins_with("wallside/")
			if not Layout.placement_error(layout,global_site).is_empty():continue
			if attempt<wall_attempts+row_attempts and str(lot.streetAddress.lane).begins_with("core/") and not Layout.contains_parcel(layout.inner,Market.polygon(global_site)):continue
		var boundary:=Market.polygon(lot)
		var tile_offset:=Vector2((int(ctx.c)-int(city.c))*225.,(int(ctx.r)-int(city.r))*195.)
		if Blocks.overlaps_reserve(boundary,plaza,tile_offset):continue
		if Market.intersects_offers(ctx,boundary) or preload("res://scripts/fortress_frontage.gd").blocks_passage(boundary,obstacles):continue
		if not boundaries_ready:
			for b:Dictionary in obstacles:
				if float(b.get("hp",0))<=0:continue
				var polygon:=Market.footprint(b,age)
				if polygon.size()>=3:parcels.append({"poly":polygon,"box":Parcels.box_of(polygon)})
			boundaries_ready=true
		var candidate:={"poly":boundary,"box":Parcels.box_of(boundary)}
		var clear:=true
		for parcel:Dictionary in parcels:
			if Parcels.overlap(candidate,parcel):
				clear=false
				break
		if not clear:continue
		for p:Vector2 in boundary:
			if not host.build_ground(runtime,p.x,p.y):clear=false;break
		if not clear:continue
		# A house anywhere on the plot must keep clear of a mineral deposit.
		# Skip such plots here instead of listing them and failing at sale.
		for p:Vector2 in Array(boundary)+[point]:
			if not host.city_site_clear(ctx,p.x,p.y,"house"):clear=false;break
		if not clear:continue
		if not runtime.nav.preserves_tower_paths(boundary,ctx.economy.buildings):continue
		if not ctx.has("landOffers"):ctx.landOffers=[]
		ctx.landOffers.append(lot)
		ctx.landRevision=int(ctx.get("landRevision",0))+1
		return

# Families carry the materials they have purchased from a real local depot
# and work on their own home after the normal shift. Municipal crews can help.
static func evening_seconds(time:float)->float:
	return floor(time/Shifts.DAY)*240.+clampf(fposmod(time,Shifts.DAY)-Shifts.CLOSE,0.,240.)

static func build_after_work(host:Node,parent:Dictionary,dt:float)->void:
	var now:=float(host.game.time)
	var work:=evening_seconds(now)-evening_seconds(now-dt)
	if work<=0.:return
	var active:Dictionary={}
	for ctx:Dictionary in District.contexts(parent):
		var buildings:Array=ctx.economy.buildings
		for i in buildings.size():
			var b:Dictionary=buildings[i]
			if b.get("ready",false):
				if b.has("familyBuilder"):b.erase("familyBuilder")
				continue
			if not b.get("streetHome",false) or b.get("disabled",false) or float(b.get("hp",0))<=0. or float(b.get("workerLimit",1))<=0.:continue
			var family:=str(b.get("ownerFamily",""))
			if family.is_empty() or active.has(family) or not parent.get("familyAccounts",{}).has(family):continue
			var runtime:Dictionary=host.ensure_city_runtime(ctx)
			var worker:Dictionary=b.get("familyBuilder",{})
			if worker.is_empty():
				var depot_index:=buildings.find_custom(func(d):return d.type in ["hall","warehouse"] and not d.get("virtual",false) and d.get("ready",false) and float(d.get("hp",0))>0)
				if depot_index<0:continue
				var start:Variant=runtime.nav.nearest(Nav.door(buildings[depot_index]))
				if start==null:continue
				worker={"x":start.x,"z":start.z,"workerKey":"family:"+family,"c":ctx.c,"r":ctx.r}
				b.familyBuilder=worker
			active[family]=true
			var nav:LocalNavigation=runtime.nav.clone_for_agent()
			nav.trail_time=now
			b.workThisTick=float(b.get("workThisTick",0))
			if Builder.tick_worker(host.game,ctx,worker,b,i,{},nav,work,.5):
				b.erase("familyBuilder")
				runtime.nav.rebuild(buildings,ctx.world.resources)
				ctx.propertyRevision=int(ctx.get("propertyRevision",0))+1
			elif worker.has("status"):b.status=worker.status
