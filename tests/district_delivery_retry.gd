extends SceneTree

const District=preload("res://scripts/district_builders.gd")
const Nav=preload("res://scripts/local_navigation.gd")

func _initialize()->void:
	var hall:={"type":"hall","x":0.,"z":0.,"hp":200.,"ready":true}
	var carrier:={"team":1,"x":15.,"z":6.,"c":1,"r":1,"job":"2:1:1","materialJob":"2:1:1","materialLoad":24.,"carried":24.,"status":"Ootab läbipääsu"}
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
	print("DISTRICT_DELIVERY_RETRY_OK")
	quit()
