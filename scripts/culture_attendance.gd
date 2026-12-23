extends RefCounted
const Aside=preload("res://scripts/aside.gd")
## Pure simulation projection: existing residents and real venue doors, never a
## second population, economic timer, ticket sale or actor spawner.
const Layout = preload("res://scripts/theater_layout.gd")
const Culture = preload("res://scripts/city_culture.gd")
const District = preload("res://scripts/district_context.gd")
const Nav = preload("res://scripts/local_navigation.gd")
const SPECS = [["fair", "market", "fairLeft", Culture.FAIR_LENGTH], ["performance", "theater", "showLeft", Culture.SHOW_LENGTH]]
const CAP_PER_VENUE := 5
const RETURN_LIMIT := 120.0

static func free_activity(act: String) -> bool:
	return act in ["idle", "play", "chat", "family"]

static func pack(p: Vector2) -> Array:
	return [p.x, p.y]

static func pos(values: Array) -> Vector2:
	return Vector2(values[0], values[1])

static func venues(site: Dictionary, culture: Dictionary, now: float, age:=0) -> Dictionary:
	Aside.breathe()
	var result := {}
	for spec: Array in SPECS:
		var left := float(culture.get(spec[2], 0.0))
		if left <= 0.0: continue
		var kind:String=culture.get("showVenue","theater") if spec[0]=="performance" else spec[1]
		# Iterate actual structures; never pick a virtual district placeholder.
		for district: Dictionary in District.contexts(site):
			var offset := Vector2((int(district.c) - int(site.c)) * 225, (int(district.r) - int(site.r)) * 195)
			for b: Dictionary in district.economy.buildings:
				if b.get("type") != kind or b.get("virtual", false) or not b.has("x") or not b.has("z") or not Culture.staffed(b): continue
				var entry := Nav.door(b)
				var door := Vector2(entry.x, entry.z) + offset
				var center := Vector2(b.x, b.z) + offset
				var normal := center.direction_to(door)
				if normal.is_zero_approx(): normal = Vector2.DOWN.rotated(-float(b.get("buildingRotationV228", 0.)))
				result[spec[0]] = {"door": pack(door), "front": pack(normal), "center": pack(center), "start": now - maxf(0., float(spec[3]) - left), "end": now + left}
				if spec[0]=="performance":
					var e:Dictionary=result.performance
					e.yaw=float(b.get("buildingRotationV228",0.))
					e.kind=kind
					e.period=mini(age,1) if kind=="story_circle" else maxi(age,2)
					var stage:=Layout.performer_position(e.period)
					e.stage=pack(center+Vector2(stage.x,stage.z).rotated(-e.yaw))
					e.stageRise=stage.y
					if b.has("baseY"):e.baseY=b.baseY
				break
			if result.has(spec[0]): break
	return result

