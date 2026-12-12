extends SceneTree
const Detail=preload("res://scripts/detail_view.gd")
const Foundation=preload("res://scripts/house_foundation.gd")
const Model=preload("res://scripts/house_plan_model.gd")
class Hillside:
	extends Detail
	var slope:=Vector2(.05,-.18)
	func display_height(x:float,z:float)->float:return 3.+slope.dot(Vector2(x,z))

var failures:=0
var checks:=0
func check(ok:bool,reason:String)->void:
	checks+=1
	if not ok:
		push_error(reason)
		failures+=1

func _initialize():run.call_deferred()
func run()->void:
	var hill:=Hillside.new()
	root.add_child(hill)
	for age in range(7):
		for kind in ["house","hall","hunter"]:
			for rotation in [0.,PI,.64]:
				hill.foundation_surfaces.clear()
				var model:=hill.create_designed_building(kind,age)
				hill.add_child(model)
				model.position=Vector3(0,3,0)
				model.rotation.y=rotation
				var plan:=hill.placed_design(model,{})
				var label:="%s age=%d yaw=%.2f"%[kind,age,rotation]
				Foundation.fit(model,plan,hill.display_height)
				var support:MeshInstance3D=model.get_node_or_null("HouseFoundation")
				check(support!=null,"Missing support "+label)
				if support==null:
					model.free()
					continue
				hill.register_stair_surfaces(model)
				var skirt:PackedVector3Array=support.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for i in range(0,skirt.size(),6):
					var top:=skirt[i]
					var base:=skirt[i+5]
					var ground:=hill.display_height(top.x,top.z)
					check(top.y>=ground and base.y<ground,"Exposed edge or buried floor "+label)
				var walk:Array=model.get_meta("foundation_walk")
				var nf:int=Model.Plan.plan_geometry(plan).floors.size()
				if rotation==0. and kind=="house" and age==0:check(walk.size()>nf+1,"The downhill door needs several steps")
				for i in range(nf,walk.size()):
					var tread:Array=walk[i]
					var mid:Vector2=(tread[0][0]+tread[0][2])*.5
					check(is_equal_approx(hill.step_support(mid.x,mid.y,tread[1]),maxf(tread[1],hill.display_height(mid.x,mid.y))),"Walk surface follows tread "+label)
					if i>nf and tread[1]<walk[i-1][1]:check(walk[i-1][1]-tread[1]<=.191,"Unsafe riser "+label)
				model.free()
	hill.slope=Vector2.ZERO
	var flat:=hill.create_designed_building("house",0)
	hill.add_child(flat)
	flat.position.y=3.
	Foundation.fit(flat,hill.placed_design(flat,{}),hill.display_height)
	check(not flat.has_node("HouseFoundation") and flat.position.y==3.,"No foundation mesh on flat ground or in a cached design")
	Model.clear_cache()
	hill.queue_free()
	print("HOUSE_FOUNDATION ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
