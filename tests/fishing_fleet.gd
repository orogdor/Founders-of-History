extends SceneTree
const Fleet=preload("res://scripts/naval_rules.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Fish=preload("res://scripts/fishery.gd")
var failures:=0

func check(condition:bool,label:String)->void:
	if not condition:
		push_error(label);failures+=1

func _initialize()->void:
	var cells:Array=[]
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var sea:=r==3 and c in [3,4,5,6]
			cells.append({"c":c,"r":r,"land":not sea,"fishDepth":1,"deposits":{"fish":sea}})
	var distances:=Fleet.sea_distances(cells)
	var slip:={"type":"fisher","x":12,"z":4,"hp":100,"ready":true}
	var stock:={"fish":1.0,"wood":300.0,"plank":200.0}
	var city:={"c":3,"r":2,"team":0,"economy":{"buildings":[slip],"realms":[{"resources":stock}]}}
	var state:={"seed":500,"time":0.0,"cities":[city],"research":[{"known":[]}]}
	var from:={"c":3,"r":2,"x":12,"z":4}
	var before:=stock.duplicate()
	check(Fleet.queue_ship(state,city,"fishing_boat","standard",cells,distances,from).has("error") and before==stock,"Locked discovery spent resources")
	state.research[0].known.append("shipbuilding")
	check(Fleet.queue_ship(state,city,"warship","standard",cells,distances,from).has("error"),"Fisher launched a warship")
	check(Fleet.queue_ship(state,city,"fishing_boat","standard",cells,distances,{"c":3,"r":2,"x":13,"z":4}).has("error"),"Wrong berth accepted")
	var job:Dictionary=Fleet.queue_ship(state,city,"fishing_boat","standard",cells,distances,from).get("queued",{})
	check(not job.is_empty() and stock.wood==264 and stock.plank==188,"Order and price")
	if job.is_empty():quit(1);return
	city.id=1;city.world={"revision":0}
	city.economy.buildings.append({"type":"hall","ready":true,"hp":100,"x":0,"z":0})
	job.efficiency=1.0
	var yard=preload("res://scripts/military_training.gd").new()
	var nav:=LocalNavigation.new(-45,-45,90,90,func(_x,_z):return true)
	var launch:=func(s,t,j):return Fleet.finish_ship(s,t,j,cells,distances)
	var built:=false
	for tick in 120:
		if yard.tick(state,city,nav,1.,launch).has("completedShip"):built=true;break
	check(built and city.training.is_empty(),"Shipwright must complete construction at the selected inlet")
	if not built:quit(1);return
	var boat:Dictionary=state.ships[0]
	var bank:Dictionary=cells[3*Grid.COLS+6]
	var original:=Fish.stock(state,bank)
	boat.fishingTrip={"c":6,"r":3,"work":0,"returning":false}
	boat.path=Fleet.sea_path(cells,distances,state.research[0].known,Vector2i(boat.c,boat.r),Vector2i(6,3))
	for tick in 80:
		state.time+=1
		Fleet.advance_ship_movement(state,boat,cells,distances,1)
		Fleet.fishing_tick(state,boat,cells,distances,1)
		if boat.get("holdFish",0)>0:break
	check(boat.get("holdFish",0)>0 and stock.fish==1,"Fish must stay in hold on the way home")
	var cargo:=float(boat.get("holdFish",0))
	check(is_equal_approx(original-Fish.stock(state,bank),cargo),"Shared fishery stock")
	slip.disabled=true
	for tick in 16:
		Fleet.advance_ship_movement(state,boat,cells,distances,1);Fleet.fishing_tick(state,boat,cells,distances,1)
	check(stock.fish==1 and boat.holdFish==cargo,"Closed slip took delivery")
	slip.disabled=false
	Fleet.fishing_tick(state,boat,cells,distances,1)
	check(stock.fish==1+cargo and boat.holdFish==0 and not boat.path.is_empty(),"Unload once and return to bank")
	check(Fleet.return_fishing_boat(state,boat,Vector2i(3,2),cells,distances).is_empty(),"Manual recall")
	Fleet.fishing_tick(state,boat,cells,distances,1)
	check(not boat.has("fishingTrip") and stock.fish==1+cargo,"Recall duplicated fish")
	print("FISHING_FLEET failures=",failures," catch=",cargo)
	quit(int(failures>0))