static func refresh(site: Dictionary, life: Dictionary, now: float, base_routine: Callable, age:=0) -> void:
	Aside.breathe()
	var culture: Dictionary = site.get("cultureV1", {})
	var old: Dictionary = life.get("cultureGuestsV1", {})
	var returns: Dictionary = life.get("cultureReturnV1", {})
	for key: String in returns.keys():
		var trip: Dictionary = returns[key]
		var ix := int(trip.index)
		if float(trip.end) <= now or ix < 0 or ix >= life.people.size():
			returns.erase(key)
			continue
		var walker: Dictionary = life.people[ix]
		if str(int(walker.id)) != key or (now >= float(trip.start) + 2. and Vector2(walker.x,walker.z).distance_squared_to(pos(walker.home)) <= 2.25):
			returns.erase(key)
	if returns.is_empty(): life.erase("cultureReturnV1")
	var running := float(culture.get("fairLeft", 0.)) > 0. or float(culture.get("showLeft", 0.)) > 0.
	if not running and old.is_empty():
		life.erase("cultureStorytellerV1")
		return
	var events := venues(site, culture, now, age) if running else {}
	# First release guests whose own venue ended or closed. They should
	# not be immediately recruited by the other festival on their way home.
	for id: String in old:
		if not events.has(old[id].act):
			var stop := minf(now, float(old[id].end))
			if now < stop + RETURN_LIMIT: returns[id] = {"start": stop, "end": stop + RETURN_LIMIT, "index": int(old[id].index)}
	# A closed or unstaffed venue cannot recruit anybody. Return trips above
	# still apply, but there is no need to evaluate every resident's schedule.
	if events.is_empty():
		life.erase("cultureStorytellerV1")
		life.erase("cultureGuestsV1")
		if not returns.is_empty(): life.cultureReturnV1 = returns
		return
	var guests := {}
	var here_by_id := {}
	var index_by_id := {}
	var used := {}
	var lead := {}
	for act: String in events: used[act] = {}
	# Keep seats stable for existing guests. A second simultaneous event
	# shares the free roster instead of capturing everyone at the first event.
	var free: Array = []
	for index: int in life.people.size():
		var person: Dictionary = life.people[index]
		var id := str(int(person.id))
		var scheduled := str(base_routine.call(person, life, now).activity)
		if lead.is_empty() and scheduled == "work" and events.has("performance") and person.get("jobKind","") == events.performance.kind:
			var job: Array = person.get("job", [])
			var address := pos(events.performance.door)
			if job.size()==2 and pos(job).is_equal_approx(address.round()):
				# A real employee takes the stage during their scheduled shift.
				lead = events.performance.duplicate()
				lead.merge({"index":index,"id":id})
		if returns.has(id) or not free_activity(scheduled): continue
		here_by_id[id] = Vector2(person.x, person.z)
		index_by_id[id] = index
		var record: Dictionary = old.get(id, {})
		var act := str(record.get("act", ""))
		if events.has(act) and record.door == events[act].door:
			var seat := int(record.seat)
			used[act][seat] = true
			guests[id] = guest(act, events[act], seat)
		else: free.append(person)
	# Fill the least occupied open venue first.
	for person: Dictionary in free:
		var choice := ""
		var count := CAP_PER_VENUE
		var here := Vector2(person.x, person.z)
		for act: String in events:
			var n: int = used[act].size()
			if n >= count: continue
			var door := pos(events[act].door)
			if here.distance_squared_to(door) > 160. * 160.: continue
			choice = act
			count = n
		if choice == "": continue
		var seat := 0
		while used[choice].has(seat): seat += 1
		used[choice][seat] = true
		var id := str(int(person.id))
		guests[id] = guest(choice, events[choice], seat)
		returns.erase(id)
	# A second event may open between simulation updates. If every guest is
	# already allocated, share one willing visitor rather than an empty venue.
	if events.size() == 2:
		for empty_act: String in events:
			if not used[empty_act].is_empty(): continue
			for id: String in guests:
				var prior: Dictionary = guests[id]
				if used[prior.act].size() < 2: continue
				if (here_by_id[id] as Vector2).distance_squared_to(pos(events[empty_act].door)) > 160.*160.: continue
				used[prior.act].erase(prior.seat)
				used[empty_act][0] = true
				guests[id] = guest(empty_act, events[empty_act], 0)
				break
	for id: String in guests:
		guests[id].index = index_by_id[id]
	if not lead.is_empty() and not used.get("performance",{}).is_empty(): life.cultureStorytellerV1 = lead
	else: life.erase("cultureStorytellerV1")
	if guests.is_empty(): life.erase("cultureGuestsV1")
	else: life.cultureGuestsV1 = guests
	if not returns.is_empty(): life.cultureReturnV1 = returns

