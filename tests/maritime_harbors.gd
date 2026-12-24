extends SceneTree
const Ports=preload("res://scripts/port_operations.gd")
const Navy=preload("res://scripts/ai_navy.gd")
const Fleet=preload("res://scripts/naval_rules.gd")
const Marker=preload("res://scripts/world_marker_models.gd")
const Coast=preload("res://scripts/coastal_placement.gd")
const View=preload("res://scripts/port_view.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
class Bank extends Node3D:
	func display_height(_x:float,_z:float)->float:return .45

class TidalFlat extends Node3D:
	func display_height(_x:float,z:float)->float:return clampf((z+15.)*.025,-.09,.55)

var fails:=0
var checks:=0
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		fails+=1
		push_error(what)

func _initialize():call_deferred("run")
func run():
	for key in ["fishing_boat","transport","dispatch","warship","ram_galley","quay","hoist","slip","beacon","office"]:
		var art:Texture2D=load("res://assets/ui/fleet/"+key+".webp")
		check(art!=null and art.get_width()==192,"Fleet artwork "+key)
	var shallow:=func(x,_z):return x*.014
	var gentle:=func(x,_z):return x*.005
	var wet:=func(x,_z):return x*.0014
	var sea:=func(x,_z):return x<0.
	check(Coast.sea("dock",Vector2.ZERO,shallow,shallow,sea).has("landEntry"),"Piled jetty with dry approach")
	var plank:=Coast.sea("dock",Vector2.ZERO,gentle,gentle,sea)
	check(plank.has("landEntry") and float(plank.landEntry.x)>13.,"A plankway crosses a gentle beach up to dry ground")
	check(Coast.sea("dock",Vector2.ZERO,wet,wet,sea).has("error"),"Reject flooded entry")
	var flat:=TidalFlat.new()
	root.add_child(flat)
	for era in [1,2]:
		var yard_art:=Node3D.new()
		flat.add_child(yard_art)
		for bare in [true,false]:View.Works.new().boat_shop(yard_art,Vector3.ZERO,era,bare,0)
		check(yard_art.has_node("ShipwrightHoist") and yard_art.has_node("ShipwrightBench"),"Shipwright fixtures")
	var slip=preload("res://scripts/shipyard_work.gd").new()
	var order:={"ship":true,"kind":"dispatch","progress":0.,"total":10.,"harbor":{"c":3,"r":2,"x":0.,"z":0.}}
	var works:={"c":3,"r":2,"team":1,"training":[order]}
	for progress in [0.,5.,9.]:
		order.progress=progress
		slip.update(flat,works,2)
		check(is_instance_valid(slip.frame) and slip.frame.has_node("Slipway"),"Shallow tidal slip at "+str(progress))
		if progress==5.:check(slip.frame.has_node("Planking"),"Half-planked hull on stocks")
	works.training=[]
	slip.update(flat,works,2)
	check(slip.frame==null,"Clear slip after launch")
	flat.queue_free()
	var shore:=PackedVector4Array()
	for r in 17:
		for c in 17:shore.append(Vector4(0,0,(r-8.)*.38,r-8.))
	for yard in [false,true]:
		var sites:=Coast.waterfront_sites(shore,yard)
		check(not sites.is_empty(),"Contour search")
		for p:Vector2 in sites:
			check(p.y>=10. if yard else absf(p.y)<.01,"Placement on correct side of beach")
	var cells:=[]
	for r in Grid.ROWS:
		for c in Grid.COLS:cells.append({"c":c,"r":r,"land":r!=3 or c<3 or c>13})
	var distances:=Fleet.sea_distances(cells)
	check(Fleet.basin_at(Fleet.basin_sizes(cells),Vector2i(3,2))==11,"Basin size")
	var guard:={"team":1,"kind":"warship","hp":320.,"path":[],"c":3,"r":3,"homeBerth":{"c":3,"r":2}}
	var invader:={"team":0,"kind":"warship","hp":500.,"c":9,"r":3}
	var convoy:={"team":1,"kind":"transport","hp":300.,"c":6,"r":3,"cargo":{"kind":"settler"}}
	var patrol:={"ships":[guard,invader],"research":[{},{"known":["shipbuilding"]}],"time":10.,"relations":{"0:1":{"status":"war"}}}
	Navy.guard_coast(patrol,guard,cells,distances)
	check(guard.path.is_empty(),"No pursuit through fog")
	patrol.ships.append(convoy)
	patrol.time+=6.
	Navy.guard_coast(patrol,guard,cells,distances)
	check(guard.path.size()==2,"Escort loaded ship with clearance")
	guard.path=[]
	patrol.harborLights=[{"team":1,"c":9,"r":2}]
	patrol.time+=6.
	Navy.guard_coast(patrol,guard,cells,distances)
	check(guard.path.size()==4,"Respond to a beacon in short legs")
	guard.path=[]
	guard.c=6
	patrol.time+=6.
	patrol.peaceUntilV276=100.
	convoy.cargo=null
	Navy.guard_coast(patrol,guard,cells,distances)
	check(guard.path.size()==3 and guard.path.back().c==3,"Return home under truce")
	var river:=Grid.COLS+3
	cells[river]={"land":true,"river":true,"riverWidth":7.,"riverTo":{"c":3,"r":0}}
	cells[river+1]={"land":true,"river":true,"riverWidth":7.,"riverTo":{"c":4,"r":0}}
	check(Fleet.sea_path(cells,distances,["shipbuilding"],Vector2i(3,1),Vector2i(4,1))==null,"No naval shortcut across unlinked riverbanks")
	check(not Fleet.river_landing(cells,Vector2i(3,1)),"No isolated river landing")
	cells[river].riverTo={"c":4,"r":1}
	check(Fleet.sea_path(cells,distances,["shipbuilding"],Vector2i(3,1),Vector2i(4,1))!=null,"Connected reaches remain navigable")
	check(Fleet.river_landing(cells,Vector2i(3,1)) and Fleet.harbor_exit(cells,distances,["fishing"],Vector2i(3,1),true).c==3,"Merchant starts on the port river")
	cells[river]={"land":true}
	cells[river+1]={"land":true}
	var meeting:={"cities":[],"ships":[{"team":0,"hp":5,"c":2,"r":3},{"team":1,"hp":7,"c":3,"r":3}]}
	check(Navy.Diplomacy.contacts(meeting).size()==1,"Hail nearby crew")
	meeting.ships[0].hp=0
	check(Navy.Diplomacy.contacts(meeting).is_empty(),"No contact from wreck")
	var call:={"leg":2}
	var logbook:={}
	Ports.record_landing(logbook,call,3.)
	Ports.record_landing(logbook,call,4.)
	check(logbook.portCalls==1 and logbook.landedUnits==7.,"Port call across multiple deliveries")
	var dock:={"type":"dock","x":0.,"z":0.,"team":1,"ready":true,"hp":100,"assigned":2}
	var yard:={"type":"harbor","shipyardOnly":true,"x":16.,"z":11.,"team":1,"ready":true,"hp":300}
	var goods:={"wood":500.,"stone":260.,"plank":360.,"iron":30.,"fish":62.,"bread":3.}
	var city:={"id":1,"c":3,"r":2,"team":1,"training":[],"economy":{"buildings":[dock],"realms":[{},{"resources":goods}]}}
	var state:={"cities":[city],"ships":[],"ages":[1,1],"time":10.,"research":[{},{"known":["shipbuilding"]}],"explored":[{},{"3:3":true}],"armies":[]}
	var rural=preload("res://scripts/ai_rural.gd")
	var hungry:={"id":3,"team":1,"economy":{"realms":[{},{"pop":20,"resources":{"wood":75},"foodShortage":true}]}}
	check(rural.supply_landing(state,hungry),"Unstaffed landing connects food imports")
	hungry.economy.realms[1].resources.wood=50
	check(not rural.supply_landing(state,hungry),"Keep the timber reserve")
	var before:=goods.duplicate()
	check(not Ports.fit(city,dock,"hoist",1),"Office needed")
	check(Fleet.queue_ship(state,city,"dispatch","standard",cells,distances).has("error") and goods==before,"No ships from bare dock")
	check(Ports.upgrade(city,dock),"Office available")
	check(not Ports.fit(city,dock,"quay",1),"Stone quay locked")
	var rate:=Ports.rate(dock)
	check(Ports.fit(city,dock,"hoist",1) and Ports.rate(dock)>rate,"Porter hoist bonus")
	before=goods.duplicate()
	check(not Ports.fit(city,dock,"hoist",1) and goods==before,"No double spending")
	check(Ports.fit(city,dock,"slip",1),"Workshop")
	check(Ports.fit(city,dock,"quay",2),"Quay")
	var test_ship:={"c":3,"r":3,"team":1,"hp":60.,"maxHp":100.,"path":[]}
	Ports.repair(state,test_ship,10.)
	check(is_equal_approx(test_ship.hp,66.),"Crew and repair shed")
	dock.disabled=true
	check(Ports.landing(city).is_empty(),"Disabled landing")
	dock.disabled=false
	city.economy.buildings.append(yard)
	before=goods.duplicate()
	check(Fleet.queue_ship(state,city,"ram_galley","standard",cells,distances).has("error") and before==goods,"No premature galley")
	Navy.plan(state,1,cells,distances)
	check(city.training.size()==1 and city.training[0].kind=="dispatch","Scout is first vessel")
	if city.training.is_empty():quit(1);return
	check(Fleet.finish_ship(state,city,city.training.pop_front(),cells,distances),"Launch scout")
	Navy.plan(state,1,cells,distances)
	var boat:Dictionary=state.ships[0]
	check(not boat.path.is_empty(),"Independent survey")
	Fleet.advance_ship_movement(state,boat,cells,distances,2.2)
	check(boat.c==4,"Fast cutter movement")
	check(city.training.size()==1 and city.training[0].kind=="transport" and goods.fish<62.,"Transport supplied with fish")
	state.ages[1]=2
	state.research[1].known.append_array(["iron","navigation"])
	check(Fleet.queue_ship(state,city,"ram_galley","standard",cells,distances).has("queued"),"Galley unlocked")
	var loaded:Dictionary=JSON.parse_string(JSON.stringify(state))
	check(loaded.cities[0].economy.buildings[0].fittings.size()==3 and loaded.ships[0].kind=="dispatch","Roundtrip")
	check(Ports.fit(city,dock,"beacon",2),"Watch light")
	state.ships=[]
	Navy.Campaign.refresh_beacons(state)
	check(Navy.Campaign.visible_now(state,1,{"c":7,"r":2}),"Beacon sees approaching ship")
	dock.disabled=true
	Navy.Campaign.refresh_beacons(state)
	check(not Navy.Campaign.visible_now(state,1,{"c":7,"r":2}),"Disabled beacon loses sight")
	dock.disabled=false
	test_ship.hp=30.
	test_ship.c=10
	check(Navy.seek_repairs(state,test_ship,cells,distances) and test_ship.path.size()==7,"Damaged ship returns to staffed dock")
	var second:=dock.duplicate(true)
	second.x=15.
	second.erase("unloadId")
	city.economy.buildings.append(second)
	second.assigned=3
	second.fittings.erase("slip")
	check(Ports.landing(city)==second and Ports.landing(city,true)==dock,"Choose cargo and repair berths independently")
	second.assigned=dock.assigned
	var one:={"id":21,"goods":{"wood":5.}}
	var two:={"id":22,"goods":{"stone":5.}}
	var three:={"id":23,"goods":{"stone":6.}}
	state.shipments=[one,two,three]
	var stop:={"cityId":1,"c":3,"r":2}
	for cargo:Dictionary in state.shipments:
		var berth:=Ports.assign_berth(state,city,stop,cargo)
		Ports.allowance(state,cargo,stop,berth)
	check(one.portStage=="working" and two.portStage=="working" and three.portStage=="queue","Two simultaneous berths, third ship waits")
	check(one.assignedBerth!=two.assignedBerth and Ports.at(city,stop,two).x==15.,"Map uses correct berth")
	state.time+=3.
	check(Ports.allowance(state,two,stop,Ports.assign_berth(state,city,stop,two))>0.,"Independent handling clock")
	second.disabled=true
	check(Ports.assign_berth(state,city,stop,two).x==0. and not two.has("unloadAt"),"Reassign destroyed berth without extra allowance")
	second.disabled=false
	city.economy.buildings.reverse()
	check(Ports.assign_berth(state,city,stop,two).x==0.,"Reopened berth cannot steal a reassigned shipment")
	city.economy.buildings.reverse()
	city.economy.buildings.erase(second)
	Ports.release(one,dock)
	var beach:=Bank.new()
	root.add_child(beach)
	var port:=View.new()
	port.update(beach,city,13.,2)
	var boom:Node3D=beach.get_node("HarborOffice/Quayside/Hoist")
	check(boom!=null and not boom.get_node("Sling").visible,"Idle sling")
	for age in [1,2]:
		for kind:String in Fleet.SHIPS.data:
			if kind=="ram_galley" and age==1:continue
			var root_marker:=Node3D.new()
			Marker.add_ship(root_marker,kind,0,age,true)
			Marker.animate_ship(root_marker,{"id":2,"path":[{}]},.5)
			check(root_marker.get_node("FleetHull/Body").mesh.get_surface_count()==1 and root_marker.get_node("FleetHull/Wake").visible,"Baked rig "+kind)
			root_marker.free()
	beach.free()
	print("MARITIME checks=",checks," failed=",fails)
	quit(1 if fails else 0)
