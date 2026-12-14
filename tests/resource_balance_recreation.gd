extends SceneTree
const Gather=preload("res://scripts/gather_rules.gd")
const Production=preload("res://scripts/lumber_production.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func tree(id:int,x:float,z:float)->Dictionary:
	return {"id":id,"kind":"tree","amount":30.,"x":x,"z":z}
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var nav:=Nav.new(-10,-50,125,101,func(_x,z):return not (z>=5 and z<=15))
	var worker:={"x":0.,"z":0.}
	var site:={"x":0.,"z":0.}
	var data:Array=[]
	# Default radius has 20 candidates, every one across an impassable strip.
	for i in 20:data.append(tree(i+1, 4.+float(i)*.45,22.))
	for i in 4096:data.append({"id":100+i,"kind":"stone","amount":30.,"x":3.,"z":0.})
	var viable:=tree(5000,68.,0.)
	data.append(viable)
	var near:=true
	var slices:=0
	while near and slices<50:
		var step:=Gather.seek_timber(data,worker,site,0.,nav,{})
		if step.done:
			check(step.index<0,"Nearby but disconnected trees are not eligible")
			near=false
		else:
			check(worker.timberSearchV140.cursor<=(slices+1)*Gather.TIMBER_SCAN_LIMIT,"Scan has a fixed item limit per call")
		slices+=1
	check(not near and slices>3,"Large lists are visited over multiple calls")
	worker.timberSearchExpandedV140=true
	var wide:Dictionary={}
	for i in 50:
		wide=Gather.seek_timber(data,worker,site,0.,nav,{})
		if wide.done:break
	check(wide.done and wide.index==data.size()-1,"An accessible distant tree wins beyond the old candidate prefix")
	if wide.index>=0:check(nav.route(worker,wide.goal)!=null,"Far choice can actually be reached by the normal walking route")
	var building:={"x":0.,"z":0.,"team":0,"type":"lumber","workerKey":"basic:wood"}
	var world:={"resources":[viable],"workers":{"basic:wood":{"x":0.,"z":0.,"phase":"seek"}}}
	var economy:={"time":0.,"buildings":[]}
	var recipe:={"rate":8.,"cycle":6.}
	Gather.gather_tree(economy,world,building,4.,nav,1.,4.,recipe)
	check(world.workers["basic:wood"].timberSearchExpandedV140,"A temporary camp-building dictionary remembers the wider search on its worker")
	building={"x":0.,"z":0.,"team":0,"type":"lumber","workerKey":"basic:wood"}
	Gather.gather_tree(economy,world,building,4.,nav,1.,4.,recipe)
	check(world.workers["basic:wood"].resourceId==viable.id,"Recreated camp building acquires the distant tree")
	var delivered:=0.
	for i in 100:delivered+=Gather.gather_tree(economy,world,building,1.,nav,1.,1.,recipe)
	check(delivered>0. and float(viable.amount)<30.,"Timber comes from a finite tree and is carried back")
	var reserve:=tree(5001,15.,0.);reserve.matureAt=30.
	var cleared:=tree(5002,10.,0.);cleared.cleared=true
	var claimed:=tree(5003,5.,0.)
	var eligible:=Gather.seek_timber([reserve,cleared,claimed],{"x":0.,"z":0.},site,4.,nav,{5003:true})
	check(eligible.done and eligible.index==-1,"Immature, cleared and already claimed trees remain unavailable")
	check(Production.WOOD_WORK_FACTOR>1. and Production.STONE_WORK_FACTOR<1. and Production.PRIMARY_FOOD_WORK_FACTOR>1.,"Production tuning retains intended direction")
	print("RESOURCE_BALANCE_RECREATION ",checks," checks, ",failures," failures")
	quit(1 if failures>0 else 0)
