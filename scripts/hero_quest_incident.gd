extends RefCounted
## Mutable, JSON-safe incident records. Each object stays the same record as
## it changes hands; a defeated crab turns into a collectible shell in place.

static func _key(q: Dictionary, definition: Dictionary) -> String:
 return str(definition.get("id", q.get("key", "")))

static func _place(q: Dictionary, i: int) -> Dictionary:
 var sites: Array = q.get("sites", [])
 if i >= 0 and i < sites.size() and sites[i] is Dictionary:
  return sites[i]
 return q

static func _object(q: Dictionary, n: int, kind: String, site: int, status: String, at: String, owner: String, holder: String) -> Dictionary:
 var p := _place(q, site)
 return {"id": "%s/%d" % [str(q.get("id", 0)), n], "kind": kind, "siteIndex": site, "status": status, "location": at, "originalOwner": owner, "owner": owner, "holder": holder, "c": int(p.get("c", q.get("c", 0))), "r": int(p.get("r", q.get("r", 0))), "phase": status, "ordinal": n}

static func _move(o: Dictionary, status: String, location: String, holder: String = "") -> void:
 o.status = status
 o.phase = status
 o.location = location
 o.holder = holder
 o.owner = holder if not holder.is_empty() else o.originalOwner

static func seed(q: Dictionary, definition: Dictionary, now: float) -> void:
 _seed(q, definition, now)

static func _seed(q: Dictionary, definition: Dictionary, now: float) -> void:
 if q.has("objects"):return
 var k := _key(q, definition)
 var owner := "resident:%s:%s" % [str(q.get("city", q.get("cityId", 0))), k]
 var thief := "goblin:%s" % str(q.get("id", 0))
 var objects: Array = []
 var n := clampi(int(definition.get("count", 1)), 1, 24)
 match k:
  "crab_shell":
   for i in range(10):
    var site := 0 if i < 4 else 1 if i < 7 else 2
    if (q.get("sites", []) as Array).size() < site + 1:site = 0
    var crab := _object(q, i, "crab", site, "alive", "river", owner, "")
    crab.substrate = ["reeds", "rocky_bank", "shallows"][site]
    crab.species = "crab"
    crab.shellSeed = int(q.get("id", 0)) * 97 + i * 19
    objects.append(crab)
  "family_heirloom":
   objects.append(_object(q, 0, "family_heirloom", 0, "lost", "goblin_pack", owner, thief))
  "potter_cargo":
   for i in range(6):
    objects.append(_object(q, i, "pottery", 0, "lost", "goblin_cache", owner, thief))
  "wolf_herd":
   for i in range(3):
    objects.append(_object(q, i, "wolf", 0, "alive", "pasture", owner, ""))
   for i in range(n):
    objects.append(_object(q, 3+i, "livestock", 0, "lost", "loose_herd", owner, ""))
  "granary_rats":
   for i in range(n):
    objects.append(_object(q, i, "rat", 0, "alive", "granary", owner, ""))
   objects.append(_object(q, n, "floor_gap", 0, "hidden", "granary", owner, ""))
  _:
   var mode := str(definition.get("mode", "investigate"))
   var status := "alive" if mode == "hunt" else "lost" if mode in ["recover", "rescue", "escort"] else "hidden"
   for i in range(n):
    objects.append(_object(q, i, str(definition.get("id", "task_object")), 0, status, "incident_site", owner, ""))
 q.objects = objects
 q.incidentSeedAt = now
 q.incidentOwner = owner
 q.workSite = -1
 q.workStage = 0
 q.action = "idle"

static func _targets(q: Dictionary, i: int) -> Array:
 var found: Array = []
 for raw in q.get("objects", []):
  if raw is Dictionary and int(raw.get("siteIndex", 0)) == i:found.append(raw)
 return found

static func _first(objects: Array, status: String, kind: String = "") -> Dictionary:
 for o in objects:
  if str(o.get("status", "")) == status and (kind.is_empty() or str(o.get("kind", "")) == kind):return o
 return {}

static func carrying(q: Dictionary) -> int:
 var total := 0
 for o in q.get("objects", []):
  if o is Dictionary and str(o.get("status", "")) == "carried":total += 1
 return total

static func _brief(q: Dictionary, advanced: bool, site_done: bool, detail: String) -> Dictionary:
 return {"advanced": advanced, "siteDone": site_done, "detail": detail, "carry": carrying(q)}

