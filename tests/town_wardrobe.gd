extends SceneTree
## Deterministic clothing, weather, occupation, saved lots and skinned layers.
const Tailor=preload("res://scripts/tailor_outfits.gd")
const People=preload("res://scripts/human_factory.gd")
const Sewing=preload("res://scripts/clothing_economy.gd")
const Fit=preload("res://scripts/portrait_fit.gd")
const JOBS := ["","flax_farm","tailor","fisher","builder","merchant"]
var failed:=false
var samples:=0

func _initialize() -> void:
	# These cuts dress the Renaissance and later, and the earlier look when the new wardrobe is switched off.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		if not failed:push_error(message)
		failed=true

func distribution(age: int, sex: String) -> void:
	Tailor.climate="mild"
	var core: Dictionary={}
	var silhouettes: Dictionary={}
	var palettes: Dictionary={}
	var bare:=false
	var new_hat:=false
	var new_wrap:=false
	for i in 200:
		var app:={"sex":sex,"pick":i}
		var d:=Tailor.villager_design(app,age,i,"",{})
		if i<4:
			check(d==Tailor.villager_design(app,age,i,"",{}),"Clothing changed between renders")
		var shape: Array=[]
		var main: Array=[]
		for slot in d.pieces:
			var item: Dictionary=d.pieces[slot]
			if item.id=="":continue
			var key:=str(item.id)+str(item.f.get("cut",""))
			shape.append(key)
			if slot in ["alus","kuub","puksid","ule","seelik","pell"]:
				main.append(key)
			if item.f.has("embroidery"):palettes[item.f.c1]=true
		core[str(main)]=true
		silhouettes[str(shape)]=true
		var hat: String=d.pieces.get("pea",{}).get("id","")
		bare=bare or hat.is_empty()
		new_hat=new_hat or hat.begins_with("town_")
		new_wrap=new_wrap or str(d.pieces.get("ule",{}).get("id","")).begins_with("town_")
	check(bare and new_hat and new_wrap,"Missing bare head, cap or wrap")
	check(core.size()>=6 and silhouettes.size()>=24 and palettes.size()>=4,"Too few garments or dye baths for %d/%s"%[age,sex])
	print("CUTS ",age," ",sex," core=",core.size()," all=",silhouettes.size()," dyes=",palettes.size())

func everyday(age: int, sex: String) -> void:
	var book: Dictionary=Tailor.data().outfits[Tailor.key_of(age,sex)].slots
	var allowed: Dictionary={}
	var rain: Dictionary={}
	for slot: String in book:
		for v: Dictionary in book[slot]:
			if not str(v.id).is_empty():allowed[v.id]=true
	for weather: String in ["hot","mild","cold","wet"]:
		Tailor.climate=weather
		for child in [true,false]:
			for i in 72:
				var job: String=JOBS[i%JOBS.size()]
				var app:={"sex":sex,"pick":i,"child":child}
				var d:=Tailor.villager_design(app,age,i,job,{})
				for piece: Dictionary in d.pieces.values():
					if piece.id=="":continue
					var work:=str(piece.id).begins_with("work_") and not str(piece.id).begins_with("work_oilskin_coat")
					check(allowed.has(piece.id) or (not child and job=="flax_farm" and str(piece.id).begins_with("work_straw_hat") and age in [3,4]),"Piece outside period or body "+str(piece.id))
					check(not child or not work,"Child in occupational clothing %s %s %s %s"%[age,sex,weather,piece.id])
				var top: String=d.pieces.get("kuub",{}).get("id","")
				var shirt: String=d.pieces.get("alus",{}).get("id","")
				check(not top.is_empty() or not shirt.is_empty(),"Missing shirt")
				if sex=="female" and age in [1,2,4,5]:
					check(d.pieces.has("seelik") or (age==2 and top=="2_female_kuub_1"),"Missing skirt or full dress")
				if age>=2 and (sex=="male" or age==6):check(d.pieces.has("puksid"),"Missing trousers")
				var coat: String=d.pieces.get("ule",{}).get("id","")
				if weather in ["cold","wet"]:
					check(not coat.is_empty() and not coat.begins_with("town_"),"Missing full outer layer in bad weather")
				if weather=="hot" and job=="":check(coat.is_empty(),"Unnecessary layer in the heat")
				if age>=5 and weather=="wet":
					if job=="fisher" and not child:
						check(d.pieces.ule.f.c1=="#c8a64a","Lost the fisher's yellow oilskin")
					if job=="":rain[d.pieces.ule.f.c1]=true
				samples+=1
	if age>=5:check(rain.size()>2,"Too few raincoat colours")

