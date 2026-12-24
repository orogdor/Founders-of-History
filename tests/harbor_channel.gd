extends SceneTree

const Growth=preload("res://scripts/harbor_growth.gd")
const Ports=preload("res://scripts/port_operations.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const Models=preload("res://scripts/merchant_models.gd")
const Works=preload("res://scripts/quay_works.gd")
const Gear=preload("res://scripts/port_gear.gd")
var samples:=0
var checks:=0
var failed:=0
var dry:=false
var game:={"terrainRevision":0}
var tiles:={}
var grid:=[]

func detail_visual_for(c:int,r:int)->PackedVector4Array:
	tiles[Vector2i(c,r)]=true
	samples+=1
	var field:=PackedVector4Array()
	field.resize(289)
	field.fill(Vector4(0.,0.,1. if dry else -.32,0.))
	return field

func check(ok:bool,what:String)->void:
	checks+=1
	if ok:return
	failed+=1
	printerr("FAIL ",what)

func ship(id:int,stop:Dictionary)->Dictionary:
	return {"id":id,"team":0,"goods":{"fish":8.},"leg":0,"legs":[{"mode":"sea","stop":stop}]}

func _initialize()->void:
	var dock:={"x":0.,"z":0.,"type":"dock","shoreAngle":0.,"harborOffice":true,"assigned":2,"ready":true,"hp":350,"cargoYard":true}
	var stock:={"wood":120.,"plank":40.,"stone":100.}
	var city:={"id":1,"c":4,"r":5,"team":0,"economy":{"realms":[{"resources":stock,"pop":190}],"buildings":[dock]}}
	var stop:={"cityId":1,"c":4,"r":5,"port":true}
	var group:Array=city.economy.buildings
	Channel.refresh(self,city,group)
	check(dock.has("approach") and dock.approach.drift==0.,"straight open sea")
	var count:=samples
	Channel.refresh(self,city,group)
	check(samples==count,"cache survives repeated survey")
	dock.z=-91.
	Channel.refresh(self,city,group)
	check(tiles.has(Vector2i(4,4)),"sample across tile boundary")
	grid.resize(Channel.Grid.COLS*Channel.Grid.ROWS)
	grid.fill({"land":false})
	check(Channel.mole_fits(self,city,dock,1),"arm may cross the tile seam into the sea")
	grid[4*Channel.Grid.COLS+4]={"land":true}
	check(not Channel.mole_fits(self,city,dock,1),"no construction on neighboring land")
	dock.z=0.
	var other:=dock.duplicate(true)
	other.z=-31.
	group.append(other)
	Channel.refresh(self,city,group)
	check(absf(dock.approach.drift)>4.,"pilot turns around second landing")
	group.pop_back()
	dry=true
	game.terrainRevision+=1
	Channel.refresh(self,city,group)
	check(not dock.has("approach") and not Growth.start(city,dock,"channel"),"do not sell a channel on dry ground")
	dry=false
	dock.riverBankV276=true
	check(Channel.route(self,city,dock,group).is_empty(),"rivers keep own course")
	dock.erase("riverBankV276")
	dock.moleSide=1
	Channel.refresh(self,city,group)
	check(dock.has("approach") and not Growth.start(city,dock,"basin"),"require a marked lane first")
	check(Growth.start(city,dock,"channel") and stock.plank==37. and stock.wood==114.,"charge for pilot markers")
	check(not Growth.start(city,dock,"channel"),"no duplicate orders")
	Growth.advance(dock,49.,{})
	check(not dock.has("marked"),"markers take time")
	Growth.advance(dock,1.,{})
	check(dock.marked and not dock.has("portJob") and Ports.mooring_seconds(dock)==1.2,"finished markers")
	var stamp:=Works.district_key(dock)
	dock.silt=.52
	dock.channelDepth=2.45
	check(Growth.start(city,dock,"basin"),"order basin")
	Growth.advance(dock,120.,{})
	check(dock.basin and is_equal_approx(Ports.depth(dock),3.25) and is_zero_approx(dock.silt),"dredge and deepen")
	check(Works.district_key(dock)!=stamp and not Growth.start(city,dock,"basin"),"refresh visual only once")
	var old:=dock.duplicate(true)
	old.erase("basin")
	old.erase("marked")
	check(Ports.mooring_seconds(old)>Ports.mooring_seconds(dock),"faster approach")
	for age in range(1,7):
		var gear:=Gear.new(age,3)
		var root_3d:=Node3D.new()
		gear.district(root_3d,dock)
		gear.kit.install(root_3d,"Works")
		check(root_3d.get_child_count()>0 and root_3d.get_child_count()<=16,"bounded draw groups, era %s"%age)
		print("DISTRICT era=",age," batches=",root_3d.get_child_count())
		root_3d.free()
	var cargo:=ship(100,stop)
	var state:={"cities":[city],"shipments":[cargo],"time":540.,"ages":[6]}
	dock.tide=Channel.tide(state.time)
	dock.silt=1.05
	var draft:=Ports.draft(6)
	check(is_equal_approx(Channel.wait_seconds(dock,draft,state.time),180.),"time to rising tide")
	check(Ports.assign_berth(state,city,stop,cargo).is_empty(),"no low-water entry")
	check(is_zero_approx(Ports.allowance(state,cargo,stop,{})) and cargo.shallowWait and cargo.holdingFor==Ports.port_key(stop),"offshore wait")
	check(not dock.has("unloadId") and not cargo.has("unloadAt"),"waiting for tide holds neither crane nor progress")
	var river:=dock.duplicate()
	river.riverBankV276=true
	check(Channel.high_water(river)==Channel.water_depth(river),"no tide on river")
	dock.silt=2.
	check(Channel.wait_seconds(dock,draft,state.time)<0.,"dredging required even at high tide")
	dock.silt=1.05
	state.time=900.
	dock.tide=Channel.tide(state.time)
	check(Ports.assign_berth(state,city,stop,cargo)==dock and not cargo.has("shallowWait"),"enter after tide rises")
	check(Ports.allowance(state,cargo,stop,dock)==0. and not cargo.has("holdingFor"),"no credit while waiting")
	state.time+=.5
	check(Ports.allowance(state,cargo,stop,dock)==0.,"mooring before unloading")
	dock.tide=-.22
	state.time+=1.1
	check(Ports.assign_berth(state,city,stop,cargo)==dock and is_equal_approx(Ports.allowance(state,cargo,stop,dock),Ports.rate(dock)),"finish in falling water with exact rate")
	Ports.release(cargo,dock)
	check(not cargo.has("mooredAt") and cargo.lastPier==Ports.berth_id(dock),"depart from actual berth")
	dock.silt=0.
	other=dock.duplicate(true)
	other.x=23.
	group.append(other)
	var a:=ship(1,stop)
	var b:=ship(2,stop)
	var c:=ship(3,stop)
	var d:=ship(4,stop)
	state.shipments=[a,b,c,d]
	for load:Dictionary in state.shipments:
		Ports.allowance(state,load,stop,Ports.assign_berth(state,city,stop,load))
	check(c.portStage=="queue" and d.portStage=="queue","independent queues")
	var center:=Vector2i(4,5)
	var p:=Models.berth(state,c,center,2,0)
	var q:=Models.berth(state,d,center,2,0)
	check(p.point.y< -32. and q.point.distance_to(p.point)>=10.,"safe waiting rows")
	Ports.release(b,other)
	check(Ports.assign_berth(state,city,stop,c)==dock,"no stealing a reserved berth")
	Ports.release(d,other)
	state.shipments.erase(d)
	state.time+=7.
	check(Ports.assign_berth(state,city,stop,c)==other,"oldest redirects to idle berth")
	check(Ports.allowance(state,c,stop,other)==0. and other.waitTotal==7. and other.waitCalls==1,"queue stats and no duplicate unload")
	other.unloadUntil=0.
	Ports.expire(state,other)
	check(other.unloadId==c.id,"a working ship outlives its animation timer")
	var departure:=Models.berth(state,c,center,2,0)
	Ports.release(c,other)
	c.leg=1
	var start:=Models.berth(state,c,center,2,0)
	check(start.point==departure.point and start.point.x==other.x,"departure does not jump to default pier")
	for ratio in [0.,.05,.1,.2,.3,.6,.8,1.]:
		var inbound:=start.duplicate()
		var outbound:=start.duplicate()
		var sea:=Vector2(-13.,-195.)
		Models.approach(inbound,sea,1.-ratio,false)
		Models.approach(outbound,sea,ratio,true)
		check(inbound.point.is_equal_approx(outbound.point),"same channel forward and reverse")
		check(not Channel.blocked(inbound.point,other,1.),"clear of mole and pier")
		if ratio==1.:check(inbound.point.is_equal_approx(sea),"connect to world route")
	# Verify a sampled waterline envelope, not only the pivot at midships.
	# Long vessels reverse through the entrance before swinging out.
	for era in range(1,7):
		for leaving:bool in [false,true]:
			var template:=Models.berth(state,c,center,era,0)
			var clear:=true
			var span:float=Models.SHIP_LENGTH[era]
			for frame in 201:
				var pos:=template.duplicate()
				var ratio:=frame/200.
				Models.approach(pos,Vector2(-55.,-195.),ratio if leaving else 1.-ratio,leaving)
				for k in range(-10,11):
					var u:=float(k)/10.
					var beam:=span*.133*sqrt(1.-u*u)
					for side in [-1,0,1]:
						var edge:Vector2=pos.point+Vector2(beam*side,span*u*.5).rotated(-float(pos.heading))
						if Channel.blocked(edge,other,.06):clear=false
			check(clear,"hull clear of quay and mole, era %s leaving %s"%[era,leaving])
			if era>=5:check(template.bowTo,"long hull uses end-on berth")
	dock.unloadUntil=0.
	state.shipments.erase(a)
	Ports.expire(state,dock)
	check(not dock.has("unloadId"),"a destroyed vessel frees its pier")
	print("HARBOR_CHANNEL checks=",checks," failed=",failed)
	quit(1 if failed>0 else 0)
