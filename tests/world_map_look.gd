extends SceneTree
## The campaign map draws a town with the plan of its detail map, only larger.

const Layout=preload("res://scripts/world_city_layout.gd")
const Towns=preload("res://scripts/world_towns.gd")
const Plan=preload("res://scripts/world_town_plan.gd")
const Territory=preload("res://scripts/world_territory.gd")
const Cursor=preload("res://scripts/world_cursor.gd")
const Vegetation=preload("res://scripts/world_vegetation.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
var failed:=0

func check(ok: bool,text: String) -> void:
	print(("PASS " if ok else "FAIL ")+text)
	if not ok:failed+=1

func _initialize() -> void:
	var town: Array=[]
	for spot in [["hall",0,0],["house",16,2],["house",-14,9],["house",12,-15],["well",-6,-8],["farm",60,-20]]:
		town.append({"type":spot[0],"x":float(spot[1]),"z":float(spot[2]),"hp":100.0,"ready":true})
	town.append({"type":"field","x":70.0,"z":20.0,"width":30.0,"depth":20.0,"hp":100.0,"ready":true})
	for i in 10:
		var turn:=i*TAU/10.0
		town.append({"type":"palisade","x":cos(turn)*34.0,"z":sin(turn)*34.0,"hp":100.0,"ready":true,"wallAngleV175":-turn+PI/2,"fortificationEra":1})
	for item:Dictionary in Layout.layout(town,1).list:
		if not is_equal_approx(item.x,item.building.x/4.5) or not is_equal_approx(item.z,item.building.z/3.9):check(false,"True place of "+item.building.type)
	check(Layout.layout(town,1).scale==1.0,"The plan keeps the distances of the detail map")

	var ground:=func(p):return p.x*.05
	var root:=Layout.build(town,Vector3.ZERO,ground,Vector2i.ZERO,1)
	get_root().add_child(root)
	var anchors: Array=[]
	for child in root.get_children():anchors.append_array(Array(child.get_meta("atlas_anchors")))
	var placed:=anchors.size()>=town.size()-1
	for b:Dictionary in town:
		if b.type=="field":continue
		placed=placed and anchors.any(func(p):return Vector2(p.x,p.z).distance_to(Vector2(b.x/4.5,b.z/3.9)*.04)<.0001)
	check(placed,"Every building stands on its place of the detail map")
	var house:=Transform3D(Basis.from_scale(Vector3(.01,.02,.01)),Vector3(.1,.2,.3));var spot:=Vector3(.1,.2,.28)
	var grown:=Layout.posed(house,spot,Vector3(.25,.4,.7),2.5,1.8,1.0,3.0)
	check(grown.basis.get_scale().is_equal_approx(Vector3(.045,.09,.045)) and grown.origin.is_equal_approx(Vector3(.25,.4,.79)),"A building grows about its own place")
	var wall:=Layout.posed(house,spot,spot,2.5,-1.7,1.0,3.0).basis.get_scale()
	check(is_equal_approx(wall.x,.025) and is_equal_approx(wall.y,.085),"A curtain wall gains height only, so it stays closed")
	check(Layout.posed(house,spot,spot,1.0,2.4,0.0,3.0).is_equal_approx(house),"Close to the ground a building has its true size")
	Layout.pose(root,2.5,Vector2(10,0),1.0,3.0,Vector3.ZERO,ground)
	var room:=Layout.growth(town,1);var free:=true
	for a:Dictionary in town:
		for b:Dictionary in town:
			if is_same(a,b) or a.type in ["field","palisade"] or b.type in ["field","palisade"]:continue
			var reach:=(Layout.map_size(a.type,1)*float(room[Layout.key_of(a)])+Layout.map_size(b.type,1)*float(room[Layout.key_of(b)]))*.43
			free=free and reach<=Vector2(a.x-b.x,a.z-b.z).length()*1.01 or is_equal_approx(float(room[Layout.key_of(a)]),1.0)
	check(free,"Larger houses do not grow into each other")

	var place:={"reach":3.0,"far":.8,"shift":Vector2(9,0)};var last:=0.0;var rising:=true
	for zoom in range(4,200):
		var amount:=float(Towns.stretch(place,zoom).scale);rising=rising and amount>=last-.0001;last=amount
	check(rising and is_equal_approx(Towns.stretch(place,4.0).scale,1.0),"The scale rises evenly from the true size")
	check(Towns.band_visible(0,150.0) and Towns.band_visible(2,8.0) and not Towns.band_visible(2,12.0),"Trees leave only while streets cover them")
	check(Vegetation.growth_at(5.0)==1.0 and Vegetation.growth_at(60.0)>1.5,"Woods stay visible from afar")

	# One straight worn street, 219 cells per row as in the saved inland town.
	var bounds:=Rect2i(-109,-94,219,189);var heat:Dictionary={}
	for x in range(-40,-20):heat[str((60+94)*219+x+109)]=80.0
	var picture:=Plan.paint(Plan.describe(town,{"heat":heat,"heatLast":{}},bounds,1,"city",0.0))
	var at:=func(x,z):return picture.get_pixelv(Vector2i(Plan.at(x,z).round()))
	check(at.call(-30,60).a>.86 and at.call(-30,75).a<.1,"Worn streets are painted where people walk")
	check(at.call(70,20).a>.75 and at.call(70,40).a<.3,"A field has its true place and size")
	check(at.call(0,0).a>.85 and at.call(18,-22).a>.3 and at.call(-100,-100).a==0.0,"The square, the court and the open country differ")
	check(picture.has_mipmaps(),"The plan stays calm from afar")

	var cells: Array=[];cells.resize(Grid.COLS*Grid.ROWS);cells.fill({"land":true})
	cells[10*Grid.COLS+12]={"land":false}
	var owned:={"11:10":{"team":0},"30:30":{"team":2}}
	var realm:=Territory.image(owned,{"11:10":true},false,cells)
	check(realm.get_pixel(11,10).a==1.0 and realm.get_pixel(12,10).a==1.0 and realm.get_pixel(10,10).a==0.0,"A realm reaches over its own shore")
	check(realm.get_pixel(30,30).a==0.0,"Undiscovered realms stay hidden")
	check(Cursor.clock(125.4)=="2:05" and Cursor.clock(3.0)=="0:03","March times are readable")
	print("world_map_look: %d failed"%failed)
	quit(1 if failed else 0)
