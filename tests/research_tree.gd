extends SceneTree
## godot --headless -s tests/research_tree.gd
const Catalog=preload("res://scripts/research_catalog.gd")
const Rules=Catalog.Rules
const Path=Catalog.Path
const Layout=preload("res://scripts/research_layout.gd")
const Effects=preload("res://scripts/research_effects.gd")
const Production=preload("res://scripts/production_bonuses.gd")
const AI=preload("res://scripts/ai_research.gd")
const Cloth=preload("res://scripts/clothing_economy.gd")
const Exchange=preload("res://scripts/merchant_exchange.gd")
const DATA=Rules.DATA
class MarketWorld extends RefCounted:
	func buildings(hub:Dictionary)->Array:return hub.economy.buildings

var failed:=0
var count:=0

func check(ok:bool,what:String)->void:
	count+=1
	if not ok:
		failed+=1
		if failed<15:push_error(what)

static func state()->Dictionary:
	var resources:={"wood":100.,"stone":100.,"bread":100.,"plank":100.}
	var city:={"id":1,"c":1,"r":1,"team":0,"economy":{"buildings":[],"realms":[{"pop":60,"resources":resources}]}}
	return {"research":[Rules.new_research()],"cities":[city],"ages":[0],"time":10.,"seed":25,"strategyPacingV125":true}

