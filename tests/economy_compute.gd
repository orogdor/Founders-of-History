extends SceneTree

const Batch=preload("res://scripts/production_batch.gd")
const Compute = preload("res://scripts/economy_compute.gd")
const Shifts = preload("res://scripts/resident_shifts.gd")
const Rules = preload("res://scripts/economy_rules.gd")
const Merchants = preload("res://scripts/world_merchants.gd")
const Forest = preload("res://scripts/forestry.gd")
const Urban = preload("res://scripts/historic_urban.gd")
var gpu := Compute.new()
var failures := 0
var checks := 0

func check(ok:bool, message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	gpu.start()
	var roster:={"workPhases":{"farm":[0,1,7,32],"bakery":[-120,-109],"keep":[720,721]}}
	for t in [0.2,240.4,301.,540.01,960.,1439.8,124801.1]:
		for dt in [.125,1.3,17.1,1440.]:
			var batch:=Batch.new()
			var city:={"id":1,"c":1,"r":2,"residentLife":roster,"districts":{"farm":{"c":3,"r":2,"economy":{"buildings":[{}]}}}}
			var weather:=func(cell):return {"seasonal":.0482 if cell.x==1 else -.065,"amount":.5,"snow":0. if cell.x==1 else 1.}
			batch.add_town(city,t,dt,1.12,weather)
			batch.solve()
			var result:=batch.for_tile(city,city,weather)
			var rural:=batch.for_tile(city,city.districts.farm,weather)
			check(absf(rural.crop-.92*3.*1.12/4.5)<1.e-9,"District harvest")
			for kind in roster.workPhases:
				var reference:=Shifts.available(roster,kind,t,dt)
				check(absf(float(result.attendance.get(kind,reference))-reference)<1.e-8,"Shift boundary "+kind)
			check(absf(result.crop-1.0632*3.*1.12/4.5)<1.e-9,"Weather and harvest rate")
	var households:=[{"occupants":4.},{"occupants":2.}]
	for tax in Rules.Taxes.RATES:
		var needs:=Rules.demand(households,6.,.46,tax)
		check(needs[0]==180 and needs[1]==276 and needs[2]==roundi(tax*6000.),"Population and tax")
		check(needs[4]==120 and needs[9]==92,"Household portions")
	check(Rules.demand(households,6.1,.46,.05).is_empty(),"Keep fractional population on CPU")
	var sites:=[]
	var homes:=[]
	var world:={"resources":[]}
	for i in 64:
		homes.append({"x":float(i)-31.,"z":0.})
		sites.append({"globalX":float(i)-32.,"globalZ":[10.5,12.,17.,20.,14.1,19.5,21.][i%7],"priority":3.})
		world.resources.append({"kind":"tree","id":i,"x":i-31.,"z":0.,"removed":i%2==0,"amount":24.})
	var cpu_world:=world.duplicate(true)
	var cpu_sites:=sites.duplicate(true)
	var occupied:=[{"type":"house","x":0.,"z":0.,"hp":100.}]
	gpu.enabled=false
	Urban.rank_courtyards(cpu_sites,homes)
	Forest.natural_regrowth({"time":60.},cpu_world,30.,occupied)
	gpu.enabled=true
	Urban.rank_courtyards(sites,homes)
	Forest.natural_regrowth({"time":60.},world,30.,occupied)
	check(world==cpu_world,"Tree restoration and occupied sites")
	check(sites==cpu_sites,"Courtyard ranking and boundary cases")
	var stops:=[]
	for i in 19:
		stops.append({"port":i%2==0,"exit":{"c":i*2,"r":i},"c":i,"r":i%5,"tariff":.5,"restSeconds":240.})
	var links:=Merchants.stop_matrix(stops)
	if RenderingServer.get_current_rendering_driver_name()=="vulkan":
		check(gpu.verified.size()==5,"All compute kernels verified")
		check(links.size()==19*19*4,"Trade matrix")
		for i in links.size()/4:
			var a:Dictionary=stops[i/19]
			var b:Dictionary=stops[i%19]
			check(links[i*4]==Merchants.distance(a,b) and links[i*4+1]==(Merchants.distance(a.exit,b.exit) if a.port and b.port else -1) and links[i*4+2]==2575000,"Trade costs")
	else:check(gpu.dispatches==0,"Headless fallback")
	print("ECONOMY_COMPUTE checks=",checks," rows=",gpu.rows," failures=",failures)
	gpu.stop()
	quit(1 if failures>0 else 0)
