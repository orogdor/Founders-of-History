extends SceneTree
# Unbuilt drafts must never change stored traffic. A real road only disappears
# under a committed obstruction or when it actually wears away.
const Nav=preload("res://scripts/local_navigation.gd")
const Trees=preload("res://scripts/forestry.gd")
const Lumber=preload("res://scripts/lumber_production.gd")
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)
func _initialize()->void:
	var nav:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	var world:={"resources":[]}
	nav.bind_world(world)
	var hall:={"type":"hall","x":-30.,"z":0.,"team":0,"hp":100.,"ready":true}
	nav.rebuild([hall],[])
	nav.record_traffic({"x":-20.,"z":0.},{"x":20.,"z":0.},25.)
	var stored:=world.duplicate(true)
	var candidate:={"type":"house","x":0.,"z":0.,"team":0,"hp":100.,"ready":false,"houseDesignV354":{"denseRow":true}}
	check(nav.preserves_access(candidate,[hall],{},[]),"A free survey should be valid")
	check(world==stored,"A valid survey erased roads without building anything")
	check(not nav.preserves_access(candidate,[hall],{"worker":{"x":0.,"z":0.,"carried":1}},[]),"A worker in the way blocks placement")
	check(world==stored,"A rejected survey erased roads")
	var probe:=nav.clone_for_agent()
	var well:={"type":"well","x":12.,"z":0.,"team":0,"hp":100.,"ready":false}
	probe.rebuild([hall,well],[])
	check(not probe.is_open(12.,0.) and nav.is_open(12.,0.),"Preview masks are independent")
	check(world==stored,"A speculative civic layout changed road data")
	probe.clone_for_agent().rebuild([hall,candidate],[])
	check(world==stored,"A nested mask clone lost traffic")
	var loaded:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	loaded.bind_world(JSON.parse_string(JSON.stringify(world)))
	loaded.rebuild([hall],[])
	check(loaded.heat.size()==41 and loaded.heat_last.size()==41,"Saved traffic and dates survive a reload")
	var before:=nav.road_strength(nav.index(-14.,0.))
	var person:=nav.clone_for_agent()
	person.record_traffic({"x":-16.,"z":0.},{"x":-12.,"z":0.},1.)
	check(nav.road_strength(nav.index(-14.,0.))>before,"Real walking still contributes traffic")
	nav.rebuild([hall,well],[])
	check(not nav.is_open(12.,0.) and nav.road_strength(nav.index(12.,0.))==0.,"A real building still buries traffic")
	check(nav.road_strength(nav.index(0.,0.))>4.,"Unrelated streets stay visible")
	nav.trail_time=99999.
	check(nav.road_strength(nav.index(0.,0.))==0.,"Disused footpaths are still allowed to fade")
	var trees:={"resources":[{"id":42,"kind":"tree","x":0.,"z":1.,"amount":0.,"removed":true},{"id":43,"kind":"tree","x":6.,"z":7.,"amount":24.,"removed":false}]}
	var lane:=Nav.new(-50,-45,101,91,func(_x,_z):return true)
	lane.bind_world(trees)
	lane.rebuild([],trees.resources)
	lane.record_traffic({"x":-20.,"z":0.},{"x":20.,"z":0.},25.)
	lane.trail_time=720.
	var sapling:Dictionary=trees.resources[0]
	check(Trees.blocks_trail(sapling,lane) and not Trees.blocks_trail({"x":0.,"z":2.},lane),"Protect only the tree's actual collision footprint")
	check(Trees.natural_regrowth({"time":720.},trees,30.,[],lane)==0 and sapling.removed,"Natural growth cannot erase a used road")
	sapling.respawnAt=600.
	Lumber.tick_resources({"time":720.},trees,[],720.,1.,lane)
	check(sapling.removed,"A legacy regrowth timer cannot erase a used road")
	check(not Trees.valid(sapling,{"buildings":[]},trees,{}, {},lane),"A forester cannot close the same path")
	lane.trail_time=99999.
	check(Trees.natural_regrowth({"time":720.},trees,30.,[],lane)==1 and not sapling.removed,"Identical growth resumes once traffic actually decays")
	print("STREET_INTEGRITY ",checks-failures,"/",checks)
	quit(1 if failures>0 else 0)
