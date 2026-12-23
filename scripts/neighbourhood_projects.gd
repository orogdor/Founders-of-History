extends RefCounted
const Aside=preload("res://scripts/aside.gd")

# Each row is one distinct building. The first building is the centre of the neighbourhood.
const PLANS := {
	"homes": {"name":"Home street","radius":26.0,"rows":[["house"],["house"]],
		"brief":"Two homes close together","reward":"A fruit tree and a shared seat appear by the street."},
	"market": {"name":"Market square","radius":36.0,"rows":[["market"],["warehouse"],["house"]],
		"brief":"Market, material store and home","reward":"A trading spot with clay pots and a shelter appears beside the market."},
	"craft": {"name":"Craftsmen's yard","radius":32.0,"rows":[["warehouse"],["saw","mason"],["pottery_kiln","smith","weaver","tailor","bakery"]],
		"brief":"A store, a wood or stone master and a second workshop","reward":"A shared workbench and a pile of materials appear beside the store."}
}

static func point(site: Dictionary) -> Vector2:
	return Vector2(site.x,site.z)

static func survey(buildings: Array) -> Dictionary:
	Aside.breathe()
	var by_type := {}
	for site: Dictionary in buildings:
		if site.get("virtual",false) or float(site.get("hp",0)) <= 0.0:
			continue
		var type := str(site.type)
		if not by_type.has(type):
			by_type[type] = []
		by_type[type].append(site)
	return by_type

static func at_anchor(plan: Dictionary, anchor: Dictionary, by_type: Dictionary) -> Dictionary:
	Aside.breathe()
	var members := [anchor]
	var ready := int(not anchor.is_empty() and anchor.get("ready",false))
	var queued := int(not anchor.is_empty()) - ready
	for alternatives: Array in plan.rows.slice(1):
		var best := {}
		var best_distance := INF
		if not anchor.is_empty():
			for type: String in alternatives:
				for site: Dictionary in by_type.get(type,[]):
					if is_same(anchor,site):
						continue
					var distance := point(site).distance_squared_to(point(anchor))
					if distance > float(plan.radius) * float(plan.radius):
						continue
					# A finished neighbour takes precedence over an unfinished one.
					var rank := distance + (0.0 if site.get("ready",false) else 10000.0)
					if rank < best_distance:
						best_distance = rank
						best = site
		members.append(best)
		if not best.is_empty():
			if best.get("ready",false): ready += 1
			else: queued += 1
	return {"anchor":anchor,"members":members,"ready":ready,"queued":queued,"total":members.size(),"complete":ready==members.size()}

static func progress(id: String, by_type: Dictionary) -> Dictionary:
	var plan: Dictionary = PLANS[id]
	var best := at_anchor(plan,{},by_type)
	for anchor: Dictionary in by_type.get(plan.rows[0][0],[]):
		var candidate := at_anchor(plan,anchor,by_type)
		if candidate.ready > best.ready or (candidate.ready == best.ready and candidate.queued > best.queued):
			best = candidate
		if best.complete: break
	return best

# A second street gets its own meeting place when it has two other homes.
static func completed_groups(by_type: Dictionary) -> Array[Dictionary]:
	Aside.breathe()
	var groups: Array[Dictionary]=[]
	for id: String in PLANS:
		var eligible:=by_type.duplicate()
		for i in (4 if id=="homes" else 2):
			var state:=progress(id,eligible)
			if not state.complete: break
			groups.append({"id":id,"anchor":state.anchor,"members":state.members})
			for site: Dictionary in state.members:
				var remaining: Array=eligible[site.type].duplicate()
				remaining.erase(site)
				eligible[site.type]=remaining
	return groups

static func next_row(status: Dictionary) -> int:
	for i in status.members.size():
		if status.members[i].is_empty(): return i
	return -1

# Soft location preference only. Normal terrain, parcel, road and wall checks still apply.
static func nearby_projects(type: String, buildings: Array) -> Array[Vector2]:
	Aside.breathe()
	var targets: Array[Vector2]=[]
	var by_type:=survey(buildings)
	for id: String in PLANS:
		var plan: Dictionary=PLANS[id]
		var relevant:=false
		for row: Array in plan.rows.slice(1):
			if type in row:relevant=true
		if not relevant:continue
		var state:=progress(id,by_type)
		if state.anchor.is_empty() or state.complete:continue
		for i in range(1,plan.rows.size()):
			if type in plan.rows[i] and state.members[i].is_empty():
				targets.append(point(state.anchor))
	return targets

static func plot_preference(position: Vector2, targets: Array[Vector2]) -> float:
	var bonus:=0.0
	for at in targets:
		bonus=maxf(bonus,5.0*clampf(1.0-absf(position.distance_to(at)-19.0)/13.0,0.0,1.0))
	return bonus

static func placement_hint(id: String, type: String, position: Vector2, by_type: Dictionary) -> String:
	Aside.breathe()
	var plan: Dictionary = PLANS[id]
	var relevant := false
	for row: Array in plan.rows:
		if type in row: relevant = true
	if not relevant: return ""
	# Evaluate a hypothetical finished building without touching the simulation.
	var nearby := by_type.duplicate()
	var sites: Array = by_type.get(type,[]).duplicate()
	sites.append({"type":type,"x":position.x,"z":position.y,"ready":true})
	nearby[type] = sites
	var next := progress(id,nearby)
	var count: String="%s after completion · %d/%d" % [plan.name,next.ready,next.total]
	if id=="homes" and not by_type.get("house",[]).is_empty():
		var nearest:=INF
		for home: Dictionary in by_type.house:
			nearest=minf(nearest,position.distance_to(point(home)))
		return "%d m to the nearest home (up to %d m) · %s" % [ceili(nearest),plan.radius,count]
	if type!=plan.rows[0][0] and not next.anchor.is_empty():
		var metres:=ceili(position.distance_to(point(next.anchor)))
		return "%d m from the central building (up to %d m) · %s" % [metres,plan.radius,count]
	return count
