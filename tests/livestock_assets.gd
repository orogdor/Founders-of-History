extends SceneTree

const Motion=preload("res://scripts/animal_motion.gd")
const Herd=preload("res://scripts/mythic_livestock.gd")
var failures:=0

func _initialize() -> void:run.call_deferred()

func check(condition: bool, label: String) -> void:
	if not condition:
		failures+=1
		push_error(label)

func run() -> void:
	for species: String in ["horse","ox","sheep","goat"]:
		var scene:=load("res://assets/livestock/"+species+".glb") as PackedScene
		var animal: Node3D=scene.instantiate()
		root.add_child(animal)
		var meshes:=animal.find_children("*","MeshInstance3D",true,false)
		var coat: BaseMaterial3D=meshes[0].get_active_material(0)
		check(coat.vertex_color_use_as_albedo,species+" coat was lost on import")
		var skeleton: Skeleton3D=animal.find_children("*","Skeleton3D",true,false)[0]
		check(skeleton.get_bone_count()==16,species+" skeleton")
		var player: AnimationPlayer=animal.find_child("AnimationPlayer",true,false)
		for clip: String in ["idle","walk","run","graze"]:
			check(player.has_animation(clip),species+" "+clip)
		Motion.pose(animal,"walk",0.0,0.0)
		var front:=skeleton.find_bone("front_L")
		var rest:=skeleton.get_bone_pose_rotation(front)
		Motion.pose(animal,"walk",0.2,0.0)
		var step:=skeleton.get_bone_pose_rotation(front)
		check(rest.angle_to(step)>0.025,species+" front leg is stationary")
		Motion.pose(animal,"walk",0.2,0.0)
		check(step.angle_to(skeleton.get_bone_pose_rotation(front))<0.002,species+" moves while paused")
		animal.free()
	for herd_size: int in [0,2,4,6]:
		var herd:=Herd.build({"mythicHerd":herd_size})
		var count:=0
		for member: Node3D in herd.get_children():count+=int(member.visible)
		check(count==herd_size,"Visible herd differs from saved count")
		herd.free()
	print("LIVESTOCK_ASSETS failures=",failures)
	quit(int(failures>0))
