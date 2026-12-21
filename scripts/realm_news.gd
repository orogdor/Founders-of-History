extends RefCounted
## Traders and fishermen carry word of distant towns. Without it, realms on
## separate shores could play for hours without learning of each other.
const FIRST_NEWS:=3600.
const NEWS_EVERY:=240.
const FIRST_RANGE:=50.

# News travels one tile farther with every minute of the game.
static func reach(now:float)->float:
	return FIRST_RANGE+maxf(0.,now-FIRST_NEWS)/60.

static func distance(a:Dictionary,b:Dictionary)->int:
	return absi(int(a.c)-int(b.c))+absi(int(a.r)-int(b.r))

static func tick(state:Dictionary,team:int)->Dictionary:
	var now:=float(state.get("time",0))
	if team<=0 or now<FIRST_NEWS:return {}
	if not state.has("realmNewsAt"):state.realmNewsAt={}
	var key:=str(team)
	if now-float(state.realmNewsAt.get(key,0))<NEWS_EVERY:return {}
	state.realmNewsAt[key]=now
	var explored:Dictionary=state.explored[team]
	# A realm nobody has heard of is the greater news, however far away.
	var known:={}
	for town:Dictionary in state.cities:
		if explored.has("%d:%d"%[town.c,town.r]):known[int(town.team)]=true
	var best:={}
	var span:=reach(now)
	var least:=INF
	for home:Dictionary in state.cities:
		if int(home.team)!=team:continue
		for town:Dictionary in state.cities:
			if int(town.team)==team or explored.has("%d:%d"%[town.c,town.r]):continue
			var d:=distance(home,town)
			var score:=d+(1000 if known.has(int(town.team)) else 0)
			if d>span or score>=least:continue
			least=score
			best=town
	# Only the town itself becomes known, not the country around it.
	if not best.is_empty():explored["%d:%d"%[best.c,best.r]]=1
	return best