func test_order(age: int, sex: String) -> void:
	var designs: Dictionary={}
	var order:=Tailor.standard(age,sex)
	order.custom=true
	for slot in ["pea","ule"]:
		var garment: Dictionary=Tailor.variants(age,sex,slot).back()
		order.pieces[slot]={"id":garment.id,"f":garment.f.duplicate(true)}
		order.pieces[slot].f.c1="#804325"
	designs[Tailor.key_of(age,sex)]=order
	var bill:=Sewing.recipe(age,0,designs,1)
	check(not bill.cost.is_empty(),"No tailoring bill")
	var town: Dictionary=JSON.parse_string(JSON.stringify({"clothingV1":{"pop":1,"lots":[{"count":1,"designs":designs}]}}))
	var before:=JSON.stringify(town)
	var app:={"sex":sex,"pick":600}
	for weather in ["wet","cold","mild","hot"]:
		Tailor.climate=weather
		for job: String in JOBS:
			var worn:=Tailor.villager_design(app,age,600,job,town)
			for slot in ["pea","ule"]:
				check(worn.pieces[slot].id==order.pieces[slot].id and worn.pieces[slot].f.c1=="#804325","Job or weather overwrote an order")
	check(before==JSON.stringify(town),"Saved order mutated by dressing")
	var actor:=People.resident("man" if sex=="male" else "woman",age,"",600,town)
	root.add_child(actor)
	var body: Node3D=actor.get_node("Body")
	var count:=0
	var meshes: Array=body.get_meta("hc_garments").duplicate()
	for m: MeshInstance3D in meshes:
		check(is_equal_approx(m.lod_bias,Tailor.CLOTHING_LOD_BIAS),"Mismatched clothing detail level")
		if not str(m.get_meta("tailor_piece","")).begins_with("town_"):continue
		count+=1
		check(m.skin!=null and m.mesh.get_surface_count()==1,"Unbound garment or extra draw surface")
		var arrays:=m.mesh.surface_get_arrays(0)
		var weights: PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		var count_points: int=arrays[Mesh.ARRAY_VERTEX].size()
		check(weights.size()==count_points*4 and count_points<=1200,"Unexpected skinning or geometry budget")
		for i in count_points:
			var sum_weight:=weights[4*i]+weights[4*i+1]+weights[4*i+2]+weights[4*i+3]
			check(absf(sum_weight-1.)<.002,"Unnormalised skin weights")
	check(count==2,"New garments did not reach the rig")
	People.dress(actor,age)
	check(meshes==body.get_meta("hc_garments"),"Repeated order created duplicate meshes")
	actor.free()


## A re-dressed resident must match a freshly assembled resident, including
## masked undershirts, boot tucks, headgear visibility and garment colours.
func garment_state(body: Node3D) -> Array:
	var result: Array=[]
	for mesh: MeshInstance3D in body.get_meta("hc_garments"):
		var id: String=mesh.get_meta("tailor_piece","skin")
		var values: Array=[id]
		for i in mesh.mesh.get_surface_count():
			var array: Array=mesh.mesh.surface_get_arrays(i)
			values.append(hash(array[Mesh.ARRAY_INDEX]))
			var mat:=mesh.get_active_material(i)
			if mat is ShaderMaterial:
				for field in ["uC1","uC2","uC3","uT1","uT2","uFab","uCut","uPlate"]:
					values.append(mat.get_shader_parameter(field))
		for blend in mesh.mesh.get_blend_shape_count():values.append(mesh.get_blend_shape_value(blend))
		result.append(hash(values))
	for m in body.find_children("Hair_*","MeshInstance3D",true,false):
		result.append(hash([m.name,m.visible]))
	result.sort()
	return result

func climate_cycle(age: int, body_type: String, person_seed: int) -> void:
	Tailor.climate="mild"
	var person:=People.create(body_type,age,"",person_seed)
	root.add_child(person)
	var body: Node3D=person.get_node("Body")
	var saved: Array=body.get_meta("hc_garments").duplicate()
	var same:=0
	for weather in ["cold","wet","hot","mild"]:
		Tailor.climate=weather
		var job: String="fisher" if weather=="wet" else ("builder" if weather=="hot" else "")
		People.dress(person,age,job)
		for mesh in body.get_meta("hc_garments"):
			if mesh in saved:same+=1
		saved=body.get_meta("hc_garments").duplicate()
		var fresh:=People.create(body_type,age,job,person_seed)
		root.add_child(fresh)
		check(garment_state(body)==garment_state(fresh.get_node("Body")),"Stale layers on %s/%d during %s"%[body_type,age,weather])
		fresh.free()
		await process_frame
	check(same>0,"No garments retained across weather changes %s %d %d"%[body_type,age,person_seed])
	person.free()

func run() -> void:
	var clean:=hash(Tailor.data().outfits)
	for age in 7:
		for sex: String in ["male","female"]:
			distribution(age,sex)
			everyday(age,sex)
			test_order(age,sex)
			for actor_seed in [124,510]:
				await climate_cycle(age,"man" if sex=="male" else "woman",actor_seed)
			await process_frame
	check(hash(Tailor.data().outfits)==clean,"Changed the base catalogue while dressing")
	check(Tailor.cuts.size()<=Tailor.MAX_CUTS and Tailor.materials.size()<=Tailor.MAX_MATERIALS,"Cache bound")
	check(Fit.meshes.size()<=8+2*Fit.BRIMS.size(),"Unbounded portrait geometry")
	if not failed:print("TOWN_WARDROBE_OK samples=",samples)
	quit(1 if failed else 0)
