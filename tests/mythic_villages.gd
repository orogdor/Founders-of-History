extends SceneTree

const Rules=preload("res://scripts/mythic_rules.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Water=preload("res://scripts/mythic_water.gd")
const Habitats=preload("res://scripts/mythic_habitats.gd")
const Village=preload("res://scripts/mythic_village_life.gd")
const Plan=preload("res://scripts/mythic_village_plan.gd")

var checks:=0
var failures:=0
func check(ok: bool, message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(message)

func fixture(wet: bool) -> Array:
	var result: Array=[]
	for r in 44:
		for c in 60:
			var land:=c>=3 and (not wet or r<15 or r>19 or c<40 or c>44)
			result.append({"c":c,"r":r,"land":land,"mountain":false,"river":wet and c in [22,33] and r>2,"h":7.5 if wet and c>=32 else 13.,"biome":"forest" if c<=30 else "plains"})
	return result

func game() -> Dictionary:
	return {"seed":3141,"ages":[1,1],"time":0.,"cities":[],"armies":[],"landmarks":[],"explored":[{},{}],"settlers":[]}

func geometry(site: Dictionary) -> void:
	var model:=Habitats.build(site,true)
	var roles:={}
	for node in model.get_children():
		var role:=str(node.get_meta("village_role",""))
		if role.is_empty():continue
		roles[role]=int(roles.get(role,0))+1
		var m:=node.get_child(0) as MeshInstance3D
		check(m!=null and m.mesh.get_surface_count()>0 and m.get_aabb().size.length()>0.,"%s/%s has no baked world geometry"%[site.kind,role])
		check(node.get_meta("ground_home",false),"Village buildings do not terrain-snap")
	for role: String in ["hall","food","materials","craft","water"]:check(int(roles.get(role,0))==1,"%s missing %s"%[site.kind,role])
	check(roles.get("home",0)==3,"Village does not have separately modelled houses")
	var layout:=Plan.layout(site)
	for plot in layout.plots:check(Vector2(plot.at).distance_to(Vector2(layout.fire))>float(layout.seat)+2.,"A building occupies the public square")
	var last:=0
	for t in range(0,1440,15):
		for i in site.members.size():
			var person:=Village.plan(site,i,float(t))
			if person.act=="craft":
				check(person.face==layout.craft and person.goal.distance_to(layout.craft)<1.6,"Craftsperson worked away from the workshop")
				last|=1
			if person.act=="fetch":
				# kohal ammutab (scoop, ämber käes) või valab vee välja (pour); teel kannab ämbrit
				check(person.clip in ["scoop","pour"],"Water runner did not carry a load")
				last|=2
	check(last==3,"Missing worker/water runner in daily routine")
	model.free()

func _initialize()->void:
	Grid.set_size(Vector2i(60,44))
	var grid:=fixture(true);Water.classify_lakes(grid)
	check(Water.source_kind(Water.at(grid,Vector2i(1,20))).is_empty(),"Sea classified as drinking water")
	check(Water.source_kind(Water.at(grid,Vector2i(41,17)))=="lake","Enclosed lake not classified")
	check(Water.bank(grid,Vector2i(39,17)).get("kind","")=="lake","Couldn't reach lake from bordering land")
	check(Water.bank(grid,Vector2i(21,17)).get("kind","")=="river","Couldn't reach river from bank")
	check(Water.nearest(grid,Vector2i(17,17)).is_empty(),"Long-haul water erroneously treated as near")
	check(Water.nearest(grid,Vector2i(18,17)).walk==3,"Old village with walkable bank didn't get a water route")
	for r in 44:Water.at(grid,Vector2i(20,r)).mountain=true
	check(Water.nearest(grid,Vector2i(18,17)).is_empty(),"Water path crosses mountains")
	for r in 44:Water.at(grid,Vector2i(20,r)).mountain=false
	var wet:=game();Rules.ensure(wet,grid,[])
	var seen:={}
	for s: Dictionary in wet.mythicWorld.sites:
		if not Water.tribe(s.kind):continue
		seen[s.kind]=true
		check(not s.waterSource.is_empty() and int(s.waterSource.walk)==0,"New settlement spawned away from a freshwater bank")
	check(seen.has("orc") and seen.has("goblin"),"Suitable shore didn't spawn both tribes")
	var dry_map:=fixture(false);var dry_world:=game();Rules.ensure(dry_world,dry_map,[])
	check(dry_world.mythicWorld.sites.all(func(s):return not Water.tribe(s.kind)),"Dry/sea-only map spawned a freshwater village")
	var legacy:=Rules.new_site("goblin",10,Vector2i(10,17),3141,1)
	legacy.loot={"wood":2.};legacy.crafts=["orc_tools"];legacy.campStores={"food":8.,"wood":8.}
	legacy.discovered=true
	var state:=game();state.mythicWorld={"sites":[legacy],"raids":[],"time":0.,"clock":0.,"revision":0}
	Rules.ensure(state,grid,[])
	check(legacy.c==10 and legacy.r==17 and legacy.crafts==["orc_tools"] and legacy.loot.wood==2. and legacy.discovered,"Old save lost the village or rewards")
	for t in range(0,121,30):Water.supply(legacy,grid,float(t))
	check(Water.dry(legacy),"An old village with no water did not exhaust its reserve")
	Water.workshop(legacy,200.)
	check(legacy.workshopTools==0. and legacy.campStores.wood==8.,"Workshop produced tools without water")
	var goblin:=Rules.new_site("goblin",11,Vector2i(32,14),3141,1)
	goblin.campStores={"food":8.,"wood":8.}
	Water.sync_site(goblin,grid)
	check(goblin.villageStyle=="stilt","Low wet bank did not choose the stilt dwellings")
	Water.supply(goblin,grid,0.);Water.workshop(goblin,0.)
	check(goblin.waterStore>8. and goblin.workshopTools==1. and goblin.campStores.wood==7.,"Local water did not enable real crafting")
	Water.workshop(goblin,30.)
	check(goblin.workshopTools==1.,"Workshop ignored its production cadence")
	var orc:=Rules.new_site("orc",12,Vector2i(21,14),3141,1)
	Water.sync_site(orc,grid)
	geometry(orc)
	geometry(goblin)
	var sod:=Rules.new_site("goblin",13,Vector2i(21,14),3141,1)
	Water.sync_site(sod,grid)
	check(sod.villageStyle=="sod","Dry river bank did not choose sod roofs")
	geometry(sod)
	print("MYTHIC_VILLAGE_CHECKS=",checks," FAILURES=",failures)
	quit(1 if failures>0 else 0)