func routes()->void:
	var game:=state()
	var r:Dictionary=game.research[0]
	var catalog:=Catalog.new()
	var available:=0
	var products:={}
	var recipes:={}
	var all:={}
	var branches:={}
	var items:={}
	for id:String in DATA.data.techs:
		var t:Dictionary=DATA.data.techs[id]
		var steps:=Path.route(game,0,id)
		check(Catalog.art(id)!=null,id+" missing image")
		check(Catalog.BRANCHES.has(t.branch),id+" missing branch")
		branches[t.branch]=true
		check(t.points>0,id+" must cost research")
		for parent:String in Path.parents(id)+t.get("oneOf",[]):
			check(DATA.data.techs.has(parent) and DATA.data.techs[parent].age<=t.age,id+" invalid parent "+parent)
			for tempo:String in Rules.TEMPO:
				var settings:={"tempo":tempo}
				check(Rules.research_cost(settings,t)>Rules.research_cost(settings,DATA.data.techs[parent]),id+" must cost more than "+parent+" at "+tempo)
		if int(t.age)<=Rules.MAX_AGE:
			available+=1
			var known:=[]
			check(not steps.is_empty() and steps.back()==id,id+" unreachable")
			for key:String in steps:
				check(Rules.tech_block({"known":known},key)=="",id+" illegal path via "+key)
				known.append(key)
		else:
			check(steps.is_empty() and Path.enqueue(game,0,id).added.is_empty(),id+" preview can be started")
		for kind:String in catalog.buildings[id]:
			items[kind]=true
			check(not catalog.building_line(kind,id).is_empty(),"missing building "+kind)
		for product:String in catalog.market_goods[id]:
			check(not products.has(product) and Catalog.Market.eligible(product,int(t.age)),product+" wrong period")
			products[product]=id
		for product:String in catalog.recipes[id]:
			check(Catalog.good(product) in Catalog.recipe_line(product),"missing recipe "+product)
			recipes[product]=id
		if t.has("portrait") or t.has("finish"):
			check(not Catalog.affected(id).is_empty(),id+" missing applications")
		for kind:String in Catalog.affected(id):
			check(Catalog.Econ.data.buildings.has(kind),"bad beneficiary "+kind)
		for kind:String in t.get("targets",[]):
			check(Catalog.Econ.data.buildings.has(kind),id+" invalid workplace "+kind)
			if t.has("artBuilding"):check(kind in Catalog.affected(id),"missing workplace link "+id)
	check(products.size()==Catalog.Market.DATA.data.goods.size() and recipes.size()==Catalog.Market.LINES.size(),"incomplete trading catalogue")
	for kind:String in catalog.initial:items[kind]=true
	check(Catalog.for_building("house")==["frame_joints","courtyard_drains","tenement_frames","modular_frames"],"housing preview leaked or missing topic")
	check("stagecraft" in Catalog.for_building("theater") and "shared_stories" in Catalog.for_building("story_circle"),"missing venue link")
	check("tannery" in Catalog.affected("hide_dressing") and "hide_dressing" in Catalog.for_building("tannery"),"hide bonus not linked to tannery")
	for kind:String in items:
		for id:String in Catalog.for_building(kind):
			check(DATA.data.techs[id].age<=Rules.MAX_AGE,"preview in inspector")
	var previous:=state()
	previous.ages[0]=1
	previous.research[0].known=["learning","writing","bronze"]
	check(Catalog.name_of("scriptorium") in catalog.building_line("study","learning",previous),"old workshop absent from build menu without explanation")
	check(items.size()==Catalog.Econ.data.buildings.size(),"incomplete building index")
	check("house" in catalog.initial and "house" not in catalog.buildings.stone_tools,"initial housing incorrectly gated")
	check("saw" in catalog.buildings.woodworking and "saw" in catalog.buildings.bronze,"missing age condition")
	check("theater" in catalog.buildings.philosophy and "merchant_house" in catalog.buildings.iron_markets,"city features missing")
	for id:String in Rules.EUREKAS:
		check(not catalog.boost(id,r).is_empty(),"missing discovery hint "+id)
	var atlas:Image=Catalog.Portraits.get_image("house").atlas.get_image()
	for kind:String in items:
		var texture:=Catalog.Portraits.get_image(kind)
		check(texture!=null and atlas.get_region(texture.region).get_used_rect().has_area(),"empty portrait "+kind)
	for age in 7:
		var ids:=catalog.filter_ids(age,"","",r)
		for id:String in ids:all[id]=true
		for width in [1,2,3,4,5]:
			var g:=Layout.layout(DATA.data.techs,ids,Catalog.AGE_NAMES,DATA.data.era_ids,width)
			var occupied:={}
			for id:String in ids:
				var pos:Dictionary=g.positions[id]
				var cell:=Vector2(pos.x,pos.y)
				check(not occupied.has(cell) and pos.x>=0 and pos.y>=0 and pos.x+Layout.NODE_W<=g.width and pos.y+Layout.NODE_H<=g.height,"bad layout "+id)
				occupied[cell]=true
			for edge:Dictionary in g.edges:
				check(g.positions[edge.from].x<g.positions[edge.to].x,"inverted link")
	for rows in [1,2,4,7]:
		var full:=catalog.filter_ids(0,"timeline","",r)
		var g:=Layout.layout(DATA.data.techs,full,Catalog.AGE_NAMES,DATA.data.era_ids,rows)
		check(g.bands.size()==7 and g.positions.size()==DATA.data.techs.size(),"incomplete timeline")
		var last_price:=0.
		var column:=-1.
		var column_max:=0.
		for key:String in g.positions:
			var price:=Rules.base_cost(DATA.data.techs[key])
			if g.positions[key].x!=column:
				column=g.positions[key].x
				last_price=column_max
			check(price>=last_price,"timeline moves back to a cheaper topic at "+key)
			column_max=maxf(column_max,price)
		var last:=-1.
		for band:Dictionary in g.bands:
			check(band.start>last and band.end>band.start,"age order")
			last=band.end
		for edge:Dictionary in g.edges:
			var points:PackedVector2Array=edge.points
			var direct:=true
			var clear:=true
			for i in range(1,points.size()):
				if points[i-1].x>points[i].x:direct=false
				for key:String in g.positions:
					var item:Dictionary=g.positions[key]
					var box:=Rect2(item.x+1,item.y+1,Layout.NODE_W-2,Layout.NODE_H-2)
					if box.intersects(Rect2(points[i-1],points[i]-points[i-1]).abs(),true):
						clear=false
						break
			check(direct and clear,"route crosses card or goes backwards "+edge.from+" "+edge.to)
	check(all.size()==DATA.data.techs.size() and available==DATA.data.techs.size() and branches.size()==8,"unexpected coverage")
	check(r.known.is_empty() and r.active==null and r.queue.is_empty(),"planning changed game state")
	for lang in ["en","et"]:
		TranslationServer.set_locale(lang)
		check("tenement_frames" in catalog.filter_ids(0,"","upper" if lang=="en" else "ülakorrus",r),"translated search "+lang)
		check(Catalog.site_requirement("mine")==("Iron ore" if lang=="en" else "Rauamaak"),"deposit "+lang)
		check(Catalog.title("stone_tools")==("Stone tools" if lang=="en" else "Kivitööriistad"),"legacy names "+lang)
		check("philosophy" in catalog.filter_ids(0,"","theater" if lang=="en" else "teater",r),"venue lookup "+lang)
		for pair in [["mead","mõdu","bronze"],["cotton cloth","puuvillakangas","iron"],["wool cloth","villane kangas","loom_weights"],["tanned hide","pargitud nahk","hide_dressing"],["honey","mesi","stone_tools"]]:
			check(pair[2] in catalog.filter_ids(0,"",pair[0] if lang=="en" else pair[1],r),"market search "+lang+" "+str(pair))
	print("INDEX ",all.size()," topics, ",available," playable, ",items.size()," buildings")

