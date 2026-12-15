extends SceneTree

const District=preload("res://scripts/district_builders.gd")
const Nav=preload("res://scripts/local_navigation.gd")

func _initialize()->void:
	var hall:={"type":"hall","x":0.,"z":0.,"hp":200.,"ready":true}
	var carrier:={"team":1,"x":15.,"z":6.,"c":1,"r":1,"job":"2:1:1","materialJob":"2:1:1","materialLoad":24.,"carried":24.,"status":"Waiting for a way through"}
	var town:={"id":1,"c":1,"r":1,"team":1,"builderAgents":[carrier],"economy":{"buildings":[hall]}}
	var other:={"c":2,"r":1}
	var remote:={"ctx":other,"index":1,"building":{"materialsRemaining":25.}}
	var local:={"ctx":town,"index":2,"building":{"materialsRemaining":6.}}
	var jobs:=[remote,local]
	assert(District.defer_blocked(town,jobs,0.,5.).size()==2)
	assert(District.defer_blocked(town,jobs,7.,7.)==[local])
	assert(carrier.recallLoad and carrier.carried==24.)
	var nav:=Nav.new(-22,-22,45,45,func(_x,_z):return true)
	nav.rebuild([hall],[])
	District.return_load({},town,hall,carrier,1.,Callable(),func(_city,_w):return nav,Callable())
	assert(carrier.x<15. and carrier.carried==24.)
	District.return_load({},town,hall,carrier,10.,Callable(),func(_city,_w):return nav,Callable())
	assert(carrier.carried==0. and not carrier.has("recallLoad") and carrier.job==null)
	assert(remote.building.materialsRemaining==25. and local.building.materialsRemaining==6.)
	assert(District.defer_blocked(town,jobs,30.,1.)==[local])
	assert(District.defer_blocked(town,jobs,308.,1.).size()==2)
	var flooded:=func(a,b):return (a.c<2)!=(b.c<2)
	var path:=func(_a,b,_team):return [b]
	carrier.job="2:1:1";carrier.materialJob=carrier.job;carrier.materialLoad=24.;carrier.carried=24.
	assert(District.schedule(town,[remote],[carrier],1,flooded,path)==[-1] and not carrier.has("recallLoad"))
	assert(District.schedule(town,jobs,[carrier],1,flooded,path)==[-1] and carrier.recallLoad and carrier.carried==24.)
	District.return_load({},town,hall,carrier,10.,Callable(),func(_city,_w):return nav,Callable())
	assert(District.schedule(town,jobs,[carrier],1,flooded,path)==[1] and remote.building.materialsRemaining==25.)
	carrier.c=2;carrier.job="2:1:1";carrier.materialJob=carrier.job;carrier.materialLoad=24.
	assert(District.schedule(town,jobs,[carrier],1,flooded,path)==[0] and not carrier.has("recallLoad"))
	carrier.c=1;carrier.status="Waiting for a way through";carrier.carried=24.
	assert(District.defer_blocked(town,[remote],500.,12.).is_empty())
	assert(carrier.recallLoad and carrier.carried==24. and remote.building.materialsRemaining==25.)
	District.return_load({},town,hall,carrier,10.,Callable(),func(_city,_w):return nav,Callable())
	assert(carrier.carried==0. and not carrier.has("recallLoad"))
	assert(District.defer_blocked(town,[remote],799.,1.).is_empty())
	assert(District.defer_blocked(town,[remote],800.,1.)==[remote])
	assert(not remote.building.has("deliveryRetryAfter"))
	print("DISTRICT_DELIVERY_RETRY_OK")
	quit()
