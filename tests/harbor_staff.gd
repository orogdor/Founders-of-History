extends SceneTree
const Growth=preload("res://scripts/harbor_growth.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Economy=preload("res://scripts/economy_rules.gd")
var game:Dictionary
func weather_at(_cell:Vector2i)->Dictionary:
	return {}
var checks:=0
var failed:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)
func _initialize()->void:
	var economy:=Economy.initial_state(4,"inland",2)
	for good in economy.realms[1].resources:economy.realms[1].resources[good]=120.
	economy.realms[1].pop=45.
	var city:={"id":5,"team":1,"economy":economy,"builderCount":2,"c":1,"r":1,"waterFetchV267":true}
	var state:={"time":1800.,"ages":[1,1],"research":[{"known":[]},{"known":[],"active":null}],"cities":[city],"units":[]}
	var quay:={"type":"dock","team":1,"ready":true,"hp":300.,"overflowQuay":true,"x":1.,"z":2.}
	check(Growth.Ports.upgrade(city,quay),"office sets its default crew cap")
	var working:=quay.duplicate()
	working.erase("overflowQuay")
	economy.buildings=[working]
	var district:={"c":2,"r":1,"team":1,"districtOf":5,"economy":{"buildings":[quay]}}
	city.districts={"2:1":district}
	Growth.schedule_crew(state,city,district,quay,2)
	Labor.allocate(state,city)
	check(quay.assigned==3.,"open at full strength")
	state.time+=910.
	Growth.schedule_crew(state,city,district,quay,2)
	Labor.allocate(state,city)
	check(quay.assigned==1. and working.assigned==3.,"idle annex releases two workers")
	quay.workerLimit=2.
	Labor.allocate(state,city)
	check(quay.assigned==2.,"explicit labor order respected")
	quay.erase("workerLimit")
	state.shipments=[{"leg":0,"legs":[{"stop":{"cityId":5,"port":true,"c":2,"r":1}}]}]
	Growth.schedule_crew(state,city,district,quay,2)
	Labor.allocate(state,city)
	check(quay.assigned==3.,"recall for incoming boat")
	state.shipments[0].leg=1
	state.time+=920.
	Growth.schedule_crew(state,city,district,quay,2)
	check(quay.get("portStandby",false),"past legs do not recall a crew")
	state.ships=[{"c":2,"r":1,"team":1}]
	Growth.schedule_crew(state,city,district,quay,2)
	check(not quay.has("portStandby"),"recall for naval service")
	state.ships=[]
	state.time+=920.
	Growth.schedule_crew(state,city,district,quay,1)
	check(not quay.has("portStandby"),"last dock remains fully staffed")
	game=state
	quay.expandAfter=state.time+100.
	working.expandAfter=state.time+100.
	Growth.tick(self,city)
	Labor.allocate(state,city)
	check(quay.assigned==1. and working.assigned==3.,"district survey and labor allocation agree")
	working.disabled=true
	state.time+=12.
	Growth.tick(self,city)
	Labor.allocate(state,city)
	check(quay.assigned==3. and not quay.has("portStandby"),"closed primary office recalls reserve crew")
	city.team=0
	quay.portStandby=true
	Growth.schedule_crew(state,city,district,quay,2)
	check(not quay.has("portStandby"),"player controls labor after conquest")
	print("HARBOR_STAFF checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
