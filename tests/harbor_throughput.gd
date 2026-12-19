extends SceneTree

## Identical manifest and arrival times for each trial, no route or market
## changes. Measure the actual queue, including calls with zero wait time.
const Ports=preload("res://scripts/port_operations.gd")
const STOP:={"c":3,"r":2,"cityId":1,"port":true}
const COUNT:=24
const LOAD:=18.
var failures:=0
var checks:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	failures+=1
	printerr("FAIL ",what)

func trace(count:int,workers:int,marked:bool,deep:bool,reload_at:int=-1)->Dictionary:
	var state:={"ages":[2],"time":0.,"shipments":[]}
	var city:={"id":1,"team":0,"c":3,"r":2,"economy":{"buildings":[]}}
	state.cities=[city]
	for i in count:
		var b:={"type":"dock","x":float(i)*23.,"z":0.,"hp":300.,"ready":true,"assigned":workers,
			"harborOffice":true,"cargoYard":true,"fittings":{"hoist":true,"quay":true},
			"approach":{"drift":0.,"sounding":.32},"marked":marked,"basin":deep}
		if workers==0:b.assigned=2 if i==0 else 1
		city.economy.buildings.append(b)
	var finished:=0
	var peak:=0
	var waiting:=0.
	var received:=0.
	for i in 4001:
		state.time=.25*i
		# One ship arrives every three seconds. Each is carrying 18 units.
		if i%12==0 and i<COUNT*12:
			state.shipments.append({"id":i+1,"leg":0,"team":0,"goods":{"wood":LOAD}})
		if i==reload_at:
			state=JSON.parse_string(JSON.stringify(state))
			city=state.cities[0]
		var queued:=0
		for cargo:Dictionary in state.shipments.duplicate():
			var berth:=Ports.assign_berth(state,city,STOP,cargo)
			var allowance:=Ports.allowance(state,cargo,STOP,berth)
			if cargo.get("portStage","")=="queue":
				queued+=1
				waiting+=.25
			var moved:=minf(Ports.remaining_units(cargo),allowance)
			if moved<=0.:continue
			received+=moved
			Ports.record_landing(berth,cargo,moved)
			cargo.transferred=float(cargo.get("transferred",0.))+moved
			if Ports.remaining_units(cargo)<.00001:
				Ports.release(cargo,berth)
				state.shipments.erase(cargo)
				finished+=1
		peak=maxi(peak,queued)
		if finished==COUNT:break
	var landed:=0.
	var calls:=0
	var recorded:=0.
	for berth:Dictionary in city.economy.buildings:
		landed+=float(berth.get("landedUnits",0.))
		calls+=int(berth.get("portCalls",0))
		recorded+=float(berth.get("waitTotal",0.))
		check(not berth.has("unloadId"),"free berth at end")
	check(finished==COUNT and calls==COUNT,"all calls exactly once")
	check(is_equal_approx(received,COUNT*LOAD) and is_equal_approx(received,landed),"all units exactly once")
	check(is_equal_approx(waiting,recorded),"recorded waiting matches observed queues")
	return {"finish":float(state.time),"mean":waiting/COUNT,"peak":peak,"cargo":snappedf(landed,.01)}

func _initialize()->void:
	var bare:=trace(1,3,false,false)
	var marked:=trace(1,3,true,false)
	var one:=trace(1,3,true,true)
	var two:=trace(2,3,true,true)
	var equal_staff:=trace(2,0,true,true)
	var split:=trace(2,1,true,true)
	var restored:=trace(2,3,true,true,145)
	print("NORMAL ",bare," MARKED ",marked," DEEP ",one)
	print("SAME_STAFF ",equal_staff)
	print("TWO ",two," ONE_WORKER_EACH ",split," RESTORED ",restored)
	check(marked.finish<bare.finish and one.finish<marked.finish,"pilotage and dredging shorten turnaround")
	check(two.mean<one.mean and two.peak<one.peak and two.finish<one.finish,"second berth reduces real waiting")
	check(two.finish<equal_staff.finish and equal_staff.finish<split.finish,"a quay needs workers")
	check(two==restored,"queue survives save and reload")
	print("HARBOR_THROUGHPUT checks=",checks," failed=",failures)
	quit(1 if failures>0 else 0)