func historical_weights()->void:
	var previous:=0
	var last_count:=0
	for age in DATA.data.ageGoals.size():
		var seen:={}
		var goal:=int(DATA.data.ageGoals[age])
		var topics:Array=Rules.age_topics[age]
		check(goal>previous and topics.size()>goal and topics.size()>last_count,"no room for player choice in age "+str(age))
		last_count=topics.size()
		previous=goal
		for id:String in topics:
			var t:Dictionary=DATA.data.techs[id]
			check(t.importance in [1.,2.,3.,4.,5.],"historical rank "+id)
			seen[t.importance]=true
			for kind:String in t.get("targets",[])+t.get("buildTargets",[]):
				if not t.has("turns"):
					check(Catalog.Build.data.age[kind]<=age,"beneficiary out of period "+id)
					check(t.has("workBonus") or t.has("buildBonus"),"missing benefit "+id)
		check(seen.size()==5,"not all ranks used in age "+str(age))
	for id:String in DATA.data.techs:
		var t:Dictionary=DATA.data.techs[id].duplicate()
		var last:=0.
		for rank in range(1,6):
			t.importance=rank
			check(Rules.base_cost(t)>last,"rank has no price effect "+id)
			last=Rules.base_cost(t)
	var game:=state()
	var r:Dictionary=game.research[0]
	r.known=["copper_smelting","copper_tin","stone_crafts"]
	check(not Rules.start_research(game,0,"bronze").has("ok"),"old short route bypassed breadth")
	# Skip rope making, including all its dependants. The bronze route
	# must be able to return for earlier prerequisites if it needs them.
	var skipped:=["ropes","archery","nets_traps","hide_dressing","bone_needles","bast_fibre_cordage"]
	r.known=Rules.age_topics[0].filter(func(key):return key not in skipped)
	check(Rules.tech_block(r,"bronze").is_empty(),"alternative stone selection rejected")
	r.known.append("bronze")
	var steps:=Path.route(game,0,"iron")
	check(not steps.is_empty() and steps.back()=="iron","a skipped branch blocked a subsequent age")
	for id:String in steps:
		check(Rules.tech_block(r,id).is_empty(),"invalid projected choice "+id)
		r.known.append(id)
	check(Rules.age_count(r.known,1)==int(DATA.data.ageGoals[1]),"counted transition or older topics")
	# A knowledgeable city can advance immediately. No time-based gate.
	game.ages[0]=1
	r.known.erase("iron")
	check(AI.find_goal(r,"iron",{})=="iron" and AI.goals(game,0,false).has("iron"),"AI still has a minimum age duration")
	check(Rules.start_research(game,0,"iron").has("ok"),"ready gate unavailable")
	r.progress.iron=DATA.data.techs.iron.points*.4
	r.pointScale=1
	r.known=["bronze","bronze_crafts","copper_smelting"]
	Rules.restore_progress(game)
	Rules.restore_progress(game)
	check(is_equal_approx(r.progress.iron,Rules.research_cost(game,DATA.data.techs.iron)*.4),"point-scale save migrated more than once")
	check(Rules.tech_block(r,"iron").is_empty(),"existing era project blocked on load")
	r.known=["polished_stone_axes","scribal_word_lists","aqueducts"]
	check(is_equal_approx(Production.productivity(game,0,"lumber"),1.04),"new workshop output")
	check(is_equal_approx(Effects.building_rate(r.known,{"type":"scriptorium"}),1.05) and is_equal_approx(Effects.building_rate(r.known,{"type":"well"}),1.05),"education and water construction effects")

