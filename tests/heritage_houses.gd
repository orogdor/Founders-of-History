extends SceneTree
## Every building up to the Middle Ages raised by the heritage shell, in every
## plan variant, plus the choices a player can make in the designer.
const View=preload("res://scripts/detail_view.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Types=preload("res://scripts/heritage_types.gd")
const Prop=preload("res://scripts/building_proportions.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const Parcels=preload("res://scripts/urban_building_parcels.gd")
const Walls=preload("res://scripts/heritage_walls.gd")
const Roofs=preload("res://scripts/heritage_roofs.gd")
const Marks=preload("res://scripts/heritage_marks.gd")
const Materials=preload("res://scripts/heritage_materials.gd")
const Fittings=preload("res://scripts/heritage_fittings.gd")
const Sites=preload("res://scripts/house_site_plans.gd")
var checks:=0
var failures:=0
var view:View

func check(ok:bool,message:String)->void:
	checks+=1
	if ok:return
	failures+=1
	push_error(message)

func _initialize()->void:
	view=View.new()
	data_is_complete()
	surfaces_are_detailed()
	every_building()
	houses_differ()
	designer_choices()
	saved_plans()
	houses_do_not_tower()
	shallow_fronts_share_a_roof()
	new_homes_are_drawn_out()
	view.free()
	Model.clear_cache()
	print("HERITAGE_HOUSES checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func data_is_complete()->void:
	var data:Dictionary=Types.Data.data
	var parts:=Marks.new()
	for name:String in data.types:
		var t:Dictionary=data.types[name]
		check(Walls.KINDS.has(t.wall) and Walls.KINDS.has(t.get("upper",t.wall)),name+" has an unknown wall")
		check(Roofs.COVERS.has(t.cover),name+" has an unknown roof covering")
		check(ResourceLoader.exists("res://assets/house_designer/types/"+name+".webp"),name+" has no picture in the designer")
	for era in 4:
		for kind:String in data.buildings[era]:
			var b:Dictionary=data.buildings[era][kind]
			for name in (b.type if b.type is Array else [b.type]):check(data.types.has(name),"%s %d uses unknown type %s"%[kind,era,name])
			for mark in b.get("marks",[]):
				check(parts.has_method(str(mark.mark if mark is Dictionary else mark)),"%s %d has unknown part %s"%[kind,era,mark])
				if mark is Dictionary and mark.mark=="sign":check(mark.icon in Marks.SIGNS,"%s %d has unknown sign %s"%[kind,era,mark.icon])

## Agreed detail: 2048 px maps with normal, height, roughness and shade, and
## modelled fittings that are drawn only near the camera.
func surfaces_are_detailed()->void:
	for material in ["wattle","daub","limewash","mudplaster","claydeck","timber","paletimber","boards","rubble","fieldstone","ashlar","mudbrick","brick","romanbrick","thatch","oldreed","turf","bark","hide","claytile","romantile","shingle","slate","stoneslab","cloth","lattice"]:
		for map in ["","_normal","_surface"]:
			var path:="res://assets/heritage/%s%s.webp"%[material,map]
			check(ResourceLoader.exists(path),path+" is missing")
			if ResourceLoader.exists(path):check((load(path) as Texture2D).get_width()>=2048,path+" is below the agreed detail")
		check(float(Materials.Depths.data.get(material,0.))>0.,material+" has no measured relief")
	for cover:String in Roofs.COVERS:
		for piece:String in Roofs.COVERS[cover].get("piece",[]):check(Fittings.PARTS.has(piece),cover+" has no loose piece "+piece)
	for kind:String in Fittings.PARTS:
		var mesh:=Fittings.mesh(kind)
		check(mesh!=null and mesh.get_surface_count()==1,kind+" has no shape")
		check(mesh.get_aabb().size.length()<2.,kind+" is out of scale")
		check(Fittings.PARTS[kind][1]<=80. or kind=="skull",kind+" would be drawn across the whole town")

func near_nodes(model:Node)->Array:
	return model.find_children("HeritageNear_*","MultiMeshInstance3D",true,false)

func shell_nodes(model:Node)->Array:
	return model.find_children("Heritage_*","MeshInstance3D",true,false)

func every_building()->void:
	var slowest:=0
	var heaviest:=0
	var finest:=0
	for era in 4:
		for kind:String in Types.Data.data.buildings[era]:
			for variant in 3:
				var plan:=Prop.fresh(kind,era,variant)
				if plan.is_empty():plan=Period.get_plan(Period.designer_id(kind,era))
				if plan.is_empty():continue
				var name:="%s %d.%d"%[kind,era,variant]
				var before:=Time.get_ticks_msec()
				var model:=view.create_designed_building(kind,era,plan,1,variant)
				slowest=maxi(slowest,Time.get_ticks_msec()-before)
				check(model!=null,name+" was not built")
				if model==null:continue
				check(Types.covers(plan),name+" still uses the former shell")
				var shell:=shell_nodes(model)
				var groups:=shell.map(func(n):return n.get_meta("heritage"))
				check("roof" in groups,name+" has no roof")
				check("walls" in groups or plan.get("build","")=="open",name+" has no walls")
				var stages:={}
				for n in shell:stages[n.get_meta("early_stage")]=true
				check(stages.has(1) and stages.has(2),name+" cannot be raised in stages")
				var faces:=0
				for n:MeshInstance3D in shell:
					for s in n.mesh.get_surface_count():faces+=n.mesh.surface_get_array_len(s)/3
					var box:AABB=n.get_aabb()
					check(box.position.is_finite() and box.size.is_finite() and box.size.length()<90.,name+" has a stray corner in "+n.name)
				heaviest=maxi(heaviest,faces)
				var near:=near_nodes(model)
				var parts:=0
				for n:MultiMeshInstance3D in near:
					parts+=n.multimesh.instance_count
					check(n.visibility_range_end>0.,"%s draws %s at any distance"%[name,n.name])
				finest=maxi(finest,parts)
				check(parts>0,name+" has no fittings near the camera")
				if era>0:stands_well(model,kind,name)
				check(faces<64000,"%s needs %d faces"%[name,faces])
				var lone:=view.create_designed_building(kind,era,plan,1,variant,false,true)
				check(signature(model)==signature(lone),name+" is measured from another shell than the one shown")
				lone.free()
				model.free()
	print("HERITAGE slowest_ms=",slowest," heaviest_shell=",heaviest," most_fittings=",finest)

## Dwellings of one street must not all share a silhouette.
func houses_differ()->void:
	for era in range(1,4):
		var sizes:={}
		for variant in 5:
			var plan:=Prop.fresh("house",era,variant)
			var model:=view.create_designed_building("house",era,plan,1,0)
			var box:=Parcels.mesh_bounds(model)
			sizes[Vector3i((box.size*4.).round())]=true
			model.free()
		check(sizes.size()>=4,"Era %d dwellings share one shape"%era)

func signature(model:Node)->Array:
	var result:=[]
	for n:MeshInstance3D in shell_nodes(model):
		var size:=0
		var mats:=[]
		for s in n.mesh.get_surface_count():
			size+=n.mesh.surface_get_array_len(s)
			mats.append(n.mesh.surface_get_material(s).resource_name)
		result.append([n.get_meta("heritage"),size,mats])
	return result

func built(plan:Dictionary)->Array:
	var model:=view.create_designed_building("house",3,plan,1,0)
	var result:=signature(model)
	model.free()
	return result

func uses(sign_:Array,material:String)->bool:
	return sign_.any(func(e):return ("heritage_"+material) in e[2])

func designer_choices()->void:
	var plan:=Prop.fresh("house",3,2)
	var base:=built(plan)
	check(base==built(plan),"The same plan must always give the same house")
	for name:String in Types.choices(3).map(func(e):return e[0]):
		var other:=plan.duplicate(true)
		other.houseType=name
		var result:=built(other)
		check(result.size()>2,name+" cannot be built on a player's plan")
		check(name==Types.default_type(plan,3,0) or result!=base,name+" does not change the house")
	var stone:=plan.duplicate(true)
	stone.wallStyle="cutstone"
	stone.shellChoices=["wallStyle"]
	check(uses(built(stone),"ashlar"),"A chosen stone wall is not built")
	var slate:=plan.duplicate(true)
	slate.roofMat="slate"
	slate.shellChoices=["roofMat"]
	check(uses(built(slate),"slate"),"A chosen slate roof is not built")
	var porch:=plan.duplicate(true)
	porch.porch="front"
	porch.columns="post"
	porch.shellChoices=["porch","columns"]
	check(built(porch)!=base,"A chosen canopy is not built")
	var steps:=plan.duplicate(true)
	steps.base="steps"
	steps.shellChoices=["base"]
	check(built(steps)!=base,"A chosen base is not built")
	# Drawing another room or window must still reach the model.
	var room:=plan.duplicate(true)
	var first:Dictionary=room.rooms[0]
	room.rooms.append({"type":"rect","a":{"x":first.b.x,"y":first.a.y},"b":{"x":first.b.x+190.,"y":first.b.y}})
	check(built(room)!=base,"A new room does not change the shell")
	var hut:=plan.duplicate(true)
	hut.rooms=[{"type":"round","a":{"x":480,"y":312},"r":180.}]
	hut.openings=[{"type":"door","group":"outer","style":"plank","point":{"x":480,"y":492}}]
	hut.inner=[]
	hut.erase("upper")
	check(uses(built(hut),"thatch"),"A drawn round house needs a thatched cone")
	for name:String in Types.Data.data.types:
		if Types.Data.data.types[name].roof=="flat":continue
		var other:=hut.duplicate(true)
		other.houseType=name
		var model:=view.create_designed_building("house",3,other,1,0)
		var ring:=AABB()
		for n:MeshInstance3D in shell_nodes(model):
			if n.get_meta("heritage")=="roof":ring=n.get_aabb() if ring.size==Vector3.ZERO else ring.merge(n.get_aabb())
		check(ring.size.x>0. and absf(ring.size.x/maxf(ring.size.z,.01)-1.)<.45,"%s leaves a round house partly without a roof"%name)
		model.free()
	var corner:=plan.duplicate(true)
	corner.rooms=[{"type":"free","points":[{"x":300,"y":200},{"x":640,"y":200},{"x":640,"y":330},{"x":460,"y":330},{"x":460,"y":470},{"x":300,"y":470}]}]
	corner.openings=[]
	corner.inner=[]
	corner.erase("upper")
	check(built(corner).any(func(e):return e[0]=="roof"),"A drawn corner house has no roof")

## Plans stored before the change have no house type and still open.
func saved_plans()->void:
	for id in ["house","house@1","house@2","house@3","smith","bakery","inn@3","farm"]:
		var plan:=Period.get_plan(id)
		if plan.is_empty():continue
		var model:=Model.from_design(plan,0,true)
		check(model.has_meta("heritage_house")==Types.covers(plan) and model.get_child_count()>2,id+" does not open")
		model.free()
	Types.active=false
	var classic:=Model.new()
	classic.rebuild(Period.get_plan("house@3"),0)
	check(shell_nodes(classic).is_empty(),"--classic-houses must keep the former shells")
	classic.free()
	Types.active=true

## Sides, wall top and ridge of the main body in metres, with a drawn upper floor on top.
func stature(model:Node)->Dictionary:
	var raised:=([model]+model.find_children("*","",true,false)).filter(func(n):return n.has_meta("stature"))
	if raised.is_empty():return {}
	var body:Dictionary=raised[0].get_meta("stature").duplicate()
	for second:Node in raised.slice(1):
		if second.name!="SecondStorey":continue
		for part:String in ["plate","ridge"]:body[part]=second.position.y+float(second.get_meta("stature")[part])
	body.narrow=minf(body.sides.x,body.sides.y);body.wide=maxf(body.sides.x,body.sides.y)
	return body

func stands_well(model:Node,kind:String,name:String)->void:
	var body:=stature(model)
	if kind=="house":check(not body.is_empty(),name+" does not say how it stands")
	if body.is_empty():return
	var carries:=maxf(3.45,(body.narrow+(body.wide-body.narrow)*.15)*1.36)
	check(body.plate<=carries,"%s has walls of %.1f m on %.1f x %.1f m"%[name,body.plate,body.wide,body.narrow])
	if kind=="house":check(body.ridge<=body.narrow*1.56,"%s is %.1f m high and %.1f m wide"%[name,body.ridge,body.narrow])

func houses_do_not_tower()->void:
	for age in range(1,4):
		for v in range(-2,3):
			var model:=view.create_designed_building("house",age,Prop.fresh("house",age,v))
			stands_well(model,"house","house %d/%d"%[age,v])
			model.free()

func room(x:float,z:float,wide:float,deep:float,metre:float)->Dictionary:
	return {"type":"rect","a":{"x":x*metre,"y":z*metre},"b":{"x":(x+wide)*metre,"y":(z+deep)*metre}}

func shallow_fronts_share_a_roof()->void:
	for age in [1,2]:
		var id:="house@%d"%age;var metre:=73./float(Prop.Fits.data[id].scale[0])
		var plan:=Period.get_plan(id).duplicate(true)
		# A front range 1.2 m deep along the street and a broader room behind it.
		plan.rooms=[room(4.,5.,6.8,1.2,metre),room(4.,2.7,4.4,2.3,metre)]
		plan.openings=[{"type":"door","group":"outer","style":"plank","point":{"x":7.*metre,"y":6.2*metre}}]
		plan.inner=[];plan.items=[];plan.erase("upper");plan.erase("courtRoof")
		var model:=view.create_designed_building("house",age,plan)
		var body:=stature(model)
		check(absf(body.wide-4.4)<.1 and absf(body.narrow-3.5)<.1,"House %d keeps a front %.1f m deep under a roof of its own"%[age,body.narrow])
		check(shell_nodes(model).any(func(n):return n.get_meta("heritage")=="roof"),"No roof over a house with a shallow front")
		model.free()

func new_homes_are_drawn_out()->void:
	for age in range(1,4):
		var id:="house@%d"%age;var metre:=float(Prop.Fits.data[id].scale[0])/73.
		for shape in 2:
			var base:=Sites.design(id,shape,0)
			for tried:Dictionary in [base,Sites.street_house(base.duplicate(true),Vector2(3,shape+4)),Sites.proportioned(base,.74),Sites.with_storey(Sites.proportioned(base,.74))]:
				if tried.has("courtRoof") or tried.rooms.any(func(r):return r.get("type","")!="rect"):continue
				var before:=JSON.stringify(tried)
				var plan:=Sites.roomier(tried)
				check(JSON.stringify(tried)==before,"Drawing a house out must leave the offered plan alone")
				var least:=3.9 if plan.get("upper") is Dictionary else 2.6
				for r:Dictionary in plan.rooms:
					var size:=Vector2(absf(r.a.x-r.b.x),absf(r.a.y-r.b.y))*metre
					check(minf(size.x,size.y)>least-.16,"%s/%d has a room of %.1f x %.1f m"%[id,shape,size.x,size.y])
				# Doors and windows are still in a wall, furniture still in a room.
				var walls:=[]
				for r:Dictionary in plan.rooms:walls.append(Rect2(Vector2(minf(r.a.x,r.b.x),minf(r.a.y,r.b.y)),Vector2(absf(r.a.x-r.b.x),absf(r.a.y-r.b.y))))
				for o:Dictionary in plan.get("openings",[]):
					if o.get("group","outer")!="outer" or tried.openings.is_empty():continue
					var at:=Vector2(o.point.x,o.point.y)
					check(walls.any(func(w):return w.grow(1.5).has_point(at) and not w.grow(-1.5).has_point(at)),"%s/%d lost a %s from its wall"%[id,shape,o.type])
				check(plan.rooms.size()==tried.rooms.size() and plan.get("items",[]).size()==tried.get("items",[]).size(),"Nothing may be lost when a house is drawn out")
	# Both floors of a house belong to one type, and to one that has two floors.
	for i in 12:
		var tall:=Sites.with_storey(Sites.proportioned(Sites.design("house@2",0,0),.74))
		tall.yard.append({"x":500.+i*17,"y":420.+i*31});tall.lotOrigin={"x":480.,"y":350.}
		var type:=Types.default_type(tall,2,0)
		check(Types.default_type(Model.upper_plan(tall),2,0)==type,"The upper floor is of another type")
		check(Types.Data.data.types[type].has("storeys") or Types.Data.data.types[type].roof=="flat",type+" was given two full storeys")
