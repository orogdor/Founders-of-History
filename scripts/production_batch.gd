extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Compute = preload("res://scripts/economy_compute.gd")
const Shifts = preload("res://scripts/resident_shifts.gd")

# One batch for a simulation frame. A town and its districts share staff,
# but each tile has its own harvest weather. No references enter the save.
var towns := {}
var rows := PackedInt32Array()
var weather_rows := []
var groups := []

func add_town(city:Dictionary, now:float, dt:float, food_factor:float, weather_at:Callable)->void:
	Aside.breathe()
	var roster:Dictionary=city.get("residentLife",{})
	var phases:Dictionary=roster.get("workPhases",{})
	var rate:=int(Shifts.RECIPE_RATE) if roster.has("workPhases") else 1
	var town:={"attendance":{}, "tiles":{}, "duration":dt, "factor":roundi(food_factor*100.)*rate}
	towns[city.id]=town
	add_weather(town,city,weather_at)
	for district:Dictionary in city.get("districts",{}).values():
		var buildings:Array=district.get("economy",{}).get("buildings",[])
		if buildings.is_empty() or (buildings.size()==1 and buildings[0].get("virtual",false)):continue
		add_weather(town,district,weather_at)
	if dt<0. or dt>Shifts.DAY:return
	# Work clocks are relative to the preceding midnight to avoid overflow.
	var finish:=now+Shifts.MORNING
	var start:=finish-dt
	var base:=floori(start/Shifts.DAY)*1440-1440
	var lo:=floori(start)-base
	var hi:=floori(finish)-base
	for kind in phases:
		var group:Array=phases[kind]
		if group.is_empty():continue
		var offset:=rows.size()
		for phase in group:
			if int(phase)!=phase or absi(int(phase))>1440:
				rows.resize(offset)
				break
			rows.append(lo-int(phase))
			rows.append(hi-int(phase))
			rows.append(0)
			rows.append(0)
		if rows.size()>offset:
			groups.append([town,kind,offset,group.size(),start-floorf(start),finish-floorf(finish)])

func add_weather(town:Dictionary, ctx:Dictionary, weather_at:Callable)->void:
	Aside.breathe()
	var cell:=Vector2i(ctx.c,ctx.r)
	var weather:Dictionary=weather_at.call(cell)
	var tile:={"attendance":town.attendance,"offset":rows.size(),"yieldFactor":weather.get("localYield",1.)}
	town.tiles[cell]=tile
	weather_rows.append(tile)
	rows.append(roundi(weather.seasonal*1000000.))
	rows.append(roundi(weather.amount*10000.))
	rows.append(roundi(weather.snow*10000.))
	rows.append(town.factor)

func solve()->void:
	Aside.breathe()
	if rows.is_empty():return
	var output:=Compute.run(Compute.WORK,rows,rows.size()/4)
	# Exact same integer boundaries on CPU and GPU, including fractional ticks.
	if output.is_empty():
		output.resize(rows.size())
		for j in range(0,rows.size(),4):
			if rows[j+3]>0:
				output[j+2]=Compute.crop_ppm(rows[j],rows[j+1],rows[j+2])
				output[j+3]=output[j+2]*rows[j+3]
				continue
			var a:=rows[j]
			var b:=rows[j+1]
			var start:=Compute.minutes(a)
			var finish:=Compute.minutes(b)
			output[j]=finish-start
			output[j+1]=Compute.minutes(a+1)-start
			output[j+2]=Compute.minutes(b+1)-finish
	for tile:Dictionary in weather_rows:
		tile.harvest=output[tile.offset+2]/1000000.*tile.yieldFactor
		tile.crop=output[tile.offset+3]/450000000.*tile.yieldFactor
	for group:Array in groups:
		var total:=0.
		var town:Dictionary=group[0]
		var j:int=group[2]
		for i in group[3]:
			total+=output[j]+output[j+2]*group[5]-output[j+1]*group[4]
			j+=4
		town.attendance[group[1]]=clampf(total/group[3],0.,town.duration)

func for_tile(parent:Dictionary,ctx:Dictionary,weather_at:Callable)->Dictionary:
	var town:Dictionary=towns[parent.id]
	var cell:=Vector2i(ctx.c,ctx.r)
	if town.tiles.has(cell):return town.tiles[cell]
	# A new district can be opened by the AI after the batch was prepared.
	var weather:Dictionary=weather_at.call(cell)
	var ppm:=Compute.crop_ppm(roundi(weather.seasonal*1000000.),roundi(weather.amount*10000.),roundi(weather.snow*10000.))
	var factor:=float(weather.get("localYield",1.))
	return {"harvest":ppm/1000000.*factor,"attendance":town.attendance,"crop":ppm*town.factor/450000000.*factor}