func queues()->void:
	var game:=state()
	var r:Dictionary=game.research[0]
	r.progress.agriculture=Rules.research_cost(game,DATA.data.techs.agriculture)-1.
	check("agriculture" in Path.route(game,0,"settlement"),"ignored cheaper partial alternative")
	var todo:=Path.enqueue(game,0,"tenement_frames")
	check(todo.added.size()==5 and r.queue.size()==4 and r.active!=null,"five slots")
	var current:=JSON.stringify(r)
	check(Path.enqueue(game,0,"stagecraft").added.is_empty() and JSON.stringify(r)==current,"full queue was overwritten")
	r.paused=true
	var copy:Dictionary=JSON.parse_string(JSON.stringify(game))
	Rules.tick_research(copy,300.)
	check(copy.research[0].known.is_empty() and copy.research[0].queue==r.queue,"pause or save lost the plan")
	r.paused=false
	r.autoContinue=true
	while "tenement_frames" not in r.known and game.time<50000:
		Path.enqueue(game,0,"tenement_frames")
		game.time+=2000.
		Rules.tick_research(game,2000.)
	check(game.ages[0]==2 and "tenement_frames" in r.known,"failed to finish route")
	var stock:Dictionary=game.cities[0].economy.realms[0].resources
	check(stock.wood==65. and stock.plank==50. and stock.stone==25. and stock.bread==55.,"materials charged incorrectly")
	game=state()
	r=game.research[0]
	Rules.start_research(game,0,"stone_tools")
	check(Rules.queue_research(game,0,"woodworking").has("ok"),"active parent")
	Rules.queue_research(game,0,"stone_crafts")
	Rules.queue_research(game,0,"hunting")
	r.progress.stone_tools=3.
	Rules.start_research(game,0,"fishing")
	check(r.queue==["hunting"] and r.progress.stone_tools==3.,"orphaned queue")
	r.known=Path.route(state(),0,"bronze")
	r.known.pop_back()
	r.queue=[]
	Rules.start_research(game,0,"bronze")
	var vault:Dictionary=game.cities[0].economy.realms[0].resources
	vault.wood=0.
	Rules.tick_research(game,1000.)
	check(game.ages[0]==0 and r.ageWait.id=="bronze" and vault.stone==100.,"unpaid era")
	vault.wood=35.
	Rules.tick_research(game,1.)
	check(game.ages[0]==1 and r.ageWait==null and vault.wood==0.,"era did not resume")

func discovery_points()->void:
	var game:=state()
	var r:Dictionary=game.research[0]
	var capital:Dictionary=game.cities[0]
	capital.economy.realms[0].pop=10
	var village:=capital.duplicate(true)
	village.economy.realms[0].pop=5
	var rival:=village.duplicate(true)
	rival.team=1
	rival.economy.realms.push_front({})
	game.cities.append_array([village,rival,{"team":0,"districtOf":1,"economy":capital.economy}])
	game.research.append(Rules.new_research())
	check(Rules.science_rate(game,0)==7.5 and Rules.science_rate(game,1)==2.5,"count each team's residents once")
	var school:={"type":"scriptorium","ready":true,"hp":100.}
	var library:={"type":"library","ready":true,"hp":100.}
	var study:={"type":"study","ready":true,"hp":100.}
	capital.economy.buildings=[study]
	check(Rules.science_rate(game,0)==8.75,"oral instruction")
	capital.economy.buildings.append(school)
	r.known=["writing","literacy"]
	check(Rules.science_rate(game,0)==12.5,"scribal school replaces the hut in one town")
	capital.districts={"port":{"economy":{"buildings":[library]}}}
	check(Rules.science_rate(game,0)==17.5 and Rules.city_science(capital,r.known).total==15.,"school and district library")
	capital.economy.buildings.append_array([school.duplicate(),library.duplicate(),{"type":"school","ready":true,"hp":1.}])
	check(Rules.science_rate(game,0)==17.5 and Rules.city_science(capital).institutions==2,"no duplicate roles")
	capital.economy.buildings=[]
	for pair:Array in [["disabled",true],["ready",false],["hp",0.],["virtual",true]]:
		var old:Variant=library.get(pair[0])
		library[pair[0]]=pair[1]
		check(Rules.science_rate(game,0)==7.5,"invalid library "+pair[0])
		library[pair[0]]=old
	check(Rules.science_rate(game,0)==10.,"library works independently")
	r.known.append_array(["guided_practice","apprenticeship","scholarly_debate"])
	check(is_equal_approx(Rules.science_rate(game,0),14.) and Rules.science_rate(game,1)==2.5,"national bonus applies only to own cities")
	for pair:Array in [["study",0],["scriptorium",1],["library",1],["academy",2],["school",3],["university",3],["public_school",5]]:
		var key:String=pair[0]
		check(Catalog.Build.data.age[key]==pair[1] and DATA.data.techs[DATA.data.build_tech[key]].age==pair[1],"historical gate "+key)
	game.ages[0]=2
	r.known.append("philosophy")
	check(Catalog.Placement.Availability.building_successor(game,0,"scriptorium")==null,"academy must not prevent a new city building a school")

