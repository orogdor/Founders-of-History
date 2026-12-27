extends SceneTree
# godot --headless -s tests/late_roof_weather.gd
const Model=preload("res://scripts/house_plan_model.gd")
const Painted=Model.PaintedMaterials
var failures:=0
var checks:=0

func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:
		failures+=1
		push_error(message)

func _initialize()->void:run.call_deferred()

func shared_finish()->void:
	# A workshop has both wall and roof panels in the same finish. Never
	# paint the wall with the roof's snow setting, whichever one is drawn first.
	for first_roof in [true,false]:
		var source:=StandardMaterial3D.new()
		source.albedo_texture=GradientTexture2D.new()
		source.heightmap_texture=GradientTexture2D.new()
		source.set_meta("painted_family","period_corrugation")
		source.set_meta("painted_depth",.012)
		var parent:=Node3D.new()
		for roof in [first_roof,not first_roof,true]:
			var panel:=MeshInstance3D.new()
			panel.mesh=BoxMesh.new()
			panel.mesh.material=source
			if roof:
				panel.set_meta("house_roof",true)
				panel.material_override=source
			parent.add_child(panel)
		Painted.apply_relief(parent)
		var sample:ShaderMaterial
		for panel:MeshInstance3D in parent.get_children():
			var finish:=panel.get_active_material(0) as ShaderMaterial
			var roof:=panel.has_meta("house_roof")
			check(finish!=null and finish.get_shader_parameter("roof_pigment")==roof,"Shared roof/side finish leaked")
			if roof:
				if sample!=null:check(sample==finish,"Duplicate weather material")
				sample=finish
		check(not source.has_meta("painted_roof"),"Changed the original wall finish")
		parent.free()

func house(age:int)->void:
	var plan:=Model.Period.get_plan("house@"+str(age))
	var model:=Model.from_design(plan,0,true)
	Painted.apply_stock(model,0)
	Painted.apply_relief(model)
	var exposed:=0
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not mesh.has_meta("house_roof") or mesh.mesh==null:continue
		for i in mesh.mesh.get_surface_count():
			var shader:=mesh.get_active_material(i) as ShaderMaterial
			if shader==null:continue
			if shader.shader==Painted.RELIEF_SHADER and shader.get_shader_parameter("roof_pigment"):exposed+=1
			elif shader.shader.resource_path.ends_with("/heritage_surface.gdshader"):exposed+=1
	check(exposed>0,"No winter cover for house "+str(age))
	print("Roof ",age," ",plan.roofMat," ",exposed," snow-aware surfaces")
	model.free()

func run()->void:
	shared_finish()
	for era in range(3,7):house(era)
	Model.clear_cache()
	print("LATE_ROOF_WEATHER ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
