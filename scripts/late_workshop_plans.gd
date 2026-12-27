extends RefCounted
## Fitting new working equipment to a specific room. Called only while deriving
## catalogue defaults and fresh metric plans; never remodel an existing save.
const Edit=preload("res://scripts/house_plan_edit.gd")
const Plan=Edit.Plan
const Catalogue=Edit.Catalog
const MACHINE:={"dairy":"cheeseVat","printer":"letterpress","engineworks":"engineStand","electronics_factory":"circuitLine"}

static func machine(plan:Dictionary,kind:String)->String:
	var tool:String=MACHINE.get(kind,"")
	if tool.is_empty() or tool not in Catalogue.data.choices.get(str(plan.get("id","")),[]):return ""
	return tool

static func fit(plan:Dictionary,kind:String)->void:
	var tool:=machine(plan,kind)
	if tool.is_empty():return
	for item:Dictionary in plan.items:
		if item.type==tool:return
	var geometry:=Plan.plan_geometry(plan)
	var dim:Array=Catalogue.data.itemSizes[tool]
	var size:=Vector2(float(dim[0]),float(dim[1]))
	var unit:=Plan.units_per_m(plan)
	# Install against a solid side of one bay, leaving a continuous
	# approach from the street, even when the floor has several wings.
	for room:Dictionary in plan.rooms:
		var shape:=Plan.room_polygon(room)
		if shape.size()<3:continue
		var rect:=Rect2(shape[0],Vector2.ZERO)
		for p:Vector2 in shape:rect=rect.expand(p)
		var margin:=size*.5+Vector2.ONE*.20*unit
		var usable:=Rect2(rect.position+margin,rect.size-2.*margin)
		if not usable.has_area():continue
		for fraction:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,.5),Vector2(1,.5),Vector2(.5,0),Vector2(0,1),Vector2(1,1),Vector2(.5,.5)]:
			var at:=usable.position+usable.size*fraction
			if not Edit.fits_items(plan.items,tool,at):continue
			if Edit.item_zone(plan,tool,at,geometry)!="house":continue
			plan.items.append({"type":tool,"point":Plan.dict_point(at)})
			return
