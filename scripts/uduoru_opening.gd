extends RefCounted
## Opt-in Stone Age scenario. Campaign, navigation and city stocks remain authoritative.
const SEED:=12345
const TILE:=Vector2i(89,140)
const DURATION:=1500.
const TOWER_COST:={"wood":18.,"stone":8.}
const Econ=preload("res://scripts/economy_rules.gd")
const Profile=preload("res://scripts/fortification_profile.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const Settlement=preload("res://scripts/settlement_rules.gd")
const Water=preload("res://scripts/mythic_water.gd")
const Mythic=preload("res://scripts/mythic_rules.gd")
const Marks=preload("res://scripts/world_marker_models.gd")
const Trail=preload("res://scripts/uduoru_trail.gdshader")

static func point(p:Dictionary)->Vector2:
	return Vector2(float(p.x),float(p.z))

static func record(p:Vector2)->Dictionary:
	return {"x":p.x,"z":p.y}

static func city_for(game:Dictionary)->Dictionary:
	var id:=int(game.get("uduoru",{}).get("city",-1))
	for city:Dictionary in game.get("cities",[]):
		if int(city.id)==id and int(city.team)==0:return city
	return {}

static func tower_for(city:Dictionary)->Dictionary:
	var fallback:Dictionary={}
	for b:Dictionary in city.economy.buildings:
		if b.type not in ["watchtower","stonetower"] or float(b.get("hp",0))<=0. or b.get("disabled",false):continue
		if b.get("uduoruTower",false):fallback=b
		if city.has("uduoruPass") and point(b).distance_squared_to(point(city.uduoruPass))<=26.*26. and b.get("ready",false) and float(b.get("assigned",0.))>=.75:
			return b
	return fallback

static func tower_active(city:Dictionary)->bool:
	var tower:=tower_for(city)
	return not tower.is_empty() and tower.get("ready",false) and float(tower.get("assigned",0.))>=.75

static func find_pad(nav:LocalNavigation,desired:Vector2,radius:int,extent:float)->Variant:
	for d in range(0,radius+1,2):
		for j in (1 if d==0 else 16):
			var p:Vector2=(desired+Vector2.from_angle(float(j)*TAU/16.)*float(d)).round()
			if absf(p.x)>99. or absf(p.y)>86.:continue
			var ok:=true
			for dx:float in [-extent,0.,extent]:
				for dz:float in [-extent,0.,extent]:
					if not nav.is_open(p.x+dx,p.y+dz):ok=false
			if ok:return p
	return null

static func survey(host:Node)->Dictionary:
	var heights:=Terrain.tile_heights(host.grid,TILE.x,TILE.y)
	var geometry:PackedVector4Array=host.detail_visual_for(TILE.x,TILE.y)
	var river:RefCounted=host.river_navigation_for(TILE.x,TILE.y,heights)
	var rect:=Rect2i(-109,-94,219,189)
	var mask:=Terrain.walkable_mask(heights,geometry,rect.position.x,rect.position.y,rect.size.x,rect.size.y,river)
	host.cliff_ground.paint_navigation(mask,rect.position.x,rect.position.y,rect.size.x,rect.size.y,Grid.center(TILE.x,TILE.y))
	var nav:=Nav.from_base_mask(rect.position.x,rect.position.y,rect.size.x,rect.size.y,mask)
	# Search the surveyed valley for a buildable shelf and a proper through-route.
	var main:Variant=find_pad(nav,Vector2(-30,18),47,7.)
	if main==null:return {}
	var route_pack:Dictionary={}
	var pass_score:=-INF
	for v:Vector2 in [Vector2(-104,38),Vector2(-102,-68),Vector2(102,-55),Vector2(100,45),Vector2(-58,-89),Vector2(32,-89),Vector2(25,89),Vector2(-65,87)]:
		var end:Variant=nav.nearest(record(v),7)
		if end==null or main.distance_to(point(end))<45.:continue
		var candidate:Variant=nav.walk_route(record(main),end)
		if not candidate is Array or candidate.size()<30:continue
		var best_narrow:=0.
		var narrow_at:=0
		for i in range(14,candidate.size()-9,4):
			var pos:=point(candidate[i])
			var side:=point(candidate[i+3])-point(candidate[i-3])
			if side.length_squared()<1.:continue
			side=side.normalized().orthogonal()
			var tight:=0.
			for sign_:float in [-1.,1.]:
				for span:float in [5.,9.,14.,21.,27.]:
					var sample:=pos+side*span*sign_
					if not nav.is_open(sample.x,sample.y):tight+=1.
			tight-=absf(float(i)/float(candidate.size())-.53)*2.
			if tight>best_narrow:best_narrow=tight;narrow_at=i
		if narrow_at==0:narrow_at=candidate.size()/2
		var pinch:=point(candidate[narrow_at])
		var dir:=point(candidate[mini(narrow_at+5,candidate.size()-1)])-point(candidate[maxi(0,narrow_at-5)])
		var flank:=dir.normalized().orthogonal()
		var tower:Variant=null
		for offset:float in [9.,-9.,13.,-13.,17.,-17.]:
			var p:Variant=find_pad(nav,pinch+flank*offset,8,2.5)
			if p==null or p.distance_to(main)<22.:continue
			if candidate.any(func(cell:Dictionary):return point(cell).distance_squared_to(p)<22.):continue
			tower=p
			break
		if tower==null:continue
		var score:=best_narrow*2.0+minf(candidate.size(),100.)*.02
		if score>pass_score:
			pass_score=score
			route_pack={"hall":main,"route":candidate,"tower":tower,"pinch":pinch,"narrow":best_narrow,"nav":nav}
	return route_pack

static func start(host:Node)->bool:
	var layout:=survey(host)
	if layout.is_empty():return false
	var nav:LocalNavigation=layout.nav
	var town:Vector2=layout.hall
	var route:Array=layout.route
	var index:=TILE.y*Grid.COLS+TILE.x
	var world:Dictionary=host.open_detail_world(host.grid[index],index)
	host.game.migrationV274.done=true
	host.settler.c=TILE.x;host.settler.r=TILE.y
	host.settler.x=town.x;host.settler.z=town.y;host.settler.population=9
	host.settler.landed=true;host.settler.path=[];host.settler.localTarget=null
	var result:=Settlement.found_city(host.game,host.settler,world)
	if not result.has("city"):return false
	var city:Dictionary=result.city
	city.name="Uduoru"
	host.city_cell_data(city)
	city.uduoruPass=record(layout.pinch)
	var initial:Dictionary=city.economy.realms[0].resources
	initial.merge({"wood":62.,"stone":28.,"bread":50.,"water":84.},true)
	for known:String in ["fortifications"]:
		if known not in host.game.research[0].known:host.game.research[0].known.append(known)
	for plan:Array in [["house",Vector2(-15.,0.),5.],["house",Vector2(4.,15.),5.],["market",Vector2(11.,-12.),5.],["lumber",Vector2(-26.,-17.),4.],["well",Vector2(12.,8.),3.]]:
		var pad:Variant=find_pad(nav,town+plan[1],20,plan[2])
		if pad==null:continue
		if Vector2(pad).distance_to(town)<10. or Vector2(pad).distance_to(Vector2(layout.tower))<10.:continue
		var building:Dictionary={"type":plan[0],"x":pad.x,"z":pad.y,"team":0,"hp":350,"ready":true,"parent":0}
		city.economy.buildings.append(building)
		# Keep authored buildings and their footprints out of the surveyed road.
		for dx in range(-ceili(plan[2])-1,ceili(plan[2])+2):
			for dz in range(-ceili(plan[2])-1,ceili(plan[2])+2):
				var i:=nav.index(pad.x+dx,pad.y+dz)
				if i>=0:nav.mask[i]=0
		for resource:Dictionary in city.world.resources:
			if resource.kind in ["tree","berry"] and Vector2(resource.x,resource.z).distance_squared_to(pad)<49.:
				resource.removed=true;resource.amount=0.
	if not city.economy.buildings.any(func(b):return b.type=="market"):return false
	var village:=place_goblins(host)
	var market:Dictionary=city.economy.buildings.filter(func(b):return b.type=="market")[0]
	var live_nav:LocalNavigation=host.ensure_city_runtime(city).nav
	var linked:Variant=live_nav.walk_route(Nav.door(market),route.back())
	if linked is Array and linked.size()>18:route=linked
	host.game.uduoru={"city":city.id,"route":route,"towerPlot":record(layout.tower),"pass":record(layout.pinch),
		"narrow":layout.narrow,"village":village,"plan":"","time":0.,"next":30.,"trip":{},"escort":2,
		"arrived":0,"lost":0,"intercepted":0,"stockRaids":0,"stockSaved":0,"nextRaid":360.,"wood":0.,"food":0.,"reserved":0.,"event":"", "complete":false}
	for dz in range(-3,4):
		for dx in range(-3,4):
			host.game.explored[0]["%d:%d"%[TILE.x+dx,TILE.y+dz]]=true
	if not village.is_empty():host.game.explored[0]["%d:%d"%[village.c,village.r]]=true
	host.game.visionRevision=int(host.game.get("visionRevision",0))+1
	host.finish_city_visuals(city,true)
	host.refresh_fog()
	host.world_camera_target=host.cell_position(TILE)+Vector3(1,0.,1)
	host.camera_target=host.world_camera_target;host.zoom=11.4
	host.toggle_detail()
	focus(host)
	return true

static func place_goblins(host:Node)->Dictionary:
	var winner:=Vector2i(-1,-1)
	var score:=-INF
	for dz in range(-4,5):
		for dx in range(-4,5):
			var tile:=TILE+Vector2i(dx,dz)
			var d:=TILE.distance_to(tile)
			if d<1.5 or d>4.5:continue
			var cell:Dictionary=host.grid[tile.y*Grid.COLS+tile.x]
			if not cell.land or cell.mountain or cell.get("river",false):continue
			if host.game.mythicWorld.sites.any(func(s):return int(s.c)==tile.x and int(s.r)==tile.y):continue
			var bank:=Water.bank(host.grid,tile)
			if bank.is_empty():continue
			var value:=5.0-d+(3. if bank.kind=="river" else 0.)
			if value>score:score=value;winner=tile
	if winner.x<0:return {}
	var sites:Array=host.game.mythicWorld.sites
	var id:=1
	for site:Dictionary in sites:id=maxi(id,int(site.id)+1)
	var goblin:=Mythic.new_site("goblin",id,winner,SEED,0)
	Water.sync_site(goblin,host.grid,true)
	sites.append(goblin)
	host.game.mythicWorld.revision=int(host.game.mythicWorld.get("revision",0))+1
	return {"id":id,"c":winner.x,"r":winner.y}

static func focus(host:Node)->void:
	var city:=city_for(host.game)
	if city.is_empty():return
	if not host.detail_mode or host.player!=TILE or host.detail_inspection:
		if host.detail_mode:host.toggle_detail()
		for i in host.city_select.item_count:
			if int(host.city_select.get_item_metadata(i))==int(city.id):
				host.switch_city(i)
				break
		host.selected=TILE
		host.toggle_detail()
	var a:=point(host.game.uduoru.route[0])
	var b:=point(host.game.uduoru["pass"])
	var mid:=a.lerp(b,.34)
	host.camera_target=Vector3(mid.x,0.,mid.y)
	host.zoom=129.
	host.map_change_time=0.
	host.update_camera()

static func choose(game:Dictionary,plan:String)->bool:
	var s:Dictionary=game.get("uduoru",{})
	var city:=city_for(game)
	if s.is_empty() or city.is_empty() or not str(s.plan).is_empty() or plan not in ["trade","watch"]:return false
	var resources:Dictionary=city.economy.realms[0].resources
	if plan=="watch":
		if not Econ.can_afford(resources,TOWER_COST):return false
		Econ.spend_resources(resources,TOWER_COST)
		city.economy.buildings.append({"type":"watchtower","x":s.towerPlot.x,"z":s.towerPlot.z,"team":0,"hp":350,
			"ready":false,"parent":0,"materialsRemaining":26.,"materialsTotal":26.,"constructionReservation":TOWER_COST.duplicate(),
			"progress":0.,"timer":0.,"workerLimit":1.,"uduoruTower":true})
		# Kiviajal on vahitorn väike (sama reegel nagu mängija ja AI ehitustel).
		Profile.apply_watchtower_era(city.economy.buildings.back(),int(game.get("ages",[0])[0]))
		s.next=155.
		s.event="tower_order"
	else:
		s.event="trade_order"
	s.plan=plan
	return true

static func update(game:Dictionary,delta:float)->bool:
	var s:Dictionary=game.get("uduoru",{})
	if s.is_empty() or s.plan=="" or s.complete:return false
	var city:=city_for(game)
	if city.is_empty():return false
	var previous:=float(s.time)
	s.time=minf(previous+maxf(delta,0.),DURATION)
	var result:=false
	var active:=tower_active(city)
	var hostile:=patrol_possible(game,s)
	var built:=tower_for(city)
	var market:bool=city.economy.buildings.any(func(b):return b.type=="market" and b.get("ready",false) and not b.get("disabled",false) and float(b.get("hp",0))>0.)
	if not s.trip.is_empty() and float(s.time)>=float(s.trip.end):
		finish_trip(s,city,active,market,hostile)
		result=true
	if s.trip.is_empty() and float(s.time)>=float(s.next):
		if market and (s.plan=="trade" or active):
			var n:=int(s.get("trips",0))+1
			s.trips=n
			var workers:=0
			if s.plan=="trade":
				var realm:Dictionary=city.economy.realms[0]
				var available:=maxi(0,floori(float(realm.pop))-int(city.get("residentLife",{}).get("children",0))-2)
				workers=mini(int(s.escort),available)
			s.trip={"start":float(s.time),"end":float(s.time)+(48. if s.plan=="trade" else 62.),"number":n,"workers":workers}
			s.reserved=float(workers)
			s.event="moving"
			s.next=float(s.time)+(106. if s.plan=="trade" else 146.)
			result=true
		else:
			s.event="market_closed" if not market else "staff_tower" if built.get("ready",false) else "tower_wait"
			s.next=float(s.time)+12.
	if float(s.time)>=float(s.get("nextRaid",360.)):
		s.nextRaid=float(s.get("nextRaid",360.))+360.
		var stock:Dictionary=city.economy.realms[0].resources
		if hostile and active:
			s.stockSaved=int(s.get("stockSaved",0))+1
			s.event="town_safe"
		elif hostile:
			s.stockRaids=int(s.get("stockRaids",0))+1
			stock.wood=maxf(0.,float(stock.get("wood",0.))-12.)
			Econ.spend_resources(stock,{"bread":minf(8.,Econ.food_storage_total(stock))})
			s.event="stock_raid"
		result=true
	if float(s.time)>=DURATION:
		s.complete=true
		s.trip={}
		s.reserved=0.
		s.event="assessment"
		result=true
	return result

static func patrol_possible(game:Dictionary,s:Dictionary)->bool:
	var id:=int(s.get("village",{}).get("id",-1))
	for site:Dictionary in game.get("mythicWorld",{}).get("sites",[]):
		if int(site.id)==id:
			return Mythic.alive(site) and float(site.get("pacifiedUntil",0.))<=float(game.time) and not Water.dry(site)
	return false

static func finish_trip(s:Dictionary,city:Dictionary,active:bool,market:bool,hostile:bool)->void:
	var trip:Dictionary=s.trip
	s.trip={}
	s.reserved=0.
	var realm:Dictionary=city.economy.realms[0]
	var stock:Dictionary=realm.resources
	# Pressure is visible and predictable: every third arrival uses the pass
	# during a goblin patrol; escorts or an actually staffed watchtower deter it.
	var pressure:bool=int(trip.number)%3==0 and hostile
	if not market or (pressure and not active and int(trip.workers)<2):
		s.lost=int(s.lost)+1
		s.event="market_closed" if not market else "ambush"
		if pressure and market:s.next=maxf(float(s.next),float(s.time)+105.)
		return
	if pressure:s.intercepted=int(s.intercepted)+1
	var goods_wood:=18. if s.plan=="trade" else 9.
	var goods_food:=12. if s.plan=="trade" else 9.
	var wood:=maxf(0.,minf(goods_wood,Econ.storage_limit(city.economy.buildings,"wood")-float(stock.get("wood",0.))))
	var food:=maxf(0.,minf(goods_food,Econ.storage_limit(city.economy.buildings,"bread")-Econ.food_storage_total(stock)))
	stock.wood=float(stock.get("wood",0.))+wood
	stock.bread=float(stock.get("bread",0.))+food
	s.wood=float(s.wood)+wood;s.food=float(s.food)+food
	s.arrived=int(s.arrived)+1
	s.event="safe_delivery" if pressure else "delivered"
	city.lastTradeDelivery={"time":float(city.economy.time),"from":"Uduoru Pass","imported":{"wood":wood,"bread":food}}

static func show_scene(host:Node)->void:
	var s:Dictionary=host.game.get("uduoru",{})
	if s.is_empty() or not host.detail_mode or not is_instance_valid(host.detail_root) or host.player!=TILE or host.detail_inspection:return
	var view:Node3D=host.detail_root
	var node:=view.get_node_or_null("UduoruPass") as Node3D
	if node==null:
		node=Node3D.new();node.name="UduoruPass";view.add_child(node)
		var ribbon:=MeshInstance3D.new();ribbon.name="TradeTrail"
		var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var route:Array=s.route
		for i in range(route.size()-1):
			var a:=point(route[i]);var b:=point(route[i+1])
			var side:=(point(route[mini(i+1,route.size()-1)])-point(route[maxi(i-1,0)])).normalized().orthogonal()*1.38
			var side_b:=(point(route[mini(i+2,route.size()-1)])-point(route[i])).normalized().orthogonal()*1.38
			var edge:=[a-side,a+side,b+side_b,a-side,b+side_b,b-side_b]
			for n in edge.size():
				var v:Vector2=edge[n]
				surface.set_uv(Vector2(1. if n in [1,2,4] else 0.,0.))
				var p:=Vector3(v.x,view.display_height(v.x,v.y)+.08,v.y)
				surface.add_vertex(p)
		surface.generate_normals()
		ribbon.mesh=surface.commit()
		var dirt:=ShaderMaterial.new();dirt.shader=Trail
		dirt.set_shader_parameter("dirt",load("res://assets/painted/variants/soil_0.png"))
		ribbon.material_override=dirt;node.add_child(ribbon)
		var caravan:=Node3D.new();caravan.name="Caravan";node.add_child(caravan)
		for i in 3:
			var person:=Node3D.new()
			person.position=Vector3(0.,0.,float(i)*-1.6)
			person.scale=Vector3.ONE*2.35
			caravan.add_child(person)
			Marks.add_people(person,"caravan",0)
		var pass_pos:=point(s["pass"])
		var signpost:=Label3D.new()
		signpost.name="PassSign";signpost.text=host.tr("Uduoru Pass");signpost.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		signpost.font_size=28;signpost.pixel_size=.046;signpost.modulate=Color("f8e0ab");signpost.outline_size=8
		signpost.position=Vector3(pass_pos.x,view.display_height(pass_pos.x,pass_pos.y)+4.8,pass_pos.y)
		node.add_child(signpost)
	var caravan:=node.get_node("Caravan") as Node3D
	caravan.visible=not s.trip.is_empty()
	if not caravan.visible:return
	var route:Array=s.route
	var duration:=float(s.trip.end)-float(s.trip.start)
	var k:=(1.-clampf((float(s.time)-float(s.trip.start))/maxf(duration,.01),0.,1.))*float(route.size()-1)
	var j:=mini(floori(k),route.size()-2)
	var a:=point(route[j]);var b:=point(route[j+1])
	var p:=a.lerp(b,k-float(j))
	caravan.position=Vector3(p.x,view.display_height(p.x,p.y)+.10,p.y)
	var d:=a-b
	caravan.rotation.y=atan2(d.x,d.y)
	for i in caravan.get_child_count():
		var person:=caravan.get_child(i) as Node3D
		person.visible=i<=int(s.trip.workers)
		Marks.animate(person,float(s.time),true)
