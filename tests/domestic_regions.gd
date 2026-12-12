extends SceneTree
## Pass -- full to inspect every available combination of region and material.
## Default mode covers every catalogue entry and a sample of the regional homes.
const Styles=preload("res://scripts/house_period_styles.gd")
const Regional=preload("res://scripts/regional_architecture.gd")
const Model=preload("res://scripts/house_plan_model.gd")
const Zones:=["temperate","wet","cold","dry","monsoon"]
const NewDetails:=["FacadeFittings","DomesticBoundary_","HouseholdYard_Plant"]
var model:=Model.new()
var total:=0
var fittings:=0
var inspected:=0
var issues:=0
var peak:=0
var meshes:=0
var start:=0

func check(ok:bool,message:String)->void:
	if ok:return
	issues+=1
	if issues<=10:push_error(message)

func inspect(plan:Dictionary,variant:int)->void:
	var id:=str(plan.id)
	var fingerprint:=hash(plan)
	model.rebuild(plan,variant)
	total+=1
	check(hash(plan)==fingerprint,id+" model changed the saved plan")
	var pieces:=model.find_children("*","MeshInstance3D",true,false)
	meshes+=pieces.size()
	peak=maxi(peak,pieces.size())
	check(not pieces.is_empty(),id+" has no visible model")
	var trims:=0
	for part:MeshInstance3D in pieces:
		var label:=str(part.name)
		if part.mesh==null:continue
		var bounds:=part.mesh.get_aabb()
		if not (part.transform.is_finite() and bounds.position.is_finite() and bounds.size.is_finite()):check(false,id+" invalid bounds "+label)
		if not NewDetails.any(func(prefix):return label.begins_with(prefix)):continue
		inspected+=1
		check(part.mesh.get_surface_count()==1,id+" should batch "+label)
		if label=="FacadeFittings":trims+=1
		for surface in part.mesh.get_surface_count():
			var geometry:=part.mesh.surface_get_arrays(surface)
			var vertices:PackedVector3Array=geometry[Mesh.ARRAY_VERTEX]
			check(vertices.size()>0,id+" empty detail "+label)
			for vertex:Vector3 in vertices:
				if not vertex.is_finite():
					check(false,id+" invalid detail vertex "+label)
					break
	if trims>0:fittings+=1
	if Styles.age_of(id)==0:check(trims==0,id+" Stone Age changed")

func _initialize()->void:
	run.call_deferred()

func timber_details(age:int,zone:String)->PackedVector3Array:
	var plan:=Styles.get_plan("house@"+str(age))
	model.rebuild(Regional.adapt("house",age,plan,zone,"wood"),2)
	var panel:=model.find_child("FacadeFittings",true,false) as MeshInstance3D
	if panel==null:return PackedVector3Array()
	return panel.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

func run()->void:
	var full:bool="full" in OS.get_cmdline_user_args()
	start=Time.get_ticks_msec()
	for era in [1,3]:
		var cold:=timber_details(era,"cold")
		var hot:=timber_details(era,"monsoon")
		check(not cold.is_empty() and not hot.is_empty() and cold!=hot,"A timber house needs distinct regional screens at age "+str(era))
		check(hot==timber_details(era,"monsoon"),"Screen geometry must survive a rebuild")
	for age in 7:
		var entries:=0
		for id:String in Styles.Defaults.data:
			if Styles.age_of(id)!=age:continue
			var plan:=Styles.get_plan(id)
			var kind:=id.get_slice("@",0)
			inspect(plan,total%8)
			entries+=1
			if (full or kind=="house") and Regional.applies(kind,age,plan):
				for zone:String in Zones:
					var goods:Array=Regional.GOODS if full else [Regional.preference(zone,kind)[0]]
					for good:String in goods:
						var adapted:=Regional.adapt(kind,age,plan,zone,good)
						inspect(adapted,total%8)
			if entries%6==0:
				await process_frame
				if full:print("PROGRESS ",age," ",entries," ",total," ",issues," ",(Time.get_ticks_msec()-start)/1000.)
		print("REGION_AGE ",age," catalogue=",entries," built=",total," decorated=",fittings," issues=",issues," seconds=",(Time.get_ticks_msec()-start)/1000.)
		Model.clear_cache()
	check(fittings>0 and inspected>=fittings,"No facade measurements")
	print("DOMESTIC_REGIONS models=",total," decorated=",fittings," meshes=",meshes," peak=",peak," details=",inspected," issues=",issues)
	model.free()
	Model.clear_cache()
	await process_frame
	quit(int(issues>0))
