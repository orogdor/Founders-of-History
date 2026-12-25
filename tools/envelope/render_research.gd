extends "res://tools/envelope/render_cards.gd"
## Match each economic building to the first era in which it can be placed.
const Buildings=preload("res://scripts/research_portraits.gd")
const View=preload("res://scripts/detail_view.gd")
const Rules=preload("res://data/build_rules.json")
const Proportions=preload("res://scripts/building_proportions.gd")

func render()->void:
	var args:=OS.get_cmdline_user_args()
	var output:=args[0] if not args.is_empty() else Buildings.ATLAS
	var ids:=Buildings.keys()
	var result:=Image.create_empty(Buildings.COLUMNS*Buildings.SIDE,ceili(float(ids.size())/Buildings.COLUMNS)*Buildings.SIDE,false,Image.FORMAT_RGBA8)
	setup()
	stage.size=Vector2i.ONE*Buildings.SIDE*2
	stage.msaa_3d=Viewport.MSAA_4X
	# Low evening sun from the left, as on the painted pictures beside these.
	for light:Node in stage.get_children():
		if light is WorldEnvironment:
			light.environment.ambient_light_color=Color("c9d3e4");light.environment.ambient_light_energy=.42
			light.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC;light.environment.tonemap_exposure=1.18
		elif light is DirectionalLight3D and light.shadow_enabled:
			light.light_color=Color("ffe3b4");light.light_energy=1.28;light.rotation_degrees=Vector3(-38,-52,0)
	var ground:=backdrop()
	var view:=View.new()
	var failed:=false
	for i in ids.size():
		var kind:String=ids[i]
		var age:=int(Rules.data.age[kind])
		# The building that the game raises, not the starting sheet of the designer.
		var node:=view.create_designed_building(kind,age,Proportions.fresh(kind,age))
		if node==null:
			push_error("Missing design for "+kind)
			failed=true
			continue
		stage.add_child(node)
		var bounds:=AABB()
		for item:Node in [node]+node.find_children("*","MeshInstance3D",true,false):
			if not item is MeshInstance3D or not item.mesh:continue
			var rect:AABB=item.global_transform*item.mesh.get_aabb()
			bounds=bounds.merge(rect) if bounds.size!=Vector3.ZERO else rect
		var centre:=bounds.get_center()
		camera.position=centre+Vector3(10,16 if kind in ["story_circle","theater","field"] else 10,20)*maxf(1.,bounds.size.length()/12.)
		camera.look_at(centre)
		camera.force_update_transform()
		var projected:=camera.global_transform.affine_inverse()*bounds
		camera.size=maxf(.1,maxf(projected.size.x,projected.size.y)*1.03)
		await process_frame
		await RenderingServer.frame_post_draw
		var image:=stage.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		var extent:=image.get_used_rect()
		if extent.has_area():
			var span:=maxi(extent.size.x,extent.size.y)
			var square:=Image.create_empty(span+8,span+8,false,Image.FORMAT_RGBA8)
			square.blit_rect(image,extent,(square.get_size()-extent.size)/2)
			square.resize(Buildings.SIDE,Buildings.SIDE,Image.INTERPOLATE_LANCZOS)
			square.fix_alpha_edges()
			var cell:Image=ground.duplicate()
			cell.blend_rect(square,Rect2i(Vector2i.ZERO,square.get_size()),Vector2i.ZERO)
			result.blit_rect(cell,Rect2i(Vector2i.ZERO,cell.get_size()),Buildings.cell(i).position)
		else:
			push_error("Empty portrait for "+kind)
			failed=true
		node.free()
		print("PORTRAIT ",i," ",kind," ",extent)
	result.convert(Image.FORMAT_RGB8)
	var status:=result.save_png(output) if output.ends_with(".png") else result.save_webp(output,true,.93)
	if status==OK and args.is_empty():
		var list:=FileAccess.open("res://data/research_building_sheet.json",FileAccess.WRITE)
		list.store_string(JSON.stringify(ids,"",false))
	view.free()
	Model.clear_cache()
	View.clear_baked_buildings()
	stage.free()
	await process_frame
	quit(1 if failed or status!=OK else 0)

## A hall of blue air behind the building, brightest where the building stands.
func backdrop()->Image:
	var side:=Buildings.SIDE
	var out:=Image.create_empty(side,side,false,Image.FORMAT_RGBA8)
	for y in side:
		for x in side:
			var at:=Vector2(x+.5,y+.5)/side-Vector2(.5,.52)
			var air:=clampf(1.-at.length()*1.75,0.,1.)
			var floor_:=smoothstep(.02,.34,at.y)
			var colour:=Color("0c1d2e").lerp(Color("47708f"),pow(air,1.15))
			out.set_pixel(x,y,colour.lerp(Color("2b2a24").lerp(Color("6e5f45"),air),floor_*.55))
	return out
