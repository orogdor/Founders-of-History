extends "res://tools/envelope/render_cards.gd"
## Match each economic building to the first era in which it can be placed.
const Buildings=preload("res://scripts/research_portraits.gd")
const View=preload("res://scripts/detail_view.gd")
const Rules=preload("res://data/build_rules.json")

func render()->void:
	var args:=OS.get_cmdline_user_args()
	var output:=args[0] if not args.is_empty() else Buildings.ATLAS
	var ids:=Buildings.keys()
	var result:=Image.create_empty(Buildings.COLUMNS*Buildings.SIDE,ceili(float(ids.size())/Buildings.COLUMNS)*Buildings.SIDE,false,Image.FORMAT_RGBA8)
	setup()
	stage.msaa_3d=Viewport.MSAA_4X
	var view:=View.new()
	var failed:=false
	for i in ids.size():
		var kind:String=ids[i]
		var age:=int(Rules.data.age[kind])
		var node:=view.create_designed_building(kind,age)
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
			result.blit_rect(square,Rect2i(Vector2i.ZERO,square.get_size()),Buildings.cell(i).position)
		else:
			push_error("Empty portrait for "+kind)
			failed=true
		node.free()
		print("PORTRAIT ",i," ",kind," ",extent)
	var status:=result.save_png(output)
	view.free()
	Model.clear_cache()
	View.clear_baked_buildings()
	stage.free()
	await process_frame
	quit(1 if failed or status!=OK else 0)
