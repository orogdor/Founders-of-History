extends SceneTree

const Waterfront=preload("res://scripts/waterfront.gd")
const Ocean=preload("res://scripts/detail_ocean.gd")
const Elevation=preload("res://scripts/visual_elevation.gd")
const Raids=preload("res://scripts/world_raids.gd")
const Canopy=preload("res://scripts/battle_canopy.gd")
var failures:=0
var checks:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func harbor()->void:
	var dock:={"type":"dock","hp":410,"ready":true,"x":42.1578,"z":91.28425,"shoreAngle":-2.93051}
	var town:={"c":14,"r":44,"economy":{"buildings":[dock]}}
	var cell:=Vector2i(14,44)
	var here:=Waterfront.pools_for_tile([town],cell)
	var south:=Waterfront.pools_for_tile([town],cell+Vector2i.DOWN)
	check(here.size()==1 and south.size()==1,"Both tiles carry the harbor channel")
	if here.size()==1 and south.size()==1:
		for i in 2:
			check(here[0][i].is_equal_approx(south[0][i]+Vector2(0,195)),"Channel endpoints coincide")
	check(Waterfront.pools_for_tile([town],cell+Vector2i.RIGHT).is_empty(),"No distant stroke")
	var mat:=ShaderMaterial.new()
	mat.shader=Ocean.SHADER
	Ocean.dredge(mat,south)
	check(mat.get_shader_parameter("pool_count")==1,"One stroke uploaded")
	dock.hp=0
	Ocean.dredge(mat,Waterfront.pools_for_tile([town],cell+Vector2i.DOWN))
	check(mat.get_shader_parameter("pool_count")==0,"Destroyed dock clears neighbouring water")
	dock.hp=1;dock.x=-105.;dock.z=-91.;dock.shoreAngle=.8
	var capital:={"c":15,"r":45,"districts":{"14:44":town},"economy":{"buildings":[]}}
	for delta in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.UP,Vector2i(-1,-1)]:
		check(Waterfront.pools_for_tile([capital],cell+delta).size()==1,"Corner of a district feeds all four tiles")
	dock.riverBankV276=true
	check(Waterfront.pools_for_tile([capital],cell).is_empty(),"River dock does not tint the sea")

func coast()->void:
	check(is_equal_approx(Elevation.coast_profile(.70),.70),"Sea level unchanged")
	check(Elevation.coast_profile(1.70)>2.20 and Elevation.coast_profile(-.30)<-.80,"Steeper from both sides")
	var previous:=-12.
	for i in range(-100,101):
		var h:=i*.1
		var shaped:=Elevation.coast_profile(h)
		check(shaped>previous,"No inverted or level shelf")
		if absf(h-.7)>7.:check(is_equal_approx(h,shaped),"High and deep terrain unchanged")
		previous=shaped

func raids()->void:
	var site:={"districtOf":3,"c":31,"r":47,"economy":{"buildings":[]}}
	var town:={"name":"Kääpa","id":3,"c":31,"r":46,"districts":{"31:47":site}}
	var label:=Raids.raid_label(town,site)
	check("(32, 48)" in label and not "village" in label,"Map coordinates and district type")
	check(Raids.raid_label(town,town)=="Kääpa","City target unchanged")
	var entry:={"text":"Battle at Kääpa nearby village (31, 47): your soldiers meet the raiding band.","c":31,"r":47}
	var event:=entry.duplicate()
	var state:={"cities":[town],"townNoticeBoardV1":{"items":[entry]},"events":[event]}
	Raids.restore_labels(state)
	Raids.restore_labels(state)
	check(label in entry.text and entry.text==event.text,"Saved texts repaired once")
	check(entry.c==31 and entry.r==47,"Show on map retains simulation coordinates")
	var homes:={"type":"house","ready":true,"hp":100}
	site.r=49;site.village={};site.economy.buildings=[homes,homes.duplicate()]
	check("Village" in Raids.raid_label(town,site),"A real village keeps its type")

func sight()->void:
	var camera:=Camera3D.new()
	root.add_child(camera)
	var man:=Node3D.new()
	root.add_child(man)
	var mask:=Canopy.new()
	man.position=Vector3(0,-1.12,-17)
	mask.update(camera,{"man":man},.1)
	check(mask.image.get_pixel(128,72).r>17.,"Foreground mask reaches fighter depth")
	check(mask.image.get_pixel(0,0).r==0.,"Trees away from combat are untouched")
	camera.position.x=30
	mask.update(camera,{"man":man},.001)
	check(mask.image.get_pixel(128,72).r==0.,"Camera motion clears old mask immediately")
	var tree:=ShaderMaterial.new()
	tree.shader=preload("res://scripts/painted_tree.gdshader")
	var local:=mask.material_for(tree)
	check(local!=tree and local==mask.material_for(tree) and local.get_shader_parameter("battle_cutaway"),"One battle override per species")
	check(not tree.get_shader_parameter("battle_cutaway"),"Town material unchanged")
	man.free()
	camera.free()

func run()->void:
	harbor()
	coast()
	raids()
	sight()
	print("HARBOR_SIGHTLINES checks=",checks," failures=",failures)
	quit(1 if failures>0 else 0)
