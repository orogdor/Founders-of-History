extends SceneTree
# A controlled research benchmark, not a city simulator. Ordinary campaigns
# also vary with construction delays, food, migration and the material bill.
# Each profile is one city, population at 15-minute intervals and minutes
# needed to build each education site after the discovery that enables it.
const Rules=preload("res://scripts/research_rules.gd")
const AI=preload("res://scripts/ai_research.gd")
const PROFILES=[
	[[3,8,13,17,22,25,29,33,36,39,42,45,48],[12,20,36,42]],
	[[3,9,15,20,25,29,33,37,40,44,47,51,54],[10,17,32,36]],
	[[3,10,16,23,29,33,37,41,46,49,53,56,60],[8,14,28,30]],
	[[3,10,18,26,32,37,41,45,50,53,57,61,64],[6,11,24,24]],
	[[3,11,20,28,35,41,46,51,56,60,64,69,74],[5,9,20,20]]]
const GOALS=["hunting","settlement","water","woodworking","learning","agriculture","guided_practice","writing","literacy","apprenticeship","iron","philosophy","scholarly_debate","iron_crafts","iron_ploughshare","iron_markets"]
const SITES=["study","scriptorium","library","academy"]

# Measure the same city milestones at the new research pace too. Scaling
# the fixture clock holds population and education constant per topic.
func run_profile(profile:Array,clock_scale:=1.)->Vector3:
	var r:=Rules.new_research()
	var realm:={"pop":3,"resources":{"wood":100.,"stone":100.,"bread":100.,"plank":100.}}
	var city:={"team":0,"economy":{"buildings":[],"realms":[realm]},"resourceDiscoveries":{"game":true},"world":{"resources":[{"kind":"berry"}]}}
	var game:={"cities":[city],"research":[r],"ages":[0],"time":120.*clock_scale,"tempo":"normal","explored":[range(45)]}
	var openings:={"house":3.,"lumber":9.,"quarry":16.,"farm":23.}
	var bronze:=0.
	var iron:=0.
	while game.time<360.*60.*clock_scale:
		var now:float=game.time/60./clock_scale
		var samples:Array=profile[0]
		var at:=minf(now/15.,samples.size()-1.)
		realm.pop=roundi(lerpf(samples[floori(at)],samples[ceili(at)],at-floorf(at)))
		for kind:String in openings.keys():
			if now<openings[kind]:continue
			city.economy.buildings.append({"type":kind,"ready":true,"hp":100.})
			openings.erase(kind)
		if r.active==null:
			var topic:Variant=AI.next_for_goals(r,GOALS)
			if topic==null:topic=Rules.next_topic(r,2,r.known)
			if not Rules.start_research(game,0,topic).has("ok"):return Vector3.ZERO
		game.time+=3.*clock_scale
		for event:Dictionary in Rules.tick_research(game,3.*clock_scale):
			if event.get("boost",false):continue
			var finished:=float(r.completed.back().time)/60.
			for i in SITES.size():
				if Rules.DATA.data.build_tech[SITES[i]]==event.id:openings[SITES[i]]=finished/clock_scale+profile[1][i]
			if event.id=="bronze":bronze=finished
			if event.id=="iron":iron=finished
			if iron>0. and Rules.age_count(r.known,2)>=int(Rules.DATA.data.ageGoals[2]):
				return Vector3(bronze,iron-bronze,finished-iron)
	return Vector3.ZERO

func _initialize()->void:
	var mean:=Vector3.ZERO
	var matched_mean:=Vector3.ZERO
	var last:=INF
	for profile:Array in PROFILES:
		var ages:=run_profile(profile)
		print("RESEARCH_PROFILE ",ages)
		if ages.x<=0. or ages.y<=0. or ages.z<=0. or ages.x+ages.y+ages.z>=last:
			push_error("A profile stalled or better education failed to accelerate research")
			quit(1)
			return
		last=ages.x+ages.y+ages.z
		mean+=ages/float(PROFILES.size())
		var matched:=run_profile(profile,2.)
		if matched.x<=0. or matched.y<=0. or matched.z<=0.:
			push_error("A matched profile stalled")
			quit(1)
			return
		matched_mean+=matched/float(PROFILES.size())
	print("MEAN_RESEARCH_MINUTES ",mean)
	# Include the transition project at the end of the first two ages.
	# Iron is the last playable age and has no subsequent transition.
	var goals:Array=Rules.DATA.data.ageGoals
	# In the live-clock profiles cities continue growing as research slows.
	# Check the original per-topic balance at matched milestones instead.
	print("MATCHED_RESEARCH_MINUTES ",matched_mean)
	var seconds:=matched_mean*60./Vector3(goals[0]+1,goals[1]+1,goals[2])
	print("SECONDS_PER_DISCOVERY ",seconds)
	if seconds.y>seconds.x*1.05 or seconds.z>seconds.x*1.05:
		push_error("Longer ages should come from more discoveries")
		quit(1)
		return
	var delta:=(matched_mean-Vector3(90,120,150)).abs()
	if not (mean.x>45. and mean.y>60. and mean.z>75. and mean.x<matched_mean.x and mean.y<matched_mean.y and mean.z<matched_mean.z):
		push_error("Growth should offset only part of the slower research rate")
		quit(1)
		return
	quit(0 if delta.x<9. and delta.y<12. and delta.z<15. else 1)
