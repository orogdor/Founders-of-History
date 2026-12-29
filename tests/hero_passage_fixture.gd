extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Naval=preload("res://scripts/naval_rules.gd")
const Journey=preload("res://scripts/player_journey.gd")

static func point(c:int,r:int=2)->Dictionary:
	return {"c":c,"r":r}

static func port(id:int,c:int,name:String)->Dictionary:
	var dock:={"type":"dock","hp":200.,"ready":true,"x":4.,"z":1.}
	var town:=point(c)
	town.merge({"id":id,"name":name,"team":0,"economy":{"buildings":[dock],"realms":[{"resources":{"gold":20.}},{"resources":{"gold":0.}}]}})
	return town

static func ship(id:int=7,c:int=3)->Dictionary:
	var vessel:=point(c)
	vessel.merge({"id":id,"team":0,"kind":"transport","hp":360.,"clock":0.,"cool":0.,"cargo":null,"path":[]})
	return vessel

static func make()->Dictionary:
	Grid.set_size(Vector2i(10,5))
	var grid:=[]
	for r in Grid.ROWS:
		for c in Grid.COLS:
			grid.append({"c":c,"r":r,"land":c<3 or c>=7,"mountain":false})
	var state:=Campaign.create_game(41,[point(1),point(8)])
	for team in 2:
		state.ages[team]=2
		state.research[team].known=["shipbuilding","navigation"]
	state.cities=[port(1,2,"Aster"),port(2,7,"Birch")]
	state.ships=[ship()]
	var p:=Journey.enter(state)
	p.location=point(1)
	p.gold=20
	p.calling="traveller"
	Campaign.reveal(state,0,1,2)
	var finder:=func(a:Dictionary,b:Dictionary,_team:int)->Variant:
		return Grid.find_path(grid,Vector2i(a.c,a.r),Vector2i(b.c,b.r))
	return {"state":state,"grid":grid,"distances":Naval.sea_distances(grid),"pathfinder":finder,"goal":point(8)}
