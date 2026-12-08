extends RefCounted

const Plan=preload("res://scripts/house_plan_geometry.gd")
const Collision=preload("res://scripts/house_plan_collision.gd")
const Fits=preload("res://data/building_fits.json")
const Period=preload("res://scripts/house_period_styles.gd")

# Editor drawings for different eras use different offsets and pixels per
# world metre. Renovate the shell on its foundations and keep the street door.
static func rebase(value:Variant,origin:Vector2,ratio:float,shift:Vector2)->void:
	if value is Array:
		for element in value:rebase(element,origin,ratio,shift)
	elif value is Dictionary:
		if value.has("x") and value.has("y"):
			var p:=origin+(Plan.point(value)-origin)*ratio+shift
			value.x=p.x
			value.y=p.y
		else:
			if value.get("type")=="round" and value.has("r"):value.r*=ratio
			for element in value.values():rebase(element,origin,ratio,shift)

static func renew_shell(plan:Dictionary,id:String)->void:
	var old_fit:Dictionary=Fits.data[plan.id]
	var new_fit:Dictionary=Fits.data[id]
	var origin:=Collision.origin(plan)
	var shift:=Vector2(old_fit.offset[0]-new_fit.offset[0],old_fit.offset[2]-new_fit.offset[2])*Plan.PX_PER_M/float(new_fit.scale[0])
	rebase(plan,origin,float(old_fit.scale[0])/float(new_fit.scale[0]),shift)
	plan["lotOrigin" if plan.has("lotOrigin") else "modelOrigin"]=Plan.dict_point(origin)
	plan.id=id
	var style:=Period.get_plan(id)
	var purchased_finish:=str(plan.get("wallStyle",""))
	for key in ["periodStyle","wallScale","wallStyle","roofMat","roofHeight","periodOrnament"]:
		if style.has(key):plan[key]=style[key]
		else:plan.erase(key)
	if plan.has("familyFinish") and purchased_finish in ["stone","clay","plaster","brick","wood","plank","cutstone"]:
		plan.wallStyle=Period.saved_surface(purchased_finish,int(style.periodStyle))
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
	renew_regional_envelope(plan)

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
	plan.fences=walls
	return not walls.is_empty()

static func update(b:Dictionary,age:int)->bool:
	var plan:Dictionary=b.get("houseDesignV354",{})
	if not b.get("ownerAuto",true) and not b.get("aiAutoHouse",false):return false
	if not plan.has("siteShape") or not b.get("ready",false) or age<1:return false
	var id:=str(plan.get("id",""))
	if id.get_slice("@",0)!="house" or not Fits.data.has(id):return false
	var target:=Period.designer_id("house",age)
	var newer:=Period.age_of(target)>Period.age_of(id)
	var yard:bool=b.get("streetHome",false) and plan.get("yardEnclosureV1","")!="open" and plan.has("lotGate") and plan.get("fences",[]).is_empty()
	# A previously renewed automatic house can have a climate material stamp
	# but still show the default roof. Keep the existing entrances and fittings.
	var refit:bool=plan.get("renewedTileRoof",false) and plan.has("regionalArchitectureV1") and not plan.get("regionalRoofFittedV1",false)
	if not newer and not yard and not refit:return false
	plan=plan.duplicate(true)
	if newer:renew_shell(plan,target)
	elif refit:renew_regional_envelope(plan)
	if yard:enclose(plan)
	b.houseDesignV354=plan
	b.erase("parcelMeasurement")
	b.erase("fixtureAge")
	return true
