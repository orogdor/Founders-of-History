extends SceneTree
## A builder who loses the assignment with a loaded cart keeps it briefly,
## then unloads at the hall and goes idle. No reserved material disappears.
const District=preload("res://scripts/district_builders.gd")
const Nav=preload("res://scripts/local_navigation.gd")
func _initialize()->void:
	var hall:={"type":"hall","x":0.,"z":0.,"hp":200.,"ready":true}
	var house:={"type":"house","x":-14.,"z":-14.,"hp":100.,"ready":false,"materialsRemaining":500.,"progress":0.}
	var agent:=func(x:float,z:float,load_size:float,job:Variant):return {"team":0,"kind":"builder","workerKey":"builder:1:%s"%x,"x":x,"z":z,"c":1,"r":1,"job":job,"materialJob":job,"materialLoad":load_size,"carried":load_size,"visible":true}
	var worker:Dictionary=agent.call(4.,8.,0.,null)
	var surplus:Dictionary=agent.call(18.,18.,24.,"1:1:1")
	var town:={"id":1,"c":1,"r":1,"team":0,"districts":{},"buildersAssigned":1.,"builderAgents":[worker,surplus],"world":{"resources":[],"revision":0,"workers":{}},"economy":{"time":0.,"buildings":[hall,house],"realms":[{"resources":{},"log":[]}]}}
	var state:={"time":60.,"ages":[0],"research":[{"known":[]}],"cities":[town]}
	var nav:=Nav.new(-30,-30,61,61,func(_x,_z):return true)
	nav.rebuild([hall,house],[])
	var step:=func(seconds:float):
		for i in roundi(seconds*2.):
			state.time+=.5
			District.tick(state,town,.5,func(_tile):return town,func(_ctx,_worker):return nav,func(_a,b,_team):return [b])
	step.call(20.)
	assert(surplus.materialLoad==24. and is_equal_approx(surplus.x,18.))
	town.buildersAssigned=2.;step.call(1.)
	assert(not surplus.has("laidOffWait") and surplus.materialLoad==24.)
	town.buildersAssigned=1.;step.call(70.)
	assert(surplus.materialLoad==0. and surplus.carried==0. and not surplus.has("laidOffWait"))
	assert(Vector2(surplus.x,surplus.z).length()<14.)
	print("SURPLUS_BUILDER_LOAD_OK remaining ",house.materialsRemaining," ",surplus.status)
	quit()
