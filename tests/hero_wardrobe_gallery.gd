extends SceneTree
## Use a rendering backend: godot --resolution 1536x1240 --script res://tests/hero_wardrobe_gallery.gd -- /tmp/gallery
## Both portraits use identical light, seed, angle and framing for each pair.
const Marker=preload("res://scripts/world_marker_models.gd")
const Campaign=preload("res://scripts/hero_campaign.gd")
const Roaming=preload("res://scripts/roaming_heroes.gd")
const Hero=preload("res://scripts/hero_wardrobe.gd")
const Preview=preload("res://scripts/wardrobe_preview.gd")
const Humans=preload("res://scripts/human_factory.gd")
const Rig=preload("res://scripts/human_rig.gd")
const TITLES:={"sun":"Päikesekandja","raven":"Kaarnavanne","grove":"Metsavaht","myth":"Merevaim"}
const AGES:=["Kiviaeg","Pronksiaeg","Rauaaeg"]
const STYLES:=["grove","sun","raven"]
var sheet:Control
var failed:=false
var serif:=SystemFont.new()
var sans:=SystemFont.new()

func _initialize()->void:
	run.call_deferred()

func box(x:float,y:float,w:float,h:float,col:String)->void:
	var r:=ColorRect.new()
	r.color=Color(col)
	r.position=Vector2(x,y)
	r.size=Vector2(w,h)
	sheet.add_child(r)

func label(t:String,x:float,y:float,w:float,h:float,sz:int,mode:int,col:String,title:=false)->void:
	var node:=Label.new()
	node.text=t
	node.add_theme_font_override("font",serif if title else sans)
	node.add_theme_font_size_override("font_size",sz)
	node.add_theme_color_override("font_color",Color(col))
	node.horizontal_alignment=mode
	node.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	node.position=Vector2(x,y)
	node.size=Vector2(w,h)
	sheet.add_child(node)

func portrait(era:int,style:String,x:int,y:int,width:int,height:int,close_up:=false,marker_id:=-1)->void:
	var view:=Preview.new()
	view.set_equipment_stage()
	sheet.add_child(view)
	view.position=Vector2(x,y)
	view.size=Vector2(width,height)
	var seed_value:=380 if marker_id<0 else marker_id
	var look:=Hero.look(era,seed_value,style)
	var actor:Node3D
	if marker_id>=0 and not style.is_empty():
		var state:={"ages":[era],"cities":[]}
		var character:={"id":marker_id,"name":Roaming.NAMES[marker_id],"age":era}
		look=Campaign.look(state,character)
		if look.style!=style:failed=true
		Marker.add_hero(view.pivot,look,era,marker_id)
		actor=view.pivot.get_node("HeroActor")
	else:
		var kit:Dictionary={} if style.is_empty() else look.kit
		actor=Humans.create("man",era,"",seed_value,0,look.kind,look.issue,look.grade,kit)
		view.pivot.add_child(actor)
	# Normalize the world-map display scale to the workshop, both sides alike.
	actor.scale=Vector3.ONE*1.66
	var rig:=Rig.find_skeleton(actor)
	if rig==null or not rig.has_meta("human_rig"):
		failed=true
		return
	rig.get_meta("human_rig").apply_pose({"hip_y":.5,"poses":{
		"upperArm_L":Vector3(-.06,0,.11),"upperArm_R":Vector3(-.06,0,-.11),
		"forearm_L":Vector3(-.14,0,0),"forearm_R":Vector3(-.14,0,0)}})
	rig.force_update_all_bone_transforms()
	var mask:=actor.find_child("HelmetFront",true,false)
	var suit:=actor.find_child("ArmourForge",true,false)
	if (mask!=null)!=(not style.is_empty() and era>0) or (suit!=null)!=(not style.is_empty()):
		printerr("Unexpected silhouette ",era," ",style)
		failed=true
	var center:=1.530 if close_up else 1.403
	view.camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	view.camera.size=1.216 if close_up else 1.377
	view.camera.position=Vector3(0,center+.19,3.)
	view.camera.look_at(Vector3(0,center,0))
	view.pivot.rotation.y=.33

func save(dir:String,name:String)->void:
	if DisplayServer.get_name()!="headless" and dir!="":
		for k in 3:await process_frame
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if image.save_png(dir.path_join(name+".png"))!=OK:failed=true
	sheet.free()
	await process_frame

func begin()->void:
	sheet=Control.new()
	root.add_child(sheet)
	box(0,0,1536,1240,"111b1d")

func run()->void:
	root.size=Vector2i(1536,1240)
	var dir:=OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	if not dir.is_empty():DirAccess.make_dir_recursive_absolute(dir)
	serif.font_names=["DejaVu Serif","Georgia","Times New Roman"]
	sans.font_names=["DejaVu Sans","Arial"]
	begin()
	for row in 2:
		var y:=row*610+7
		label("Tavasõdurid" if row==0 else "Kangelased",26,y,600,63,32,0,"f4e3bf",true)
		if row==0:label("FOUNDERS OF HISTORY     /     VARUSTUS",865,y+2,645,63,17,2,"b8c5c6")
		box(26,y+63,1484,1,"8a7858")
		for era in 3:
			var x:=26+era*500
			portrait(era,"" if row==0 else STYLES[era],x,y+76,484,478)
			var title:String=AGES[era] if row==0 else TITLES[STYLES[era]]
			label(title,x,y+555,484,47,24,1,"eaece6")
	await save(dir,"tavasodurid-kangelased")
	begin()
	label("Rauaaja kangelased",26,6,800,65,32,0,"f4e3bf",true)
	label("FOUNDERS OF HISTORY     /     VARUSTUS",865,8,645,63,17,2,"b8c5c6")
	box(26,73,1484,1,"8a7858")
	for i in 4:
		var style:String=Hero.options(2)[i]
		var x:=26+(i%2)*750
		var y:=86+(i/2)*570
		portrait(2,style,x,y,734,508,true)
		var title:String=TITLES[style]+("  ·  mütoloogiline" if style=="myth" else "")
		label(title,x,y+509,734,47,24,1,"eaece6")
	await save(dir,"rauaaja-kangelased")
	begin()
	for row in 2:
		var era:=row+1
		var y:=row*610+7
		var style:String=STYLES[era]
		label(AGES[era],26,y,600,63,32,0,"f4e3bf",true)
		if row==0:label("FOUNDERS OF HISTORY     /     VARUSTUS",865,y+2,645,63,17,2,"b8c5c6")
		box(26,y+63,1484,1,"8a7858")
		for column in 2:
			var x:=26+column*750
			portrait(era,"" if column==0 else style,x,y+76,734,478,false,row)
			var title:String="Tavasõdur" if column==0 else "Kangelane "+Roaming.NAMES[row]+"  ·  "+TITLES[style]
			label(title,x,y+555,734,47,24,1,"eaece6")
	await save(dir,"sodur-ja-kangelane")
	print("HERO_GALLERY portraits=14 pass=",not failed)
	quit(1 if failed else 0)
