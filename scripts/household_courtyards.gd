extends RefCounted
const Aside=preload("res://scripts/aside.gd")

const Fences=preload("res://scripts/house_fence.gd")
const Profiles=preload("res://scripts/envelope_profiles.gd")
const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Fits=preload("res://data/building_fits.json")
const Period=preload("res://scripts/house_period_styles.gd")

# Editor drawings for different eras use different offsets and pixels per
# world metre. Renovate the shell on its foundations and keep the street door.
static func rebase(value:Variant,origin:Vector2,ratio:float,shift:Vector2)->void:
	Aside.breathe()
	if value is Array:
		for element in value:rebase(element,origin,ratio,shift)
	elif value is Dictionary:
		if value.has("x") and value.has("y"):
			var p:=origin+(Plan.point(value)-origin)*ratio+shift
			value.x=p.x
			value.y=p.y
		else:
			if value.get("type")=="round" and value.has("r"):value.r*=ratio
			if value.has("spanPx"):value.spanPx*=ratio
			if value.has("head"):value.head*=ratio
			if value.has("sill"):value.sill*=ratio
			for element in value.values():rebase(element,origin,ratio,shift)

static func renew_shell(plan:Dictionary,id:String,zone:="temperate")->void:
	Aside.breathe()
	var old_fit:Dictionary=Fits.data[plan.id]
	var new_fit:Dictionary=Fits.data[id]
	var origin:=Collision.origin(plan)
	var shift:=Vector2(old_fit.offset[0]-new_fit.offset[0],old_fit.offset[2]-new_fit.offset[2])*Plan.PX_PER_M/float(new_fit.scale[0])
	rebase(plan,origin,float(old_fit.scale[0])/float(new_fit.scale[0]),shift)
	plan["lotOrigin" if plan.has("lotOrigin") else "modelOrigin"]=Plan.dict_point(origin)
	if plan.has("proportionsV1"):
		plan.modelOrigin=Plan.dict_point(origin)
		plan.proportionsV1.age=Period.age_of(id)
	plan.id=id
	var style:=Period.get_plan(id)
	var purchased_finish:=str(plan.get("wallStyle",""))
	for key in ["periodStyle","wallScale","wallStyle","roofMat","roofHeight","periodOrnament"]:
		if style.has(key):plan[key]=style[key]
		else:plan.erase(key)
	if plan.has("proportionsV1"):
		plan.wallScale=265./(float(new_fit.scale[1])*[.88,1.55,1.75][mini(Period.age_of(id),2)])
	if plan.has("familyFinish") and purchased_finish in ["stone","clay","plaster","brick","wood","plank","cutstone"]:
		plan.wallStyle=Period.saved_surface(purchased_finish,int(style.periodStyle))
		# Generic legacy palettes also supply street paving and ship
		# boards. Those are not the period wall finishes for a house.
		if int(style.periodStyle)==2 and purchased_finish in ["wood","plank"]:plan.wallStyle=purchased_finish
		if plan.wallStyle=="pavingSetts":plan.wallStyle="limestone"
	if int(style.periodStyle)==2:
		plan.roofForm="hip" if int(plan.siteShape)==1 else "gable"
		plan.renewedTileRoof=true
	else:
		plan.erase("renewedTileRoof")
		plan.roofForm=style.get("roofForm","gable")
	for opening:Dictionary in plan.get("openings",[]):
		for example:Dictionary in style.get("openings",[]):
			if opening.type==example.type and opening.get("group","outer")==example.get("group","outer"):
				opening.style=example.get("style",opening.get("style","plank"))
				break
	if plan.has("regionalArchitectureV1"):renew_regional_envelope(plan)
	else:Profiles.fit_cover(plan,int(style.periodStyle),zone)

static func renew_regional_envelope(plan:Dictionary)->void:
	var regional:Dictionary=plan.get("regionalArchitectureV1",{})
	if not regional.is_empty():
		# Refitting an occupied house keeps the envelope material already
		# paid for. Reapply the climate profile without changing its plot.
		var architecture=load("res://scripts/regional_architecture.gd")
		plan.merge(architecture.adapt("house",Period.age_of(str(plan.id)),plan,str(regional.climate),str(regional.wallGood)),true)
		if plan.get("roofMat","") not in ["romanTile","tile"]:plan.erase("renewedTileRoof")
		plan.regionalRoofFittedV1=true

