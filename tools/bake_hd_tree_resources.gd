extends SceneTree
## The tree branchlet cards are ImageTextures in binary resources, rather
## than raster source files. Rebuild them only in the separate HD project.

const TREE_DIR:="assets/cosmo-trees"
const CARDS:=["01","04","05","06","07"]

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0].path_join(TREE_DIR)):
		push_error("Give the separate HD project as the only argument.")
		quit(2)
		return
	var project:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	var stage:=args[0].simplify_path().trim_suffix("/")
	if stage.to_lower()==project.to_lower():
		push_error("The tree bake requires a separate target.")
		quit(2)
		return
	for card: String in CARDS:
		var file:="branchlet_"+card
		var art:=load("res://"+TREE_DIR+"/"+file+".res") as Texture2D
		var image:=art.get_image()
		image.clear_mipmaps()
		image.convert(Image.FORMAT_RGBA8)
		var size:=image.get_size()*2
		image.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		var raw:=image.get_data()
		var relief:=PackedByteArray()
		relief.resize(size.x*size.y)
		for y in size.y:
			for x in size.x:
				var index:=y*size.x+x
				var offset:=index*4
				var coverage:=float(raw[offset+3])/255.0
				var value:=float(raw[offset])*0.21+float(raw[offset+1])*0.72+float(raw[offset+2])*0.07
				var fiber:=sin(float(x+y)*2.39996)*sin(float(y)*1.41421)
				relief[index]=clampi(roundi(128.0+((value-118.0)*0.46+fiber*2.35)*coverage),0,255)
				for k in 3:raw[offset+k]=clampi(roundi(float(raw[offset+k])+fiber*coverage*2.35),0,255)
		image=Image.create_from_data(size.x,size.y,false,Image.FORMAT_RGBA8,raw)
		var height:=Image.create_from_data(size.x,size.y,false,Image.FORMAT_L8,relief)
		image.generate_mipmaps()
		height.generate_mipmaps()
		var base:=stage.path_join(TREE_DIR).path_join(file)
		var color_status:=ResourceSaver.save(ImageTexture.create_from_image(image),base+".res",ResourceSaver.FLAG_COMPRESS)
		var height_status:=ResourceSaver.save(ImageTexture.create_from_image(height),base+"_height.res",ResourceSaver.FLAG_COMPRESS)
		if color_status!=OK or height_status!=OK:
			push_error("Unable to save tree texture "+file)
			quit(3)
			return
		print("HD_TREE_CARD ",file," ",size)
	quit()
