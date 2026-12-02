extends SceneTree
const Catalog=preload("res://scripts/mythic_catalog.gd")
var checks:=0
var failures:=0

func check(ok: bool,message: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(message)

func _initialize() -> void:run.call_deferred()

func has_motion(animation: Animation,bone_hint: String="",minimum_angle:=.015) -> bool:
	for track in animation.get_track_count():
		if animation.track_get_type(track)!=Animation.TYPE_ROTATION_3D or animation.track_get_key_count(track)<2:continue
		if not bone_hint.is_empty() and not str(animation.track_get_path(track)).contains(bone_hint):continue
		var first: Quaternion=animation.track_get_key_value(track,0)
		for i in range(1,animation.track_get_key_count(track)):
			var value: Quaternion=animation.track_get_key_value(track,i)
			if first.angle_to(value)>minimum_angle:return true
	return false

func run() -> void:
	var models:=0;var triangles:=0
	for kind: String in Catalog.KINDS:
		var shapes: Dictionary={}
		for version in range(1,6):
			var key:="%s_%d"%[kind,version]
			check(ResourceLoader.exists("res://assets/mythic/portraits/"+key+".png"),key+" portrait is missing")
			for far: bool in [false,true]:
				var path:="res://assets/mythic/models/"+key+("_far" if far else "")+".glb"
				if not ResourceLoader.exists(path):check(false,path+" is missing");continue
				var scene: PackedScene=load(path);var model:=scene.instantiate();root.add_child(model);models+=1
				var count:=0;var signature: Array=[];var low:=INF;var high:=-INF;var textured:=false
				for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
					for surface in mesh.mesh.get_surface_count():
						var material:=mesh.get_active_material(surface)
						if material is BaseMaterial3D and material.albedo_texture!=null:textured=textured or material.albedo_texture.get_width()>=256
						var data:=mesh.mesh.surface_get_arrays(surface);var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
						var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX];count+=indices.size()/3 if not indices.is_empty() else vertices.size()/3
						signature.append(hash(vertices))
						for v: Vector3 in vertices:
							if not v.is_finite():check(false,key+" has invalid geometry");break
							var placed: Vector3=mesh.global_transform*v
							low=minf(low,placed.y);high=maxf(high,placed.y)
				check(count>200 and count<=(2400 if far else 25000),key+" geometry budget: "+str(count))
				check(textured,key+" lost its embedded texture during import or export")
				check(low>-.05 and high>float(Catalog.entry(kind).height)*.88 and high<float(Catalog.entry(kind).height)*1.12,key+(" far" if far else " near")+" scale or ground origin is wrong: "+str([low,high]))
				if not far:
					triangles+=count;shapes[hash(signature)]=true
					var skeletons:=model.find_children("*","Skeleton3D",true,false)
					check(skeletons.size()==1 and skeletons[0].get_bone_count()>=17,key+" has no usable skeleton")
					var player: AnimationPlayer=model.find_child("AnimationPlayer",true,false)
					check(player!=null,key+" has no animation player")
					if player:
						var clips: Array=["idle","walk","run","attack","sleep","death"]
						if Catalog.flying(kind):clips.append("fly")
						for clip: String in clips:
							check(player.has_animation(clip) and player.get_animation(clip).length>=1.8,key+" missing usable "+clip)
							if player.has_animation(clip):check(has_motion(player.get_animation(clip),"",.004 if clip=="sleep" else .015),key+" has a frozen "+clip+" animation")
						check(has_motion(player.get_animation("walk"),"upper"),key+" walk does not move its limbs")
						if Catalog.flying(kind):check(has_motion(player.get_animation("fly"),"wing"),key+" flight does not flap its wings")
				model.free()
		check(shapes.size()==5,kind+" does not have five geometry variants")
	print("MYTHIC_ASSETS_CHECKS=",checks," FAILURES=",failures," MODELS=",models," NEAR_TRIANGLES=",triangles)
	quit(0 if failures==0 else 1)