func rate_after_loading()->void:
	var game:=state()
	game.cities[0].economy.realms[0].pop=5
	var r:Dictionary=game.research[0]
	r.active="stone_tools"
	r.progress.stone_tools=1.
	r.rate=5. # Previously stored points per minute.
	Rules.restore_progress(game)
	check(r.progress.stone_tools==1.,"Changing the research pace must retain existing points")
	game.time+=60.
	Rules.tick_research(game,60.)
	check(r.progress.stone_tools==3.5 and r.rate==2.5,"Five residents earn 2.5 new points in a minute")
	r.paused=true
	game.time+=60.
	Rules.tick_research(game,60.)
	check(r.progress.stone_tools==3.5,"Paused research must not accumulate points")

func timing_and_saves()->void:
	var game:=state()
	var r:Dictionary=game.research[0]
	game.cities[0].economy.realms[0].pop=6
	r.autoContinue=true
	r.known=Path.route(game,0,"guided_practice")
	r.known.pop_back()
	check(Rules.start_research(game,0,"guided_practice").has("ok") and Rules.queue_research(game,0,"fire_use").has("ok"),"prepare speed boost")
	r.progress.guided_practice=Rules.research_cost(game,DATA.data.techs.guided_practice)-1.5
	var small:=game.duplicate(true)
	game.time+=60.
	Rules.tick_research(game,60.)
	for step in 60:
		small.time+=1.
		Rules.tick_research(small,1.)
	check(r.active=="fire_use" and is_equal_approx(r.progress.get("fire_use",0.),1.65) and is_equal_approx(r.rate,3.3),"mid-tick discovery changes rate")
	check(is_equal_approx(small.research[0].progress.get("fire_use",0.),r.progress.get("fire_use",0.)) and is_equal_approx(r.completed[0].time,40.),"timing depends on tick size")
	for paced:bool in [false,true]:
		var old:=state()
		old.tempo="fast"
		old.strategyPacingV125=paced
		var legacy:Dictionary=old.research[0]
		legacy.erase("pointScale")
		legacy.active="bronze"
		legacy.ageWait={"id":"bronze","missing":{"wood":5}}
		for key:String in ["bronze","writing","iron"]:
			var t:Dictionary=DATA.data.techs[key]
			legacy.progress[key]=t.turns*7.*(GrowthBalance.knowledge_cost_factor(int(t.age)) if paced else 1.)*(1. if key=="bronze" else .4)
		Rules.restore_progress(old)
		Rules.restore_progress(old)
		check(legacy.ageWait.id=="bronze" and legacy.active=="bronze","lost payment on load")
		for key:String in legacy.progress:
			check(is_equal_approx(legacy.progress[key]/Rules.research_cost(old,DATA.data.techs[key]),1. if key=="bronze" else .4),"legacy progress changed "+key)

