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
	var city:={"team":0,"economy":{"buildings":[],"realms":[{"pop":60,"resources":resources}]}}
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
		check(t.turns>0,id+" must cost research")
		for parent:String in Path.parents(id)+t.get("oneOf",[]):
			check(DATA.data.techs.has(parent) and DATA.data.techs[parent].age<=t.age,id+" invalid parent "+parent)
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
	check(products.size()==Catalog.Market.DATA.data.goods.size() and recipes.size()==Catalog.Market.LINES.size(),"incomplete trading catalogue")
	for kind:String in catalog.initial:items[kind]=true
	check(Catalog.for_building("house")==["frame_joints","courtyard_drains","tenement_frames"],"housing preview leaked or missing topic")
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
	check(all.size()==DATA.data.techs.size() and available==78 and branches.size()==8,"unexpected coverage")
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

func bonuses()->void:
	var game:=state()
	var r:Dictionary=game.research[0]
	var town:Dictionary=game.cities[0]
	var venue:={"type":"story_circle","assigned":1,"hp":10,"ready":true}
	town.economy.buildings=[venue,venue.duplicate()]
	town.districts={"a":{"economy":{"buildings":[{"type":"theater","ready":true,"assigned":1,"hp":10}]}}}
	r.known=["stagecraft","shared_stories"]
	check(is_equal_approx(Rules.science_rate(game,0),60.*1.06*1.08),"duplicated venue or skipped district")
	venue.disabled=true
	town.economy.buildings=[venue]
	check(is_equal_approx(Rules.science_rate(game,0),Rules.city_science(town,r.known).total) and is_equal_approx(Rules.science_rate(game,0),64.8),"disabled venue or incorrect city total")
	r.known=["frame_joints","courtyard_drains","tenement_frames"]
	check(is_equal_approx(Effects.building_rate(r.known,{"type":"house"}),1.16),"ground floor")
	check(is_equal_approx(Effects.building_rate(r.known,{"type":"house","houseDesignV354":{"upper":{"rooms":[{}]}}}),1.31),"extra storey")
	check(Effects.building_rate(r.known,{"type":"study"})==1.,"construction bonus leaked")
	r.known=["dye_baths","loom_weights","hide_dressing","warehouse_tallies","market_stalls"]
	check(is_equal_approx(Production.productivity(game,0,"weaver"),1.22) and is_equal_approx(Effects.textile_rate(r.known,"weaver"),1.22),"two weaving pipelines disagree")
	check(Effects.storage(r.known)==28. and Effects.storage([])==0.,"exchange space")
	var world:=MarketWorld.new()
	town.exchange={"family":"1"}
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
		for step in 90:
			game.time+=10000.
			var topic=AI.plan(game,1,seed_id==2)
			if topic==null:break
			Rules.tick_research(game,3000.)
		check(r.known.size()==78 and game.ages[1]==2 and game.research[0].known.is_empty(),"AI missed playable topics "+str(seed_id)+" learned "+str(r.known.size()))

func _initialize()->void:
	routes()
	queues()
	bonuses()
	rivals()
	print("RESEARCH_TREE ",count," checks · ",failed," failures")
	quit(1 if failed>0 else 0)
