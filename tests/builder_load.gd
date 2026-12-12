extends SceneTree
const Builder=preload("res://scripts/builder_sim.gd")
const Navigation=preload("res://scripts/local_navigation.gd")

func _initialize():
 var nav=Navigation.new(-5,-5,11,11,func(_x,_z):return true)
 var city={"c":0,"r":0,"team":0,"economy":{"buildings":[]}}
 var worker={"x":0,"z":0,"materialJob":"previous","materialLoad":24.0,"carried":24.0}
 var job={"type":"house","x":0,"z":0,"materialsRemaining":20.0}
 Builder.tick_worker({},city,worker,job,0,{},nav,0.1,1.0)
 assert(float(worker.materialLoad)==0.0 and float(worker.carried)==0.0,"Switching jobs must clear both load fields")
 # A 25-unit order in an older save could occupy every cart in town.
 var far:={"c":0,"r":16}
 var remote:={"type":"fisher","materialsRemaining":25.}
 var nearby:={"type":"cellar","materialsRemaining":56.}
 var jobs:=[{"ctx":far,"index":1,"building":remote},{"ctx":city,"index":2,"building":nearby}]
 var crew:=[]
 for i in 9:
  crew.append({"job":"0:16:1","materialJob":"0:16:1","materialLoad":24.,"carried":24.})
 var pending:=Builder.unladen_materials(city,jobs,crew,9)
 assert(pending["0:16:1"]==0. and pending["0:0:2"]==56.)
 assert(crew[0].materialLoad==24. and crew[1].materialLoad==1. and crew[1].carried==1.)
 assert(crew.slice(2).all(func(w):return w.materialLoad==0. and w.carried==0.))
 var assignments:=Builder.assign_sites(city,jobs,crew,9)
 assert(assignments.count(1)>=3,"A local job receives builders while the distant delivery travels")
 for i in 9:
  if assignments[i]==1 and pending["0:0:2"]>0.:
   crew[i].materialJob=crew[i].job
   Builder.load_cart(crew[i],crew[i].job,pending)
 assert(pending["0:0:2"]==0. and remote.materialsRemaining==25. and nearby.materialsRemaining==56.)
 assert(crew.reduce(func(total,w):return total+w.carried,0.)==81.,"Only the reserved quantity is in transit")
 var rest:=Builder.unladen_materials(city,jobs,crew,9)
 assert(rest==pending,"A second tick cannot dispatch a duplicate cart")
 print("BUILDER_LOAD_OK")
 quit()