func bonuses()->void:
	var game:=state()
	var r:Dictionary=game.research[0]
	var town:Dictionary=game.cities[0]
	var venue:={"type":"story_circle","assigned":1,"hp":10,"ready":true}
	town.economy.buildings=[venue,venue.duplicate()]
	town.districts={"a":{"economy":{"buildings":[{"type":"theater","ready":true,"assigned":1,"hp":10}]}}}
	r.known=["stagecraft","shared_stories"]
	check(is_equal_approx(Rules.science_rate(game,0),30.*1.06*1.08),"duplicated venue or skipped district")
	venue.disabled=true
	town.economy.buildings=[venue]
	check(is_equal_approx(Rules.science_rate(game,0),Rules.city_science(town,r.known).total) and is_equal_approx(Rules.science_rate(game,0),32.4),"disabled venue or incorrect city total")
	r.known=["frame_joints","courtyard_drains","tenement_frames"]
	var cottage:={"type":"house"}
	var tenement:={"type":"house","houseDesignV354":{"upper":{"rooms":[{}]}}}
	check(is_equal_approx(Effects.building_rate(r.known,cottage),1.16),"ground floor")
	check(is_equal_approx(Effects.building_rate(r.known,tenement),1.31),"extra storey")
	r.known.append("modular_frames")
	check(is_equal_approx(Effects.building_rate(r.known,cottage),1.26) and is_equal_approx(Effects.building_rate(r.known,tenement),1.41),"Industrial factory-cut frames add ten percent to both house types")
	check(Effects.building_rate(r.known,{"type":"study"})==1.,"construction bonus leaked")
	r.known=["dye_baths","loom_weights","hide_dressing","warehouse_tallies","market_stalls"]
	check(is_equal_approx(Production.productivity(game,0,"weaver"),1.22) and is_equal_approx(Effects.textile_rate(r.known,"weaver"),1.22),"two weaving pipelines disagree")
	check(Effects.storage(r.known)==28. and Effects.storage([])==0.,"exchange space")
	var world:=MarketWorld.new()
	town.exchange={"family":"1"}
	town.familyAccounts={"1":{"gold":5.}}
	town.economy.buildings=[{"type":"merchant_house","ownerFamily":"1","ready":true,"assigned":1.,"hp":1.}]
	check(Exchange.establish(world,town,2) and town.exchange.capacity==32.,"basic store")
	check(Exchange.establish(world,town,2,r.known) and town.exchange.capacity==60.,"storage upgrade")
	check(Exchange.establish(world,town,2,r.known) and town.exchange.capacity==60.,"storage bonus accumulated")
	var stock:Dictionary=town.economy.realms[0].resources
	stock.raw_hide=15.
	Cloth.tick(town,1,60.,[{"type":"tannery","assigned":1.,"ready":true,"hp":1.}],false,Callable(),{},60.,r.known)
	check(is_equal_approx(stock.tanned_hide,4.5*1.15) and stock.raw_hide<15. and stock.wood<100.,"tanner bonus or recipe inputs")

func rivals()->void:
	for seed_id in 3:
		var game:=state()
		game.seed=seed_id
		var city:Dictionary=game.cities[0]
		city.team=1
		city.economy.realms.push_front({})
		game.ages.push_front(0)
		game.research.push_front(Rules.new_research())
		var r:Dictionary=game.research[1]
		for kind in ["tailor","house","story_circle","market","mason","weaver","vegetable_garden"]:
			city.economy.buildings.append({"type":kind,"assigned":1,"ready":true,"hp":1.})
		city.economy.realms[1].resources.merge({"plank":500.,"iron":200.,"steel":50.,"machines":25.},true)
		for step in DATA.data.techs.size()+5:
			var topic=AI.plan(game,1,seed_id==2)
			if topic==null:break
			# One AI decision per topic. Modern projects can take this
			# 60-person town longer than the old fixed 3,000-second step.
			var rate:=Rules.science_rate(game,1)
			if rate<=0.:break
			var seconds:=1.+Rules.research_cost(game,DATA.data.techs[topic])*60./rate
			game.time+=seconds
			Rules.tick_research(game,seconds)
		check(r.known.size()==DATA.data.techs.size() and game.ages[1]==Rules.MAX_AGE and game.research[0].known.is_empty(),"AI missed playable topics "+str(seed_id)+" learned "+str(r.known.size()))

func _initialize()->void:
	routes()
	historical_weights()
	queues()
	discovery_points()
	rate_after_loading()
	timing_and_saves()
	bonuses()
	rivals()
	print("RESEARCH_TREE ",count," checks · ",failed," failures")
	quit(1 if failed>0 else 0)
