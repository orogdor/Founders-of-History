extends SceneTree

const Sites=preload("res://scripts/coastal_placement.gd")
const Deck=preload("res://scripts/shore_dock.gd")
const Collision=preload("res://scripts/house_collision.gd")
const Landmarks=preload("res://scripts/world_nature_meshes.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Rules=preload("res://scripts/city_build_rules.gd")

func _initialize() -> void:
	var beach:=func(x,_z):return clampf(x*0.06,-1,1)
	var ocean:=func(x,_z):return x<0
	var no_river:=func(_x,_z):return {"distance":INF,"width":0.0}
	var level:=func(_x,_z):return 1.0
	for type in ["fisher","harbor"]:
		var site:=Sites.inland(type,Vector2(24,0),beach,level,ocean,no_river,0.0)
		assert(site.get("p",{}).get("x")==24.0 and site.inlandCoast)
		for x in [-5,2,60]:
			assert(Sites.inland(type,Vector2(x,0),beach,level,ocean,no_river,0).has("error"))
	var river:=func(x,_z):return {"distance":absf(x/4.5),"width":3.0}
	var no_sea:=func(_x,_z):return false
	assert(Sites.inland("fisher",Vector2(35,0),level,level,no_sea,river,0).has("p"))
	assert(Sites.inland("harbor",Vector2(35,0),level,level,no_sea,river,0).has("error"))
	assert(Sites.river("dock",Vector2(14,0),level,level,river).has("landEntry"))
	assert(Sites.river("dock",Vector2.ZERO,level,level,river).has("error"))
	assert(Sites.sea("dock",Vector2(24,0),beach,level,ocean).has("error"))
	var snap:=Sites.sea("dock",Vector2(2,0),beach,level,ocean)
	assert(absf(snap.p.x)<0.01 and snap.landEntry.x>6.0)
	assert(Sites.sea("dock",Vector2(2,0),beach,func(_x,_z):return 0.0,ocean).has("landEntry"),
		"A visible dry bank remains usable when the coarse height map has it underwater")
	var state:={"buildings":[{"type":"hall","ready":true,"hp":100,"x":24.0,"z":0.0,"team":0}],"realms":[{"resources":{"wood":50},"log":[]}],"time":0}
	var research_state:={"research":[{"known":[]}],"ages":[0]}
	var city:={"team":0,"economy":state}
	assert(Rules.urban_rule(research_state,city,{"mountain":false},"dock",true)=="Research: "+Rules.Research.DATA.data.techs.fishing.name)
	research_state.research[0].known.append("fishing")
	assert(Rules.urban_rule(research_state,city,{"mountain":false},"dock",true).is_empty())
	var built:=Economy.place_building(state,0,"dock",Vector2.ZERO,func(_x,_z,_team):return true,Callable(),true)
	assert(built.has("building") and state.realms[0].resources.wood==32)
	var dock: Dictionary=JSON.parse_string(JSON.stringify(built.building))
	dock.merge(snap);dock.ready=true
	assert(Collision.pier_surface(null,dock,0,-5,0)==Deck.DECK_HEIGHT)
	assert(Collision.pier_surface(null,dock,0,-5,3)==null)
	assert(Deck.mesh().get_aabb().size.z>=12)
	for kind in ["reeds","pool","outcrop","cascade"]:
		assert(Landmarks.make(kind).get_surface_count()==(2 if kind=="cascade" else 1))
	print("COASTAL_BUILDINGS_OK")
	quit()
