extends SceneTree
const Projects=preload("res://scripts/neighbourhood_projects.gd")
const Streets=preload("res://scripts/town_streets.gd")
const Landmarks=preload("res://scripts/neighbourhood_landmarks.gd")
var failed:=0

func expect(condition: bool,label: String) -> void:
	print("OK " if condition else "FAIL ",label)
	if not condition: failed+=1

func site(type: String,x: float,z: float,ready:=true) -> Dictionary:
	return {"type":type,"x":x,"z":z,"ready":ready,"hp":100}

func _initialize() -> void:
	var market:=site("market",0,0)
	var store:=site("warehouse",17,0)
	var home:=site("house",0,36)
	var other:=site("house",0,62)
	var buildings:=[market,store,home,other]
	var sites:=Projects.survey(buildings)
	expect(Projects.progress("homes",Projects.survey([home])).ready==1,"One house cannot be both neighbours")
	expect(Projects.progress("homes",sites).complete,"Two houses exactly 26 metres apart count")
	expect(Projects.progress("market",sites).complete,"Market at the 36 metre boundary")
	home.ready=false
	var pending:=Projects.progress("market",sites)
	expect(pending.ready==2 and pending.queued==1 and not pending.complete,"Unfinished neighbour has its own state")
	expect(Projects.next_row(pending)==-1,"Do not request a second house already under construction")
	home.z=36.1
	expect(Projects.next_row(Projects.progress("market",sites))==2,"Outside the boundary does not complete the square")
	expect(Projects.placement_hint("market","house",Vector2(0,24),sites).ends_with("3/3"),"Preview can close the square")
	expect(Projects.placement_hint("market","house",Vector2(90,90),sites).ends_with("2/3"),"A distant preview cannot complete it")
	expect(sites.house.size()==2 and Projects.placement_hint("market","woodgate",Vector2.ZERO,sites).is_empty(),"Preview is read-only and ignores unrelated types")
	store.hp=0
	other.virtual=true
	expect(not Projects.survey(buildings).has("warehouse") and Projects.survey(buildings).house.size()==1,"No ruins or virtual sites count")
	var housing_blocks:=Projects.completed_groups(Projects.survey([site("house",0,0),site("house",10,0),site("house",50,0),site("house",60,0)]))
	expect(housing_blocks.size()==2,"Separate residential streets each receive a meeting place")
	var second:=site("market",60,0)
	var smith:=site("smith",59,9)
	var saw:=site("saw",45,0)
	var warehouse:=site("warehouse",52,0)
	var new_sites:=[market,second,site("house",72,0),warehouse,smith,saw]
	var mixed:=Projects.survey(new_sites)
	expect(is_same(Projects.progress("market",mixed).anchor,second),"Choose the market with the completed square")
	expect(Projects.progress("craft",mixed).complete,"Crafts share a working yard")
	expect(Streets.connections(new_sites).any(func(link):return link.get("neighbourhood",false)),"Completed cluster increases usage on actual street links")
	var unfinished:=[second,warehouse]
	var targets:=Projects.nearby_projects("house",unfinished)
	expect(not targets.is_empty() and Projects.plot_preference(Vector2(60,19),targets)>Projects.plot_preference(Vector2(-60,-80),targets),"AI prefers a fitting plot near the unfinished square")
	for id: String in Projects.PLANS:
		var versions:=Landmarks.model(id,1)
		expect(versions[0]!=null and versions[0].get_surface_count()>0,"Mesh for "+id)
	print("NEIGHBOURHOODS failures=",failed)
	quit(int(failed>0))