static func enclose(plan:Dictionary)->bool:
	Aside.breathe()
	if not plan.has("lotGate") or not plan.get("fences",[]).is_empty():return false
	var boundary:Array=plan.get("yard",[])
	if boundary.size()<3:return false
	var gate:=Plan.point(plan.lotGate)
	# Clip every intersecting edge against the entrance clearance. On a
	# bevelled plot the gate can straddle two edges.
	var half_gap:=1.15*Plan.PX_PER_M/float(Fits.data[plan.id].scale[0])
	var walls:Array=[]
	for i in boundary.size():
		var a:=Plan.point(boundary[i])
		var b:=Plan.point(boundary[(i+1)%boundary.size()])
		var length:=a.distance_to(b)
		if length<1.:continue
		var axis:=(b-a)/length
		var station:=(gate-a).dot(axis)
		var transverse:=absf((gate-a).cross(axis))
		var run:=sqrt(maxf(0.,half_gap*half_gap-transverse*transverse))
		var spans:=[Vector2(0.,length)]
		if transverse<half_gap:
			spans=[Vector2(0.,minf(length,station-run)),Vector2(maxf(0.,station+run),length)]
			if transverse<1. and station-run>1. and station+run<length-1.:
				walls.append({"kind":"gateLine","gateType":"rail","open":true,"a":Plan.dict_point(a+axis*(station-run)),"b":Plan.dict_point(a+axis*(station+run))})
		for span:Vector2 in spans:
			if span.y-span.x<=1.:continue
			walls.append({"kind":"stoneLine","domesticWall":true,"a":Plan.dict_point(a+axis*span.x),"b":Plan.dict_point(a+axis*span.y)})
	if plan.get("streetLineV1",false):
		walls=street_front_walls(plan,walls,gate,half_gap)
		if walls.is_empty():return false
	plan.fences=walls
	plan.fences=Fences.front_returns(plan)
	return not walls.is_empty()

static func outside_house(walls:Array,clear:Rect2)->Array:
	Aside.breathe()
	var kept:Array=[]
	for wall:Dictionary in walls:
		if wall.kind=="gateLine":continue
		var a:=Plan.point(wall.a)
		var b:=Plan.point(wall.b)
		var inside:=clip(a,b,clear)
		if inside.y<=inside.x:
			kept.append(wall)
			continue
		for span:Vector2 in [Vector2(0.,inside.x),Vector2(inside.y,1.)]:
			if (span.y-span.x)*a.distance_to(b)<=1.:continue
			var piece:=wall.duplicate(true)
			piece.a=Plan.dict_point(a.lerp(b,span.x))
			piece.b=Plan.dict_point(a.lerp(b,span.y))
			kept.append(piece)
	return kept

