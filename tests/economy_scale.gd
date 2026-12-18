extends SceneTree
## Optional local comparison. Includes data preparation, upload and readback.
## Run with --rendering-method mobile --rendering-driver vulkan.

const EngineCalc=preload("res://scripts/economy_compute.gd")
const Batch=preload("res://scripts/production_batch.gd")
const Urban=preload("res://scripts/historic_urban.gd")
func _initialize():run.call_deferred()
func run():
	var calc=EngineCalc.new()
	calc.start()
	var weather=func(_cell):return {"seasonal":.025,"amount":.86,"snow":.215}
	var towns=[]
	for i in 50:
		var jobs={"farm":[],"bakery":[],"lumber":[],"quarry":[]}
		for j in 200:jobs[jobs.keys()[j%4]].append(j%47)
		towns.append({"id":i,"r":i/10,"c":i%10,"residentLife":{"workPhases":jobs}})
	var sites=[]
	var houses=[]
	for i in 1000:sites.append({"globalX":float(i%33)*5.,"globalZ":float(i/33)*5.,"priority":0.})
	for i in 350:houses.append({"x":float(i%20)*8.,"z":float(i/20)*8.})
	var expected=[]
	for enabled in [false,true]:
		calc.enabled=enabled
		var plans=[]
		var rankings=[]
		for i in 7:
			var start=Time.get_ticks_usec()
			var b=Batch.new()
			for town in towns:b.add_town(town,241.55,.9,1.12,weather)
			b.solve()
			plans.append((Time.get_ticks_usec()-start)*.001)
			var rows=sites.duplicate(true)
			start=Time.get_ticks_usec()
			Urban.rank_courtyards(rows,houses)
			rankings.append((Time.get_ticks_usec()-start)*.001)
			var result=[b.towns,rows]
			if expected.is_empty():expected=result
			if expected!=result:
				push_error("CPU and Vulkan produced different economic plans")
				calc.stop()
				quit(1)
				return
		plans.sort()
		rankings.sort()
		if enabled and calc.dispatches==0:
			print("Vulkan unavailable. Only CPU measurements are valid.")
			break
		print("Vulkan ",enabled," work_ms=",plans[3]," plots_ms=",rankings[3]," rows=",calc.rows)
	calc.stop()
	quit()
