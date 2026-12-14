extends RefCounted
## Plan against a projected queue. Planning never advances the simulation.
const Rules=preload("res://scripts/research_rules.gd")
const DATA=Rules.DATA

static func projected(r:Dictionary)->Array:
	var planned:Array=r.known.duplicate()
	if r.get("active")!=null:planned.append(r.active)
	planned.append_array(r.get("queue",[]))
	return planned

static func parents(id:String)->Array:
	var t:Dictionary=DATA.data.techs[id]
	var gate:String=DATA.data.era_ids[int(t.age)]
	var result:Array=t.requires.duplicate()
	if not gate.is_empty() and id!=gate and gate not in result:result.push_front(gate)
	return result

static func remaining(state:Dictionary,r:Dictionary,ids:Array)->float:
	var sum:=0.
	for id:String in ids:
		sum+=maxf(0.,Rules.research_cost(state,DATA.data.techs[id])-float(r.get("progress",{}).get(id,0.)))
	return sum

# A missing era is a real prerequisite even if the data file omits its
# edge. Prefer an already paid alternative, otherwise compare remaining
# research for each branch. Ties use the authored order.
static func visit(state:Dictionary,r:Dictionary,id:String,planned:Array,visiting:Dictionary)->bool:
	if id in planned:return true
	if visiting.has(id) or not DATA.data.techs.has(id):return false
	var t:Dictionary=DATA.data.techs[id]
	if int(t.age)>Rules.MAX_AGE:return false
	visiting[id]=true
	for parent:String in parents(id):
		if not visit(state,r,parent,planned,visiting):
			visiting.erase(id)
			return false
	var options:Array=t.get("oneOf",[])
	if not options.is_empty() and not options.any(func(key):return key in planned):
		var best:=[]
		var price:=INF
		for option:String in options:
			var branch:=planned.duplicate()
			if not visit(state,r,option,branch,visiting):continue
			var extra:=branch.slice(planned.size())
			var cost:=remaining(state,r,extra)
			if cost<price:
				price=cost
				best=extra
		if not is_finite(price):
			visiting.erase(id)
			return false
		planned.append_array(best)
	visiting.erase(id)
	while Rules.missing_topics(r,id,planned)>0:
		var topic:=Rules.next_topic(r,int(t.age)-1,planned)
		if topic.is_empty() or not visit(state,r,topic,planned,visiting):return false
	if not Rules.tech_block(Rules.projected_state(r,planned),id).is_empty():return false
	planned.append(id)
	return true

static func route(state:Dictionary,team:int,id:String)->Array:
	var r:Dictionary=state.research[team]
	var planned:=projected(r)
	var count:=planned.size()
	if not visit(state,r,id,planned,{}):return []
	return planned.slice(count)

static func slots(r:Dictionary)->int:
	return maxi(0,4-r.queue.size())+int(r.active==null and not r.paused and r.queue.is_empty())

static func enqueue(state:Dictionary,team:int,id:String)->Dictionary:
	var r:Dictionary=state.research[team]
	var steps:=route(state,team,id)
	var added:=[]
	if not state.cities.any(func(c):return c.team==team):return {"added":[]}
	for key:String in steps.slice(0,slots(r)):
		if not Rules.queue_research(state,team,key).has("ok"):break
		added.append(key)
	return {"added":added,"left":steps.size()-added.size()}
