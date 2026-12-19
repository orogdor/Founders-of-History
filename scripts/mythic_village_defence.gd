extends RefCounted

## Visual responses to the warning and single six-second combat exchange
## already adjudicated by MythicRules. No second combat / targeting system.
const Life=preload("res://scripts/mythic_village_life.gd")

static func bearing(game:Dictionary,site:Dictionary)->Vector2:
	# The simulation records team:id or category:team:id, never an object
	# reference. Resolve just this intruder; it can already have departed.
	var tag:=str(site.get("warnedArmy","")).split(":")
	if tag.size()<2:return Vector2.DOWN
	var group:String=tag[0] if tag.size()>2 else "armies"
	if group not in ["armies","settlers","shipments"]:return Vector2.DOWN
	for other:Dictionary in game.get(group,[]):
		if str(other.get("id",0))!=tag[-1] or str(other.get("team",0))!=tag[-2]:continue
		var d:=Vector2(float(other.get("c",site.c))-site.c,float(other.get("r",site.r))-site.r)
		if d.is_zero_approx():d=Vector2(float(other.get("x",0.))-site.x,float(other.get("z",0.))-site.z)
		if not d.is_zero_approx():return d.normalized()
	return Vector2.DOWN

static func respond(site:Dictionary,member:int,now:float,dir:Vector2,at:Vector2)->Dictionary:
	var warning:bool=site.phase=="alert"
	var elapsed:=8.-(float(site.get("warningUntil",now+8.))-now) if warning else 6.-(float(site.get("combatUntil",now+6.))-now)
	var delay:=posmod(member*17+int(site.id),5)*.11
	var turn:=maxf(0.,elapsed-delay)
	var clip:="alert"
	var armed:=false
	match str(site.kind):
		"orc":
			var ranged:bool=site.members[member].get("role","")=="stone_thrower"
			var leader:=Life.watch(site,now)
			clip="brace"
			armed=true
			if warning and member==leader and turn<3.48:
				clip="signal"
				armed=false
			elif not warning and elapsed>=delay and turn<2.1:
				clip="cast_stone" if ranged else "cleave"
				armed=not ranged
		"goblin":
			clip="listen" if warning and turn<3.3 else "feint"
			if not warning and elapsed>=delay and turn<1.6:clip="lunge"
		"troll":
			clip="rumble" if warning else "stomp" if elapsed>=delay and turn<2.56 else "alert"
	return {"act":"watch" if warning else "defend","goal":at,"face":at+dir*6.,
		"clip":clip,"rate":1.,"armed":armed}
