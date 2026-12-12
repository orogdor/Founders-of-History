extends SceneTree
## Exercise real (metre) meshes against the plan, shop and household budget.
const Edit=preload("res://scripts/house_plan_edit.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Properties=preload("res://scripts/city_properties.gd")
const Furniture=preload("res://scripts/domestic_furniture.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Goods=preload("res://data/economy.json")
var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		push_error(message)
		failures+=1

func project(age:int)->Dictionary:
	var home:=Period.get_plan("house@"+str(age)).duplicate(true)
	home.items=[]
	home.rooms=[{"type":"rect","a":{"x":200,"y":110},"b":{"x":740,"y":400}}]
	home.yard=[{"x":50,"y":40},{"x":925,"y":40},{"x":925,"y":660},{"x":50,"y":660}]
	home.inner=[]
	home.openings=[{"type":"door","group":"outer","point":{"x":470,"y":400}}]
	home.fences=[]
	home.lotGate={"x":470,"y":660}
	home.erase("upper")
	home.erase("stairs")
	return home

func _initialize()->void:
	var model:=Model.new()
	var available:=[]
	for age in 7:
		var plan:=project(age) if age else Period.get_plan("house")
		var n:=0
		for kind:String in Furniture.INDOORS+Furniture.OUTDOORS:
			if kind not in Edit.item_options(plan):continue
			n+=1
			if kind not in available:available.append(kind)
			var costs:=Properties.item_cost(kind)
			for key:String in costs:
				check(key in Goods.data.material_keys and costs[key]>0,"Stock "+key)
			var prop:=Furniture.create(kind)
			var dims:Array=Edit.Catalog.data.itemSizes[kind]
			var box:=prop.get_aabb()
			check(box.size.x>0 and box.size.z>0 and box.position.is_finite(),kind+" mesh")
			check(maxf(absf(box.position.x),absf(box.end.x))*146.<=dims[0] and maxf(absf(box.position.z),absf(box.end.z))*146.<=dims[1],kind+" extends beyond editor icon")
			var copy:=Furniture.create(kind)
			check(copy.mesh==prop.mesh,kind+" should share the same mesh")
			copy.free()
			prop.free()
			check(ResourceLoader.exists("res://assets/house_designer/web_cards/"+kind+".png"),kind+" card")
			var outdoors:bool=kind in Furniture.OUTDOORS
			var inside:=Vector2(350,245)
			var outside:=Vector2(240,535)
			var at:=outside if outdoors else inside
			check(Edit.item_zone(plan,kind,inside if outdoors else outside)=="",kind+" on wrong side")
			check(Edit.item_zone(plan,kind,Vector2(470,400))=="",kind+" over the door")
			if outdoors:check(Edit.item_zone(plan,kind,Vector2(470,535))=="",kind+" over the entrance")
			var selected:=Edit.place_item(plan,kind,at,false)
			check(selected.has("design"),kind+" placement")
			if not selected.has("design"):continue
			var edited:Dictionary=selected.design
			check(Edit.place_item(edited,kind,at+Vector2(17,0),false).has("error"),kind+" overlap")
			check(not Edit.move_item(edited,0,at+Vector2(5,0),false).has("error"),kind+" moving")
			check(Properties.installation_cost(plan,edited)==costs,kind+" installation charge")
			var placed:=Properties.free_place(plan,kind)
			check(not placed.is_empty(),kind+" automatic placement")
			if age!=6:continue
			var reloaded:Dictionary=JSON.parse_string(JSON.stringify(edited))
			model.rebuild(reloaded,2)
			var found=model.get_node_or_null("Item_"+kind)
			check(found!=null and found.position.distance_to(model.local(at))<.001,kind+" saved model")
		check(n==[0,7,10,12,14,15,16][age],"Period %d offered %d"%[age,n])
	var narrow:=Period.get_plan("house@2")
	check("arbor" not in Edit.item_options(narrow) and "arbor" in Edit.item_options(project(2)),"Offer the broad pergola only after extending a narrow courtyard")
	var hall:=project(4)
	hall.coveredPassage=[{"x":470,"y":110},{"x":470,"y":400}]
	check(Edit.item_zone(hall,"linenPress",Vector2(470.,220.)).is_empty(),"Keep the common passage open")
	# A narrow street house can have a diagonal return from the second door.
	# Both the editor and the family's search must keep that leg open, too.
	for era in [1,2]:
		var through:=project(era)
		through.coveredPassage=[{"x":470,"y":400},{"x":205,"y":400},{"x":470,"y":110}]
		through.openings.append({"type":"door","group":"outer","point":{"x":470,"y":110}})
		var conflict:=Vector2(340.,250.)
		check(Edit.place_item(through,"paintedCoffer",conflict,false).has("error"),"A chest must not block a bent passage")
		var alternative:=Properties.free_place(through,"paintedCoffer")
		check(not alternative.is_empty() and Edit.item_zone(through,"paintedCoffer",Plan.point(alternative.point))=="house","Find a clear spot for the chest")
	var arranged:=[]
	for fixture:String in ["bed","panelSettle","trestleTable","paintedCoffer","wovenCarpet"]:
		var next:=Properties.free_place(hall,fixture)
		if next.is_empty():continue
		hall.items.append(next)
		arranged.append(Plan.point(next.point).x)
	check(arranged.size()>=4 and float(arranged.max())-float(arranged.min())>=140.,"Use both sides of the house")
	check(Properties.free_place(hall,"reedStool")==Properties.free_place(hall.duplicate(true),"reedStool"),"Stable household layout")
	check(available.size()==16,"All furnishings accessible")
	var stock:={}
	for good:String in Goods.data.material_keys:stock[good]=120.
	var styles:={}
	for h in 28:
		var home:=project(3)
		home.yardSetting="town"
		home.yardEnclosureV1="open"
		home.items=[{"type":"bed","point":{"x":380,"y":300}}]
		var b:={"ownerAuto":false,"type":"house","x":h,"z":2,"houseDesignV354":home,"ownerFamily":"a"}
		var wallet:={"gold":50.}
		var city:={"team":"p","familyAccounts":{"a":wallet},"economy":{"realms":{"p":{"resources":stock}}}}
		var desired:=Properties.next_item(b,3,stock)
		styles[desired]=true
		check(Properties.next_item(b,3,{"wood":99})=="table","A family lacking clay should choose a basic table")
		var decision:=Properties.invest(city,b,3)
		check(decision=="" and b.houseDesignV354.items.size()==2 and b.houseDesignV354.items.back().type==desired and wallet.gold<50.,"Household purchase "+desired+" "+decision)
	check(styles.size()>=2,"Households chose different furniture")
	model.free()
	Model.clear_cache()
	print("DOMESTIC_FURNISHINGS ",checks," checks, ",failures," failures, ",styles.keys())
	quit(int(failures>0))
