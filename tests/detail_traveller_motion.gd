extends SceneTree
# godot --headless -s res://tests/detail_traveller_motion.gd
# Drive the actual render callbacks. Calling sync() once per test step would
# mask animation judder from the lower-frequency world visibility scan.
const Traffic=preload("res://scripts/detail_travellers.gd")
const Carts=preload("res://scripts/harbor_carts.gd")
const Vehicles=preload("res://scripts/freight_vehicles.gd")

class DetailHost extends Node3D:
	var detail_mode:=true
	var elapsed:=0.
	var game:={"ages":[6],"cities":[],"time":0.,"shipments":[]}
	var ocean:=false
	func detail_rendered_height(_x:float,_z:float)->float:
		return -1. if ocean else 1.
	func display_height(_x:float,_z:float)->float:return 1.
	func detail_unit_nav(_tile:Vector2i,_source:int)->Variant:return null

class Counter extends Traffic:
	var scans:=0
	func sync()->void:
		scans+=1
		super.sync()

var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:run.call_deferred()

func run()->void:
	for hz in [30,60,144]:
		sample("road",hz,3.)
		sample("sea",hz,150.)
	sample("rail",60,225.)
	handoff()
	harbor()
	flight()
	infantry()
	distant()
	print("DETAIL_TRAVELLER_MOTION ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)

func fixture(host:DetailHost,mode:String,speed:float)->Counter:
	host.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(host)
	host.ocean=mode=="sea"
	var traffic:=Counter.new()
	host.add_child(traffic)
	host.game.shipments=[{"id":7,"team":0,"goods":{"fish":6.},"mode":mode,
		"c":1,"r":1,"travelClock":0.,"travelDuration":225./speed,"path":[{"c":2,"r":1}]}]
	traffic.setup(host,Vector2i.ONE)
	return traffic

func sample(mode:String,hz:int,speed:float)->void:
	var host:=DetailHost.new()
	var traffic:=fixture(host,mode,speed)
	var cargo:Dictionary=host.game.shipments[0]
	var node:Node3D=traffic.entries["trade:7"].root
	var wagon:=node.get_node_or_null("MerchantWagon")
	var last_x:=node.position.x
	var last_roll:=0.
	var stalled:=0
	var peak_error:=0.
	var bad_wheels:=0
	var dt:=1./hz
	for frame in range(1,hz+1):
		host.elapsed=dt*frame
		host.game.time=host.elapsed
		cargo.travelClock=host.elapsed
		traffic._process(dt)
		var metres:=node.position.x-last_x
		if metres<.0001:stalled+=1
		peak_error=maxf(peak_error,absf(metres-speed*dt))
		if wagon!=null:
			var axle:Node3D=wagon.get_node("Axle0")
			var turn:=angle_difference(last_roll,axle.rotation.x)
			if absf(turn*axle.position.y-metres)>.0001:bad_wheels+=1
			last_roll=axle.rotation.x
		last_x=node.position.x
	var title:="%s/%dHz"%[mode,hz]
	print(title," stalled=",stalled," peak_step_error_m=",snappedf(peak_error,.00001)," scans=",traffic.scans)
	check(stalled==0 and peak_error<.0001,title+" moves on each visible frame")
	check(traffic.scans<=22,title+" reuses visible entries between scans")
	check(bad_wheels==0,title+" wheels follow the road distance")
	var held:=node.transform
	var body:Node3D=node.get_node("MerchantWagon/Body") if wagon!=null else node.get_child(0)
	var held_body:=body.transform
	for frame in hz:traffic._process(dt)
	check(node.transform==held and body.transform==held_body,title+" freezes the pose and suspension in pause")
	check(is_equal_approx(float(cargo.travelClock),1.) and cargo.goods.fish==6.,title+" visual time leaves the economy untouched")
	host.free()

func tick(host:DetailHost,traffic:Counter,dt:float)->void:
	host.elapsed+=dt
	host.game.time=host.elapsed
	traffic._process(dt)

func handoff()->void:
	var host:=DetailHost.new()
	var traffic:=fixture(host,"road",3.)
	var cargo:Dictionary=host.game.shipments[0]
	var cart:Node3D=traffic.entries["trade:7"].root
	var axle:Node3D=cart.get_node("MerchantWagon/Axle0")
	cargo.travelClock=37.5
	traffic.sync()
	var start:=cart.position.x
	var angle:=axle.rotation.x
	var neighbor:=Node3D.new()
	host.add_child(neighbor)
	traffic.recenter(neighbor,Vector2i(2,1))
	cargo.travelClock+=1./60.
	tick(host,traffic,1./60.)
	check(cart==traffic.entries["trade:7"].root,"Same wagon after moving the camera into another tile")
	check(absf(cart.position.x+225.-start-.05)<.0001,"Road position rebases by one tile")
	check(absf(angle_difference(angle,axle.rotation.x)*axle.position.y-.05)<.0001,"The axle spins only by road distance after rebasing")
	cargo.travelClock=74.99
	traffic.sync()
	var before:=cart.position
	cargo.c=2
	cargo.path=[]
	cargo.travelClock=0.
	tick(host,traffic,.02)
	check(before.distance_to(cart.position)<.12,"Delivery at the end of the lane has no jump to the default parking space")
	check(absf(angle_difference(cart.rotation.y,PI*.5))<.001,"The parked wagon retains its heading")
	cargo.path=[{"c":2,"r":2}]
	cargo.travelClock=.02
	cargo.travelDuration=65.
	tick(host,traffic,.02)
	check(cart.rotation.y>1. and cart.rotation.y<PI*.5,"The next street turns the wagon gradually")
	host.game.shipments.clear()
	tick(host,traffic,.08)
	check(traffic.entries.is_empty(),"A delivered shipment leaves no model")
	host.free()

func harbor()->void:
	var host:=DetailHost.new()
	host.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(host)
	var lane:=[]
	for i in 26:lane.append({"x":float(i),"z":0.})
	var city:={"team":0,"c":1,"r":1,"harborRoad":{"stage":1,"access":lane}}
	var dray:=Carts.new()
	dray.update(host,city,0.,4,0.,"fish")
	check(is_instance_valid(dray.convoy),"Dispatch a harbor cart")
	for i in 90:dray.update(host,city,2.5+i/60.,4,0.,"fish")
	var team:Node3D=dray.convoy.get_node_or_null("DraughtAnimal")
	check(team!=null and team.has_meta("animal_player"),"Harnessed animal has its own motion")
	if team!=null and team.has_meta("animal_player"):
		var player:AnimationPlayer=team.get_meta("animal_player")
		var at:=player.current_animation_position
		check(player.assigned_animation=="pull","The horse pulls the cart")
		dray.update(host,city,4.,4,0.,"fish")
		check(not is_equal_approx(player.current_animation_position,at),"Hooves move as the wheels turn")
		at=player.current_animation_position
		var body:Node3D=dray.convoy.get_node("MerchantWagon/Body")
		var held:=body.transform
		dray.update(host,city,4.,4,0.,"fish")
		check(held==body.transform and at==player.current_animation_position,"Pausing holds horse and cart together")
		dray.update(host,city,2.9+dray.track.get_baked_length()/2.3,4,0.,"fish")
		check(player.assigned_animation=="idle","Horse rests when the load has arrived")
	dray.update(host,city,100.,4,0.,"fish")
	check(not is_instance_valid(dray.convoy),"Cart clears after unloading")
	host.free()

func flight()->void:
	var host:=DetailHost.new()
	var traffic:=fixture(host,"air",1.)
	var cargo:Dictionary=host.game.shipments[0]
	cargo.flightDuration=4.
	cargo.flightPosition={"c":1.,"r":1.}
	cargo.flightHeading=PI*.5
	cargo.flightLeft=4.
	traffic.sync()
	var plane:Node3D=traffic.entries["trade:7"].root
	var prop:Node3D=plane.get_node("PeriodFreight/PortPropeller")
	var mismatches:=0
	for frame in range(1,121):
		cargo.flightLeft=4.-frame/60.
		cargo.flightPosition.c=1.+frame/240.
		tick(host,traffic,1./60.)
		if absf(plane.position.x-225.*frame/240.)>.0001 or absf(angle_difference(prop.rotation.z,Vehicles.Motion.rotor(cargo)))>.0001:
			mismatches+=1
	check(mismatches==0,"Flight and propeller clocks match at every intermediate frame")
	host.free()

func infantry()->void:
	var host:=DetailHost.new()
	var traffic:=fixture(host,"road",3.)
	host.game.shipments.clear()
	host.game.ages=[4]
	var army:={"id":2,"team":0,"c":1,"r":1,"path":[{"c":2,"r":2}],"travelClock":0.,"travelDuration":120.}
	var soldier:={"kind":"arquebusier","team":0,"armyId":2,"men":[{"hp":100.}],"hp":100.}
	host.game.armies=[army]
	host.game.units=[soldier]
	traffic.sync()
	var unit:Node3D=traffic.entries["unit:0"].root
	var model:Node3D=traffic.entries["unit:0"].people[0]
	var player:AnimationPlayer=model.get_meta("traveller_animation")
	var stale:=0
	for frame in range(1,61):
		var angle:=player.current_animation_position
		army.travelClock=frame/60.
		tick(host,traffic,1./60.)
		if angle==player.current_animation_position or absf(unit.position.x-225.*frame/7200.)>.0001:stale+=1
	check(stale==0,"Foot soldiers on the same road use each step of the campaign clock")
	check(absf(unit.rotation.y-atan2(225.,195.))<.001,"Diagonal marching respects the tile aspect ratio")
	var at:=player.current_animation_position
	for frame in 60:traffic._process(1./60.)
	check(at==player.current_animation_position and player.callback_mode_process==AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL,"Soldier walk cycle is paused with the simulation")
	var local:={"x":0.,"z":1.,"moving":true,"heading":0.}
	host.game.deployments={"1:1":{"0":local}}
	army.path=[]
	traffic.sync()
	local.x=.025
	tick(host,traffic,1./60.)
	check(absf(unit.position.x-.025)<.0001 and unit.position.z==1.,"Soldier follows local deployment between world scans")
	host.free()

func distant()->void:
	var eye:=Camera3D.new()
	root.add_child(eye)
	eye.current=true
	eye.position=Vector3(0,200,0)
	eye.look_at(Vector3.ZERO,Vector3.FORWARD)
	for mode in ["road","sea"]:
		var host:=DetailHost.new()
		var traffic:=fixture(host,mode,60.)
		var cargo:Dictionary=host.game.shipments[0]
		var vehicle:Node3D=traffic.entries["trade:7"].root
		cargo.travelClock=1./60.
		tick(host,traffic,1./60.)
		if mode=="road":
			check(vehicle.position.x==0.,"Distant wagons only update on visibility scans")
		else:
			check(absf(vehicle.position.x-1.)<.0001,"Fast ships visible from above update between scans")
		cargo.travelClock=3./60.
		tick(host,traffic,2./60.)
		check(absf(vehicle.position.x-3.)<.0001,"Distant traffic advances on regular scans")
		host.free()
	eye.free()
