extends SceneTree
const Works=preload("res://scripts/public_spaces.gd")
const C=Works.C
var failures:=0
var checks:=0

func check(result:bool,message:String)->void:
	checks+=1
	if not result:
		failures+=1
		push_error(message)

func runtime(city:Dictionary)->Dictionary:
	var nav:=LocalNavigation.new(-43,-40,87,81,func(_x,_y):return true)
	nav.bind_world(city.world)
	nav.rebuild(city.economy.buildings,city.world.resources)
	return {"nav":nav}

func town(team:=0)->Dictionary:
	var realm:={"pop":16,"resources":{"wood":100.,"stone":100.}}
	var hall:={"type":"hall","x":0.,"z":0.,"hp":100,"ready":true,"team":team}
	return {"id":5,"name":"Alev","c":1,"r":3,"team":team,"world":{"resources":[]},
		"economy":{"realms":[realm,realm],"buildings":[hall],"cargo":[]}}

func _initialize()->void:
	var city:=town()
	var data:=runtime(city)
	var nav:LocalNavigation=data.nav
	var stock:Dictionary=city.economy.realms[0].resources
	check(not Works.improve(city,data,0,500.),"Never build in a player town")
	var square:=C.create("square",Vector2(14,2),.9)
	check(Works.place(city,city,data,square,0,120.).is_empty(),"Place a fire circle")
	check(not C.ready(C.entries(city)[0],149.) and C.ready(C.entries(city)[0],150.),"Construction uses game time")
	check(not nav.is_site_open(14,5) and nav.is_open(14,5) and not nav.is_open(14,2),"Open court with a solid centre")
	check(not Works.place(city,city,data,C.create("square",Vector2(-16,2)),0,160.).is_empty(),"One square per city")
	check(stock.wood==88 and stock.stone==92,"Charge once")
	var district:Dictionary=Works.Districts.create(city,Vector2i(1,2),{"resources":[]},72,170.)
	var rural:=runtime(district)
	check(not Works.place(city,district,rural,square,2,200.).is_empty(),"Districts cannot duplicate the square")
	check(Works.place(city,district,rural,C.create("seat",Vector2.ZERO),2,200.).is_empty() and stock.stone==89,"Shared city stock")
	var road:=C.create("road",Vector2(-14,-10),0.,Vector2(14,-10))
	var v:=nav.revision
	check(Works.place(city,city,data,road,1,160.).is_empty(),"Build road")
	check(nav.revision>v and nav.paved.size()>=54,"Navigation sees road")
	check(not Works.place(city,city,data,road,1,161.).is_empty(),"Do not double-charge redundant roads")
	var cross:=C.create("road",Vector2(-10,-19),0.,Vector2(-10,1))
	check(Works.place(city,city,data,cross,1,161.).is_empty(),"Permit junction")
	nav.trail_time=9000000.
	check(nav.road_boost(nav.index(5,-10))>1.5 and nav.heat.is_empty(),"Built road never fades")
	var a:={"x":-14,"z":-7}
	var b:={"x":14,"z":-7}
	for path in [nav.walk_route(a,b),nav.route(a,b),nav.route_scan(a,b)]:
		check(path!=null and path.any(func(q):return q.z<=-9),"Prefer the paved route")
	var copy:Dictionary=JSON.parse_string(JSON.stringify(city))
	var reloaded:LocalNavigation=runtime(copy).nav
	check(reloaded.mask==nav.mask and reloaded.paved==nav.paved,"Save round trip")
	var probe:=reloaded.clone_for_placement_probe()
	probe.rebuild(copy.economy.buildings,copy.world.resources)
	check(probe.paved==nav.paved and probe.mask==nav.mask,"Isolated building probes preserve furniture")
	var fence:=C.create("stone",Vector2(-12,10),0.,Vector2(-4,18))
	check(Works.place(city,city,data,fence,2,170.).is_empty(),"Angled fence")
	check(not nav.is_open(-9,13) and nav.reachable({"x":-10,"z":10},{"x":-14,"z":14}),"Fence blocks but leaves a route")
	var tip:=C.joint(city,"timber",Vector2(-3.75,18.3))
	check(tip.is_equal_approx(Vector2(-4,18)),"Pick up a stone fence with another material")
	var continuation:=C.create("timber",tip,0.,Vector2(1,18))
	check(Works.place(city,city,data,continuation,2,170.).is_empty(),"Continuous fence joints")
	var curb:=C.joint(city,"road",Vector2(14,8))
	check(is_equal_approx(curb.distance_to(C.center(square)),6.46),"Snap to the town square")
	check(Works.place(city,city,data,C.create("road",curb,0.,Vector2(14,18)),2,170.).is_empty(),"Link the outer course")
	check(not Works.error(city,city,data,C.create("road",Vector2(4,2),0.,Vector2(24,2)),2).is_empty(),"No road through fountain")
	var gate:={"type":"woodgate","x":-20.,"z":18.,"hp":100,"ready":true,"team":0}
	city.economy.buildings.append(gate)
	nav.rebuild(city.economy.buildings,city.world.resources)
	check(not Works.error(city,city,data,C.create("lamp",Vector2(-20,23)),1).is_empty(),"Guard a gate approach")
	check(Works.place(city,city,data,C.create("road",Vector2(-20,11),0.,Vector2(-20,26)),1,170.).is_empty(),"Road through gate")
	check(Works.remove(city,city,data,Works.picked(city,Vector2(6,-10))) and not nav.paved.has(nav.index(6,-10)),"Remove road")
	var wall:=C.create("timber",Vector2(-6,0),0.,Vector2(6,0))
	var tight:=town()
	tight.economy.buildings=[]
	var alley:=LocalNavigation.new(-5,-5,11,11,func(_x,_y):return true)
	alley.bind_world(tight.world)
	alley.rebuild([],[])
	check(not Works.connected(alley,wall,tight),"Do not divide a through route")
	var ai:=town(1)
	check(Works.improve(ai,runtime(ai),0,100.) and Works.has_square(ai),"AI finances its own square")
	check(not Works.improve(ai,runtime(ai),0,110.),"Limit civic spending")
	var market_town:=town(1)
	market_town.economy.realms[1].pop=25
	var paths:=runtime(market_town)
	check(Works.place(market_town,market_town,paths,square,1,1.).is_empty(),"AI square site")
	check(Works.place(market_town,market_town,paths,C.create("play",Vector2(-13,10)),1,1.).is_empty(),"AI playground")
	check(not Works.link_square(market_town,paths,1,70.),"Connect to real paths only")
	var end:=str(paths.nav.index(14,12))
	paths.nav.heat[end]=64.
	var before:float=market_town.economy.realms[1].resources.stone
	check(not Works.link_square(market_town,paths,1,5.),"Respect unfinished works")
	check(Works.improve(market_town,paths,1,200.) and paths.nav.paved.has(int(end)),"Connect the square to a busy path")
	check(market_town.economy.realms[1].resources.stone==before-1.,"Charge the treasury for a short path")
	check(not Works.link_square(market_town,paths,1,210.),"Avoid duplicate approaches")
	var count:=0
	for era in 7:
		for key in C.KINDS+["torch","toy","basket","board","staff","pin","lane","counter","mallet","goods","stand"]:
			if key in ["board","stand","goods"] and era==0:continue
			if key=="mallet" and era!=4:continue
			if key in ["pin","lane"] and not era in [3,4,5]:continue
			if key in C.KINDS:
				check(ResourceLoader.exists("res://assets/town_life/icons/%s_%d.webp"%[key,era]),"Card "+key)
			if key=="road":continue
			var mesh:Mesh=load("res://assets/town_life/%s_%d.res"%[key,era])
			check(mesh!=null and mesh.get_surface_count()==1 and mesh.get_aabb().size.y>0.01,"Mesh "+key)
			count+=1
	print("PUBLIC SPACES checks=",checks," meshes=",count," failures=",failures)
	quit(1 if failures>0 else 0)
