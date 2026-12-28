extends RefCounted

## Visual responses to the warning and single six-second combat exchange
## already adjudicated by MythicRules. No second combat / targeting system.
const Life=preload("res://scripts/mythic_village_life.gd")
const Manners=preload("res://scripts/folk_manners.gd")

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

## `at` is where the figure stands now, `places` the plan of the camp. During the warning everyone takes a post
## (folk_manners.gd); once blows fall nobody walks any more.
static func respond(site:Dictionary,member:int,now:float,dir:Vector2,at:Vector2,places:Dictionary={})->Dictionary:
	var warning:bool=site.phase=="alert"
	var elapsed:=8.-(float(site.get("warningUntil",now+8.))-now) if warning else 6.-(float(site.get("combatUntil",now+6.))-now)
	if warning and float(site.get("parleyUntil",0.))>now:
		# A clan willing to barter greets the approaching visitor. Its armed
		# sentries still cover the rest of the line until a deal is made.
		elapsed=30.-(float(site.parleyUntil)-now)
		if member==Life.watch(site,now):
			return {"act":"watch","goal":at,"face":at+dir*6.,"clip":"greet" if elapsed<4. else "talk" if fposmod(elapsed,9.)<4. else "idle","rate":1.,"armed":false,"speed":1.,"stride":"walk"}
	var delay:=posmod(member*17+int(site.id),5)*.11
	var turn:=maxf(0.,elapsed-delay)
	var clip:="alert"
	var armed:=true
	var goal:=at
	var speed:=1.
	match str(site.kind):
		"orc":
			var ranged:bool=site.members[member].get("role","")=="stone_thrower"
			var leader:=Life.watch(site,now)
			clip="brace"
			if warning:
				# The sentry sounds the horn, the rest run to the line and beat their shields.
				if member==leader and turn<3.48:
					clip="signal"
					armed=false
				elif not places.is_empty():
					goal=Manners.post(site,member,dir,places);speed=2.55
					clip="cheer" if fposmod(turn+member*.4,4.4)>2.9 else "rumble" if member==0 and turn<4.6 else "brace"
			elif elapsed>=delay and turn<2.1:
				clip="cast_stone" if ranged else "cleave"
				armed=not ranged
			elif elapsed>=delay and turn>4.2 and turn<5.4:clip="cast_stone" if ranged else "attack";armed=not ranged
		"goblin":
			clip="listen" if warning and turn<3.3 else "feint"
			if warning and not places.is_empty():goal=Manners.post(site,member,dir,places);speed=2.05;clip="startled" if turn<1.1 else "listen" if fposmod(turn+member,3.6)<2.2 else "feint"
			elif not warning and elapsed>=delay and turn<1.6:clip="lunge"
			elif not warning and turn>4.3 and turn<5.5:clip="attack"
		"troll":
			# It does not run from anyone.
			clip="rumble" if warning and turn<4.2 else "stomp" if elapsed>=delay and turn<2.56 and not warning else "alert"
			if not warning and turn>=2.56 and turn<3.5:clip="cleave"
			if warning and not places.is_empty() and turn>=4.2:goal=Manners.post(site,member,dir,places)
			armed=clip not in ["rumble","stomp"]
	return {"act":"watch" if warning else "defend","goal":goal,"face":goal+dir*6.,
		"clip":clip,"rate":1.,"armed":armed,"speed":speed,"stride":"run_armed" if speed>1.5 else "walk"}
