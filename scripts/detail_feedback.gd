extends RefCounted

const CLIPS:={
	"order":preload("res://assets/audio/detail/order.wav"),
	"chop":preload("res://assets/audio/detail/chop.wav"),
	"stone":preload("res://assets/audio/detail/stone.wav"),
	"fall":preload("res://assets/audio/detail/fall.wav"),
	"delivery":preload("res://assets/audio/detail/delivery.wav")
}

static func order(view: Node3D,point: Vector2) -> void:
	var marker:=MeshInstance3D.new()
	var ring:=TorusMesh.new()
	ring.inner_radius=1.18;ring.outer_radius=1.55;ring.rings=36;ring.ring_segments=6
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color=Color("#f9c967")
	ring.material=paint;marker.mesh=ring;marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.name="OrderPulse";view.add_child(marker)
	marker.position=Vector3(point.x,view.display_height(point.x,point.y)+0.38,point.y)
	marker.scale=Vector3(0.8,0.4,0.8)
	var tween:=marker.create_tween().set_parallel(true)
	tween.tween_property(marker,"scale",Vector3(2.2,0.2,2.2),0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(paint,"albedo_color:a",0.0,0.48).set_delay(0.24)
	tween.chain().tween_callback(marker.queue_free)
	var sound:=AudioStreamPlayer.new()
	view.add_child(sound);sound.stream=CLIPS.order;sound.volume_db=-12
	sound.finished.connect(sound.queue_free);sound.play()

static func work_sound(view: Node3D,where: Vector3,kind: String) -> void:
	var camera:=view.get_viewport().get_camera_3d()
	if camera==null or camera.global_position.distance_to(view.to_global(where))>220:return
	if view.get_tree().get_node_count_in_group("detail_work_sounds")>=8:return
	var sound:=AudioStreamPlayer3D.new()
	view.add_child(sound);sound.add_to_group("detail_work_sounds")
	sound.position=where+Vector3.UP;sound.stream=CLIPS[kind]
	sound.pitch_scale=0.94+0.12*fposmod(where.x*0.41+where.z*0.35,1.0)
	sound.unit_size=22;sound.max_distance=220;sound.volume_db=-8
	sound.finished.connect(sound.queue_free);sound.play()

static func fell(view: Node3D,mesh: Mesh,where: Vector3,size: float,angle: float) -> void:
	var pivot:=Node3D.new()
	pivot.name="FallingTree";view.add_child(pivot);pivot.position=where;pivot.rotation.y=angle
	var crown:=MeshInstance3D.new()
	pivot.add_child(crown);crown.mesh=mesh;crown.scale=Vector3.ONE*size
	var tween:=pivot.create_tween()
	tween.tween_property(crown,"rotation:x",1.45,0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(work_sound.bind(view,where,"fall"))
	tween.tween_property(crown,"scale",Vector3.ZERO,0.6).set_delay(0.45)
	tween.tween_callback(pivot.queue_free)