static func _event(q: Dictionary, hero: Dictionary, now: float, action: String, detail: String, site_done: bool = false, focus: Dictionary = {}) -> Dictionary:
 q.action = action
 q.actionAt = now
 q.workStage = int(q.get("workStage", 0)) + 1
 q.workLastAt = now
 q.workDetail = detail
 q.workDone = site_done
 if not focus.is_empty():
  q.actionObject = focus.get("id", "")
  var dx := float(focus.get("c", q.get("c", 0))) - float(hero.get("c", 0))
  var dz := float(focus.get("r", q.get("r", 0))) - float(hero.get("r", 0))
  if Vector2(dx, dz).length_squared() > .0001:q.actionHeading = atan2(dx, dz)
  else:q.actionHeading = TAU * float(posmod(int(focus.get("ordinal", 0)), 8)) / 8.0
 else:
  q.actionObject = ""
 return _brief(q, true, site_done, detail)

static func _take(o: Dictionary, hero: Dictionary) -> void:
 _move(o, "carried", "hero_pack", "hero:%s" % str(hero.get("id", -1)))
 o.c = int(hero.get("c", o.c))
 o.r = int(hero.get("r", o.r))

static func _quiet(q: Dictionary, hero: Dictionary, o: Dictionary, choice: String) -> String:
 if choice in ["negotiate", "sneak", "fight"]:return choice
 if bool(q.get("aid", false)):return "negotiate"
 var route := posmod(int(q.get("id", 0)) + int(hero.get("id", 0)), 3)
 if str(o.kind) == "pottery":return "fight" if route == 2 else "sneak"
 return ["negotiate", "sneak", "fight"][route]

static func work(q: Dictionary, hero: Dictionary, definition: Dictionary, now: float, choice: String = "auto") -> Dictionary:
 _seed(q, definition, now)
 var ix := int(q.get("siteIndex", 0))
 if q.has("workLastAt") and float(q.workLastAt) == now:
  return _brief(q, false, bool(q.get("workDone", false)) and int(q.get("workSite", -1)) == ix, str(q.get("workDetail", "")))
 if int(q.get("workSite", -1)) != ix:
  q.workSite = ix
  q.workStage = 0
  q.workDone = false
 elif bool(q.get("workDone", false)):
  return _brief(q, false, true, str(q.get("workDetail", "")))
 var k := _key(q, definition)
 var mode := str(definition.get("mode", "investigate"))
 var objects := _targets(q, ix)
 var stage := int(q.get("workStage", 0))
 if objects.is_empty():
  return _event(q, hero, now, "scout", "There is nothing more to do here.", true)
 if stage == 0:
  var scout := "The hero searches the surroundings."
  match k:
   "crab_shell":
    scout = ["Cloven tracks show in the reeds.", "Fresh tracks can be seen on the wet stones.", "Something is moving under the stones in the shallow water."][clampi(ix, 0, 2)]
   "family_heirloom":scout = "The tracks lead from a fallen fence to a goblin hideout."
   "potter_cargo":scout = "Clay shards on the ground and cart tracks lead to the load."
   "wolf_herd":scout = "The hero finds tracks of the herd and of wolves."
   "granary_rats":scout = "Gnaw marks lead to the hole in the floor."
  return _event(q, hero, now, "scout", scout, false, objects[0])
 if k == "crab_shell":
  var crab := _first(objects, "alive")
  if not crab.is_empty():
   crab.kind = "crab_shell"
   _move(crab, "ground", "river_bank")
   crab.defeatedAt = now
   var motion: String = ["The giant crayfish that lunged from the reeds fell.", "The giant crayfish that sidestepped on the stony bank fell.", "The giant crayfish that retreated from the shallows fell."][clampi(ix, 0, 2)]
   return _event(q, hero, now, "attack", motion, false, crab)
  var shell := _first(objects, "ground", "crab_shell")
  if not shell.is_empty():
   _take(shell, hero)
   return _event(q, hero, now, "pickup", "The hero picked up an intact crayfish shell.", _first(objects, "ground").is_empty(), shell)
 if k in ["family_heirloom", "potter_cargo"]:
  var stolen := _first(objects, "lost")
  if not stolen.is_empty():
   var route := _quiet(q, hero, stolen, choice)
   q.incidentChoice = route
   var number_broken := 1 + posmod(int(q.get("id", 0)), 2) if k == "potter_cargo" and route == "fight" else 0
   for o in objects:
    if str(o.status) != "lost":continue
    if number_broken > 0:
     _move(o, "broken", "goblin_cache")
     number_broken -= 1
    else:_move(o, "ground", "goblin_cache")
   var events := {"negotiate": "With the goblin's consent the item can be taken back.", "sneak": "The hero slipped into the hideout unnoticed.", "fight": "After the fight the items were left in the hideout."}
   return _event(q, hero, now, "attack" if route == "fight" else route, str(events[route]), false, stolen)
  var found := _first(objects, "ground")
  if not found.is_empty():
   _take(found, hero)
   var detail := "The family heirloom went into the hero's bag." if k == "family_heirloom" else "The hero picked up an intact clay pot."
   return _event(q, hero, now, "pickup", detail, _first(objects, "ground").is_empty(), found)
 if k == "wolf_herd":
  var wolf := _first(objects, "alive", "wolf")
  if not wolf.is_empty():
   for o in objects:
    if str(o.kind) == "wolf":_move(o, "resolved", "forest")
   return _event(q, hero, now, "drive", "The hero drove the wolves away from the herd into the forest.", false, wolf)
  var animal := _first(objects, "lost", "livestock")
  if not animal.is_empty():
   _move(animal, "carried", "escorted_herd", "hero:%s" % str(hero.get("id", -1)))
   return _event(q, hero, now, "escort", "The hero brought the stray animal back to the herd.", _first(objects, "lost", "livestock").is_empty(), animal)
 if k == "granary_rats":
  var rat := _first(objects, "alive", "rat")
  if not rat.is_empty():
   for o in objects:
    if str(o.kind) == "rat":_move(o, "resolved", "outside_granary")
   return _event(q, hero, now, "drive", "The hero drove the rats out of the granary.", false, rat)
  var gap := _first(objects, "hidden", "floor_gap")
  if not gap.is_empty():
   _move(gap, "resolved", "sealed_floor")
   q.repaired = true
   return _event(q, hero, now, "repair", "The carpenter sealed the hole in the floor; the grain is safe again.", true, gap)
 if mode in ["hunt", "recover", "escort", "rescue"]:
  var pickable := _first(objects, "ground")
  if not pickable.is_empty():
   _take(pickable, hero)
   return _event(q, hero, now, "pickup", "The hero took the found item along.", _first(objects, "ground").is_empty() and _first(objects, "alive").is_empty() and _first(objects, "lost").is_empty(), pickable)
  var next := _first(objects, "alive" if mode == "hunt" else "lost")
  if not next.is_empty():
   if mode in ["escort","rescue"]:
    _move(next, "carried", "with_hero", "hero:%s" % str(hero.get("id", -1)))
    return _event(q, hero, now, mode, "The hero reached the person in need.", _first(objects, "lost").is_empty(), next)
   _move(next, "ground", "incident_site")
   return _event(q, hero, now, "attack" if mode == "hunt" else "search", "The hero reached the target.", false, next)
 var pending := _first(objects, "hidden")
 if not pending.is_empty():
  _move(pending, "resolved", "incident_site")
  var verbs := {"repair": "The hero finished the repair.", "negotiate": "The hero reached an agreement with those involved.", "fair": "The hero cleared the obstacle to the fair day.", "investigate": "The hero checked the next clue."}
  return _event(q, hero, now, mode, str(verbs.get(mode, "The hero finished the job.")), _first(objects, "hidden").is_empty(), pending)
 return _event(q, hero, now, "idle", "The work here is done.", true)

