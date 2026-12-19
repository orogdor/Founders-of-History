extends SceneTree
const Growth=preload("res://scripts/harbor_growth.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Works=preload("res://scripts/quay_works.gd")
var checks:=0
var failed:=0
var game:={"time":100.,"ages":[2]}
func detail_visual_for(_c:int,_r:int)->PackedVector4Array:
	var samples:=PackedVector4Array()
	samples.resize(289)
	samples.fill(Vector4(0.,0.,-.25,-1.))
	return samples
func weather_at(_cell:Vector2i)->Dictionary:return {"amount":.8}
func expand_harbor(_city,_ctx,_b)->bool:
	check(false,"player action required")
	return false
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		push_error(label)
func _initialize()->void:
	var dock:={"x":0.,"z":0.,"type":"dock","shoreAngle":0.,"harborOffice":true,"assigned":2,"ready":true,"hp":350}
	var stock:={"wood":120.,"plank":40.,"stone":100.}
	var city:={"id":1,"c":1,"r":2,"team":0,"economy":{"realms":[{"resources":stock,"pop":190}],"buildings":[dock]}}
	game.ages[0]=0
	city.team=1
	game.ages.append(0)
	city.economy.realms.append({"resources":stock,"pop":190})
	Growth.tick(self,city)
	check(not dock.has("wear"),"stone age stays unchanged")
	city.team=0
	game.ages[0]=2
	for n in 10:
		game.time+=60.
		Growth.tick(self,city)
	check(is_equal_approx(dock.channelDepth,3.075),"local soundings")
	check(stock.wood==120. and not dock.has("portJob"),"no automatic player spending")
	check(Growth.start(city,dock,"yard"),"start yard")
	check(not Growth.start(city,dock,"yard") and stock.wood==106.,"only pay once")
	Growth.advance(dock,45.,{})
	check(Works.phase(dock)==2,"construction")
	var restored:Dictionary=JSON.parse_string(JSON.stringify(dock))
	Growth.advance(restored,30.,{})
	check(restored.cargoYard and Ports.rate(restored)>Ports.rate(dock),"saved progress")
	check(not Growth.start(city,restored,"mole"),"survey required")
	check(Growth.start(city,restored,"mole",-1),"outer arm")
	Growth.advance(restored,150.,{})
	var plain:=restored.duplicate(true)
	plain.erase("moleSide")
	for b in [plain,restored]:Growth.advance(b,3600.,{"amount":1.})
	check(restored.scour<plain.scour and restored.silt>plain.silt,"wave shelter trades scour for silt")
	var silt:float=restored.silt
	check(Growth.start(city,restored,"repair"),"repair")
	Growth.advance(restored,45.,{})
	check(restored.wear==0 and restored.scour==0 and restored.silt>=silt,"repairs do not dredge")
	check(Growth.start(city,restored,"dredge"),"dredge")
	Growth.advance(restored,60.,{})
	check(restored.silt==0. and restored.wear>0.,"dredging does not repair")
	var military:=restored.duplicate(true)
	check(not Growth.start(city,military,"navy"),"navy needs slip")
	military.fittings={"slip":true}
	var base_repair:=Ports.repair_rate(military)
	check(Growth.start(city,military,"navy"),"build naval station")
	Growth.advance(military,90.,{})
	check(is_equal_approx(Ports.repair_rate(military),base_repair*1.5),"trained repairs")
	check(not Growth.start(city,military,"fish"),"exclusive terminal")
	check(Growth.start(city,restored,"fish"),"fish landing")
	Growth.advance(restored,45.,{})
	check(Ports.cargo_rate(restored,{"goods":{"fish":4}})>Ports.cargo_rate(restored,{"goods":{"ore":4}}),"fish priority")
	var stop:={"cityId":1,"c":1,"r":2}
	var cargo:={"team":0,"id":2,"goods":{"fish":4.}}
	var state:={"ages":[2],"shipments":[cargo],"time":10.}
	var deep:=dock.duplicate(true)
	deep.x=22.
	city.economy.buildings.append(deep)
	dock.silt=2.3
	check(is_same(Ports.assign_berth(state,city,stop,cargo),deep),"shallow berth skipped")
	Ports.allowance(state,cargo,stop,deep)
	deep.silt=3.
	check(is_same(Ports.assign_berth(state,city,stop,cargo),deep),"finish existing call")
	Ports.release(cargo,deep)
	check(Ports.assign_berth(state,city,stop,cargo).is_empty(),"both shoaled")
	for n in [24,25,60,100,180]:
		check(Growth.target(n,2,0)==Growth.BASE[Growth.tier(n)],"tier")
		check(Growth.target(n,0,9)==1,"no stone expansion")
	var root_dock:={}
	root_dock.unloadId=5
	for i in 2:
		root_dock.newWaits=2
		Growth.pressure(root_dock,[root_dock],300.)
	check(root_dock.trafficBonus==1,"two busy windows")
	for era in range(1,7):
		var pier:=Node3D.new()
		Works.new().build(pier,Vector3.ZERO,0.,restored,era)
		check(pier.get_node("Quayside").get_child_count()>0,"visual era %d"%era)
		pier.free()
		for q:Vector2 in Growth.candidates(dock,era):
			check(absf(q.x)<107. and absf(q.y)<92.,"candidate bounds")
	check(not Growth.fits([dock],dock,{"p":{"x":4,"z":0},"shoreAngle":0.},2),"vessel clearance")
	check(Growth.fits([dock],dock,{"p":{"x":20,"z":0},"shoreAngle":0.},2),"adjacent pier")
	# Reproducible hour-long weather traces, with checkpoint and reload.
	for profile in 5:
		for seed_index in 4:
			var rng:=RandomNumberGenerator.new()
			rng.seed=1234+4*profile+seed_index
			var sample:={"riverBankV276":profile==0}
			if profile==2:sample.fittings={"quay":true}
			if profile==3:sample.moleSide=1
			var copy:=sample.duplicate(true)
			for step in 120:
				var weather:={"amount":rng.randf(),"cover":1. if profile==4 else 0.}
				Growth.advance(sample,30.,weather)
				if step==60:copy=JSON.parse_string(JSON.stringify(copy))
				Growth.advance(copy,30.,weather)
			check(is_equal_approx(sample.wear,copy.wear) and is_equal_approx(sample.scour,copy.scour) and is_equal_approx(sample.silt,copy.silt),"weather save continuity")
			check(Ports.depth(sample)>0. and sample.wear<=1. and sample.scour<=1.,"bounded wear")
	print("HARBOR GROWTH checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