static func guest(act: String, e: Dictionary, seat: int) -> Dictionary:
	Aside.breathe()
	if act=="performance":
		var seat_at:=Layout.listener_position(seat,e.period)
		var spot:=pos(e.center)+Vector2(seat_at.x,seat_at.z).rotated(-float(e.yaw))
		var g:=e.duplicate()
		g.merge({"act":act,"goal":pack(spot),"seat":seat,"rise":seat_at.y})
		return g
	var normal := pos(e.front)
	var side := Vector2(normal.y, -normal.x)
	# Side groups leave the central public approach open; the back row can
	# see between the people in front rather than standing on the same spot.
	var lane := [-1., 1., -2., 2., -0.75]
	var depth := [1.35, 1.65, 2.85, 3.05, 3.95]
	var at := pos(e.door) + normal * float(depth[seat]) + side * float(lane[seat]) * 1.15
	return {"act": act, "start": e.start, "end": e.end, "door": e.door, "center": e.center, "goal": pack(at), "seat": seat}

static func plan(person: Dictionary, life: Dictionary, now: float, base: Dictionary, home: Vector2) -> Dictionary:
	Aside.breathe()
	var lead:Dictionary=life.get("cultureStorytellerV1",{})
	if base.activity=="work" and lead.get("id","")==str(int(person.id)) and lead.has("stage") and now>=lead.start and now<lead.end:
		return venue_plan("work",lead,pos(lead.stage),lead.get("stageRise",Layout.STAGE.y))
	if not free_activity(str(base.activity)): return base
	var id := str(int(person.id))
	var g: Dictionary = life.get("cultureGuestsV1", {}).get(id, {})
	if not g.is_empty() and now + 0.00001 >= float(g.start) and now < float(g.end):
		if g.has("stage"):return venue_plan(g.act,g,pos(g.goal),g.rise)
		return {"activity": g.act, "goal": pos(g.goal), "face": pos(g.center)}
	var trip: Dictionary = life.get("cultureReturnV1", {}).get(id, {})
	if not trip.is_empty() and now >= float(trip.start) and now < float(trip.end):
		return {"activity": "family", "goal": home}
	return base


static func venue_plan(act:String, venue:Dictionary, goal:Vector2, rise:float) -> Dictionary:
	var plan:={"activity":act,"goal":goal,"face":pos(venue.stage),"venueCenter":pos(venue.center),"rise":rise}
	plan.groundSeated=act=="performance" and int(venue.get("period",2))==0
	if venue.has("baseY"):plan.baseY=venue.baseY
	return plan

static func next_boundary(person: Dictionary, life: Dictionary, now: float, limit: float) -> float:
	var id := str(int(person.id))
	for field: String in ["cultureGuestsV1", "cultureReturnV1"]:
		var window: Dictionary = life.get(field, {}).get(id, {})
		if window.is_empty(): continue
		for edge: String in ["start","end"]:
			var time_edge := float(window[edge])
			if time_edge > now + .00001: limit = minf(limit, time_edge)
	return limit

## The on-duty storyteller acknowledges people who actually reached the
## auditorium and settled into their seats.
static func audience_focus(person: Dictionary, life: Dictionary, now: float) -> Variant:
	Aside.breathe()
	var lead: Dictionary = life.get("cultureStorytellerV1", {})
	if lead.is_empty() or str(int(person.id)) != lead.id or person.get("jobKind","") != lead.get("kind","theater"):
		return null
	var count := 0
	var sum := Vector2.ZERO
	for id: String in life.get("cultureGuestsV1", {}):
		var g: Dictionary = life.cultureGuestsV1[id]
		if g.act != "performance" or g.door != lead.door or now < float(g.start) or now >= float(g.end): continue
		var ix := int(g.index)
		if ix < 0 or ix >= life.people.size(): continue
		var member: Dictionary = life.people[ix]
		if str(int(member.id)) != id or member.get("activity","") != "performance": continue
		var at := Vector2(member.x, member.z)
		if at.distance_squared_to(pos(g.goal)) > 2.25: continue
		sum += at
		count += 1
	return sum / float(count) if count > 0 else null
