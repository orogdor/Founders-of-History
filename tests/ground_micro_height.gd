extends SceneTree
const Ground=preload("res://scripts/detail_ground_material.gd")
const Source="res://assets/painted/nature/ground_micro_height.png"
func _initialize()->void:
	run.call_deferred()
func run()->void:
	var h:Texture2D=load(Source)
	if h==null or h.get_size()!=Vector2(512,512):quit(1);return
	var plate:=h.get_image()
	if plate==null or not plate.has_mipmaps():quit(2);return
	var variance:=Vector3.ZERO
	var edge:=0.
	for i in range(0,512,7):
		for j in range(0,512,7):
			var a:=plate.get_pixel(i,j);var b:=plate.get_pixel((i+27)%512,(j+63)%512)
			var m:=Vector3(a.r,a.g,a.b)
			var n:=Vector3(b.r,b.g,b.b)
			var delta:Vector3=(m-n).abs()
			variance+=delta
		var x:=plate.get_pixel(i,0);var y:=plate.get_pixel(i,511)
		edge+=absf(x.r-y.r)+absf(x.g-y.g)+absf(x.b-y.b)
	var mat:=Ground.make_material(Color("687752"),.2)
	var map:Texture2D=mat.get_shader_parameter("ground_micro_height")
	var passed:=variance.min_axis_index()>=0 and minf(variance.x,minf(variance.y,variance.z))>200. and edge<8. and map==h
	print("GROUND_MICRO_MAP ",h.get_size()," mips=",plate.get_mipmap_count()," variations=",variance," wrap=",edge," bound=",map==h)
	quit(0 if passed else 1)