# A street-line house is itself the front of its plot. Keep the existing side
# passage clear. A row house can instead have a walk-through to the rear yard.
static func street_front_walls(plan:Dictionary,walls:Array,gate:Vector2,half_gap:float)->Array:
	Aside.breathe()
	var house:=Rect2()
	var first:=true
	for room:Dictionary in plan.get("rooms",[]):
		for p:Vector2 in Plan.room_polygon(room):
			if first:house=Rect2(p,Vector2.ZERO);first=false
			else:house=house.expand(p)
	if first:return walls
	var unit:=Plan.PX_PER_M/float(Fits.data[plan.id].scale[0])
	var margin:=1.3*unit
	# Allow room to turn between a jamb, the house and a diagonal fence on
	# the one-metre navigation grid, including the wall's collision radius.
	var clear:=Fences.street_clearance(house,unit,true)
	var kept:=outside_house(walls,clear)
	# Put the yard gate in the front wall piece nearest the old entrance.
	var best:=-1
	var distance:=INF
	var wicket:=-1
	var nearest:=INF
	for i in kept.size():
		var a:=Plan.point(kept[i].a)
		var b:=Plan.point(kept[i].b)
		var length:=a.distance_to(b)
		if length<2.16*unit:continue
		# Only the street side, parallel to the facade, takes the gate.
		if absf(a.direction_to(b).x)<.8 or (a.y+b.y)*.5<house.end.y-margin:continue
		var d:=Geometry2D.get_closest_point_to_segment(gate,a,b).distance_to(gate)
		if d>=clear.size.length()*.5:continue
		if length<half_gap*2.+unit*.4:
			if d<nearest:
				nearest=d
				wicket=i
		elif d<distance:
			distance=d
			best=i
	if best<0 and wicket>=0:
		best=wicket
		half_gap=.92*unit
	if best<0:
		# A second full gate may not fit beside a small street facade. End
		# the returns at the rear corners instead of discarding the whole
		# wall. Do not divert the existing route to the front door.
		var rear:=Fences.street_clearance(house,unit,false)
		kept=outside_house(walls,rear)
		var returns:=[]
		for section:Dictionary in kept:
			var start:=Plan.point(section.a)
			var end:=Plan.point(section.b)
			if start.distance_to(end)<.16*unit:continue
			if minf(start.y,end.y)>house.end.y-.15*unit:continue
			returns.append(section)
		return returns
	var wall:Dictionary=kept[best]
	var a:=Plan.point(wall.a)
	var b:=Plan.point(wall.b)
	var middle:=a.lerp(b,.5)
	var axis:=a.direction_to(b)
	kept.remove_at(best)
	kept.append({"kind":"stoneLine","domesticWall":true,"a":wall.a,"b":Plan.dict_point(middle-axis*half_gap)})
	kept.append({"kind":"gateLine","gateType":"rail","open":true,"a":Plan.dict_point(middle-axis*half_gap),"b":Plan.dict_point(middle+axis*half_gap)})
	kept.append({"kind":"stoneLine","domesticWall":true,"a":Plan.dict_point(middle+axis*half_gap),"b":wall.b})
	plan.lotGate=Plan.dict_point(middle)
	return kept.filter(func(w):return Plan.point(w.a).distance_to(Plan.point(w.b))>1.)

# Parameter interval of segment a-b inside a rectangle (Liang-Barsky).
static func clip(a:Vector2,b:Vector2,box:Rect2)->Vector2:
	Aside.breathe()
	var t0:=0.
	var t1:=1.
	var d:=b-a
	for edge in [[-d.x,a.x-box.position.x],[d.x,box.end.x-a.x],[-d.y,a.y-box.position.y],[d.y,box.end.y-a.y]]:
		var p:float=edge[0]
		var q:float=edge[1]
		if absf(p)<.000001:
			if q<0.:return Vector2(1.,0.)
			continue
		var r:=q/p
		if p<0.:t0=maxf(t0,r)
		else:t1=minf(t1,r)
	return Vector2(t0,t1)

static func update(b:Dictionary,age:int,zone:="temperate")->bool:
	Aside.breathe()
	var plan:Dictionary=b.get("houseDesignV354",{})
	if not b.get("ownerAuto",true) and not b.get("aiAutoHouse",false):return false
	if not plan.has("siteShape") or age<1:return false
	var id:=str(plan.get("id",""))
	if id.get_slice("@",0)!="house" or not Fits.data.has(id):return false
	var ready:bool=b.get("ready",false)
	var target:=Period.designer_id("house",age)
	var shell_age:=Period.age_of(id)
	var newer:=ready and Period.age_of(target)>shell_age
	var yard:bool=ready and b.get("streetHome",false) and plan.get("yardEnclosureV1","")!="open" and plan.has("lotGate") and plan.get("fences",[]).is_empty()
	# A previously renewed automatic house can have a climate material stamp
	# but still show the default roof. Keep the existing entrances and fittings.
	var refit:bool=ready and plan.get("renewedTileRoof",false) and plan.has("regionalArchitectureV1") and not plan.get("regionalRoofFittedV1",false)
	# Old automatic plans could inherit the stock earth roof after a wall
	# substitution. Repair just the covering, never replace the paid walls.
	# An unfinished frame can take the new roof without ageing the house.
	zone=plan.get("regionalArchitectureV1",{}).get("climate",plan.get("roofClimate",zone))
	var recover:=Profiles.needs_pitch(plan,shell_age,zone)
	if not newer and not yard and not refit and not recover:return false
	plan=plan.duplicate(true)
	if newer:renew_shell(plan,target,zone)
	elif refit:renew_regional_envelope(plan)
	elif recover:Profiles.fit_cover(plan,shell_age,zone)
	if yard and not enclose(plan) and not newer and not refit and not recover:return false
	b.houseDesignV354=plan
	preload("res://scripts/storey_materials.gd").repair_existing(b)
	b.erase("parcelMeasurement")
	b.erase("fixtureAge")
	return true
