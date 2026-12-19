extends SceneTree

const Collision=preload("res://scripts/house_collision.gd")
const Frontage=preload("res://scripts/port_view.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Growth=preload("res://scripts/harbor_growth.gd")
const Walls=preload("res://scripts/harbor_walls.gd")
const Economy=preload("res://scripts/economy_rules.gd")

class Bank extends Node3D:
	func display_height(x:float,_z:float)->float:
		return -1. if x>21. else .4

var checks:=0
var failed:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var bank:=Bank.new()
	root.add_child(bank)
	var frontage:=Frontage.new()
	var dock:={"type":"dock","ready":true,"hp":100,"x":0.,"z":-88.,"shoreAngle":0.,"assigned":2,"harborOffice":true,"cargoYard":true,"unloadKind":"grain","landEntry":{"x":0.,"z":-76.}}
	for side:int in [-1,1]:
		var arm:=dock.duplicate()
		arm.moleSide=side
		arm.shoreAngle=.6
		var prev:=0.
		for i in range(-16,41):
			var dist:=i*.5
			var foot:=Vector2(Growth.Channel.arm(dist)*side,-dist).rotated(-arm.shoreAngle)+Vector2(arm.x,arm.z)
			var support:Variant=Collision.pier_surface(bank,arm,2,foot.x,foot.y)
			check(support!=null and absf(float(support)-prev)<.24,"continuous stepped support")
			if support!=null:prev=support
	check(Collision.quay_solid(dock,Vector2(-6.1,-82.5),2),"closed warehouse back wall")
	check(not Collision.quay_solid(dock,Vector2(-6.1,-86.65),2),"open cargo entrance")
	check(not Collision.quay_solid(dock,Vector2(0,-84.),2),"jetty centre clear")
	var link:={"stage":2,"access":[],"accessRev":1}
	for i in 77:link.access.append({"x":0.,"z":-76.+i})
	var town:={"id":3,"team":0,"c":1,"r":2,"economy":Economy.initial_state(1,"inland",1),"harborRoad":link}
	town.economy.buildings=[dock]
	frontage.update(bank,town,10.,2)
	var gate:=frontage.checkpoint
	check(gate.obstructs(Vector2(3.6,-70.)),"first-person gate tower solid")
	check(gate.obstructs(Vector2(3.6,-59.)) and gate.obstructs(Vector2(-3.6,-58.)),"paired curtains")
	check(not gate.obstructs(Vector2(3.6,-5.)),"junction stays open")
	for i in 77:
		check(not gate.obstructs(Vector2(0.,-76.+i)),"cart lane clear")
	check(frontage.dray.convoy==null,"no fictitious delivery on idle quay")
	var cargo:={"leg":2,"unloadAt":14.}
	Ports.record_landing(dock,cargo,3.)
	cargo.unloadAt=16.
	Ports.record_landing(dock,cargo,1.)
	check(dock.lastLandedAt==14. and dock.portCalls==1 and dock.landedUnits==4.,"first physical load dispatches once")
	for age in range(1,7):
		frontage.update(bank,town,15.,age)
		var cart:Node3D=frontage.dray.convoy
		check(is_instance_valid(cart) and cart.visible,"dispatch era %d"%age)
		var prior:=cart.position.z
		frontage.update(bank,town,21.,age)
		check(cart.position.z>prior and not gate.obstructs(Vector2(cart.position.x,cart.position.z)),"cart passes entrance")
		frontage.update(bank,town,90.,age)
		await process_frame
		check(frontage.dray.convoy==null,"clear after transfer")
	check(dock.portCalls==1 and dock.landedUnits==4.,"animation does not mint a second consignment")
	frontage.update(bank,town,21.,2)
	link.closed=true
	frontage.update(bank,town,22.,2)
	check(gate.blocked.is_empty() and frontage.dray.convoy==null,"closed link drops collision and cart")
	link.closed=false
	town.economy.buildings.append({"type":"well","x":3.6,"z":-57.,"hp":60})
	frontage.update(bank,town,23.,2)
	check(not gate.obstructs(Vector2(3.6,-57.)),"existing property overrides wall")
	town.economy.buildings.clear()
	frontage.update(bank,town,24.,2)
	await process_frame
	check(bank.get_child_count()==0 and gate.blocked.is_empty(),"last dock removed cleanly")
	var mesh:=Walls.new()
	mesh.span(Vector2(0,-39),Vector2(0,-37),Vector2.ZERO,18.,2.,bank.display_height,[[4.,-38.,1.,1.]])
	check(mesh.obstructs(Vector2(-4.3,-38.)) and not mesh.obstructs(Vector2(4.3,-38.)),"road obstacle leaves one side clear")
	mesh.span(Vector2(30,-39),Vector2(30,-37),Vector2.ZERO,18.,2.,bank.display_height,[])
	check(not mesh.obstructs(Vector2(34.3,-38.)),"no towers in sea")
	var sites:=[Vector2(20,0)]
	Growth.add_contour(sites,{"x":0.,"z":0.},[Vector2(20,1),Vector2(11,0),Vector2(70,0),Vector2(42,-30)])
	check(sites==[Vector2(20,0),Vector2(42,-30)],"select only new reachable shoreline samples")
	bank.queue_free()
	await process_frame
	print("HARBOR_ACCESS checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