static func deliver(q: Dictionary, now: float) -> int:
 var moved := 0
 for o in q.get("objects", []):
  if not o is Dictionary or str(o.get("status", "")) != "carried":continue
  _move(o, "delivered", "resident", str(o.originalOwner))
  o.deliveredAt = now
  o.c = int(q.get("originC", q.get("cityC", o.c)))
  o.r = int(q.get("originR", q.get("cityR", o.r)))
  moved += 1
 if moved > 0:
  q.action = "hand_over"
  q.actionAt = now
  q.incidentDelivered = int(q.get("incidentDelivered", 0)) + moved
 return moved

## Keep the actual carried item on its holder during world travel.
static func follow_carrier(q: Dictionary, hero: Dictionary) -> void:
 var holder := "hero:%s" % str(hero.get("id", -1))
 for o in q.get("objects", []):
  if not o is Dictionary or str(o.get("status", "")) != "carried" or str(o.get("holder", "")) != holder:continue
  o.c = int(hero.get("c", o.c))
  o.r = int(hero.get("r", o.r))

## If a world event moves a thief or cache, move the existing object records.
## The caller updates its route hint after this function returns.
static func relocate_stolen(q: Dictionary, c: int, r: int) -> int:
 var moved := 0
 for o in q.get("objects", []):
  if not o is Dictionary or str(o.get("status", "")) != "lost" or not str(o.get("holder", "")).begins_with("goblin:"):continue
  o.c = c
  o.r = r
  moved += 1
 return moved
