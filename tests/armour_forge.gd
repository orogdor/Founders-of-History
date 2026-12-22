extends SceneTree
## godot --headless --path . -s tests/armour_forge.gd
## With a display, pass -- <output-dir> to save the real workshop's viewport,
## or -- <output-dir> gallery to compare the same man and material three ways.
## Add 'atelier' to see three new cuts, or 'details' for multiple angles.
const Ui=preload("res://scripts/ui_theme.gd")
const Forge=preload("res://scripts/armour_forge.gd")
const Workshop=preload("res://scripts/equipment_workshop.gd")
const Issue=preload("res://scripts/wardrobe_issue.gd")
const Profiles=preload("res://scripts/forge_profiles.gd")
const Tailor=preload("res://scripts/tailor_outfits.gd")
const Cases:=[
	["man_at_arms","mil_plate_cuirass","wide"],
	["bronze_axeman","mil_bronze_cuirass","asym"],
	["infantry","mil_mail_shirt","clean"],
	["spearman","mil_hide_armor","long"],
	["bronze_axeman","mil_leather_cuirass","asym"],
	["knight","mil_mail_hauberk","wide"],
	["crossbowman","mil_gambeson","clean"],
]
var checks:=0
var failures:=0
var largest:=0
var far_peak:=0
var out:=""
func check(ok: bool,msg: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL: ",msg)

func _initialize() -> void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	run.call_deferred()

func validate_mesh(mesh: Mesh,body: String,skin: Skin=null) -> void:
	check(mesh!=null and mesh.get_surface_count()==1,body+" single surface")
	if mesh==null:return
	var arr:=mesh.surface_get_arrays(0)
	var pos: PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var norm: PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var valid:=true
	var nonflat:=true
	for i: int in pos.size():
		if not pos[i].is_finite() or not norm[i].is_finite() or norm[i].length_squared()<.95:
			valid=false
			break
	for i: int in range(0,idx.size(),3):
		var a:=pos[idx[i]]
		var b:=pos[idx[i+1]]
		var c:=pos[idx[i+2]]
		if (b-a).cross(c-a).length_squared()<1e-17:
			nonflat=false
			break
	check(valid,body+" finite vertices and normals")
	check(nonflat,body+" no collapsed faces")
	largest=maxi(largest,idx.size()/3)
	far_peak=maxi(far_peak,int(mesh.get_meta("forge_far_faces",0)))
	check(mesh.get_meta("forge_far_faces",0)>0 and mesh.get_meta("forge_far_faces")<=mini(1650,idx.size()/6),body+" simplified distance surface")
	check(idx.size()<=3*7400 and idx.size()>3*500,body+" triangle budget "+str(idx.size()/3))
	if skin==null:
		check(arr[Mesh.ARRAY_BONES]==null,body+" stand without skin")
		return
	var bones: PackedInt32Array=arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
	var good:=bones.size()==4*pos.size() and weights.size()==bones.size()
	for i: int in pos.size():
		var total:=0.
		for j: int in 4:
			var offset:=4*i+j
			total+=weights[offset]
			if weights[offset]<0. or bones[offset]<0 or bones[offset]>=skin.get_bind_count():
				good=false
		if absf(total-1.)>.0002:good=false
	check(good,body+" valid shared skeleton and normalized skin weights")

func validate_spec(body: String) -> void:
	var d:=Forge.defaults(body)
	check(Forge.clean(body,{})=={} and Forge.clean(body,null)=={} and Forge.clean(body,{"bad_key":0})=={},body+" old save and junk opt out")
	check(Forge.clean(body,{"chest_width":"bad","buckle":INF,"belt_width":NAN,"mythic":3}).is_empty(),body+" non-numeric and nonfinite fields rejected")
	var abnormal:=Forge.clean(body,{"left_count":10,"right_count":0,"left_width":999,"right_width":2,"hem_count":-17,"edge_tint":"steel","stat":"bonus"})
	check(abnormal.left_width==100 and abnormal.right_width==100 and abnormal.hem_count==0,body+" clamped and mirrored")
	check(abnormal.left_count==Forge.ranges(body).left_count[1] and abnormal.edge_tint=="natural" and not abnormal.has("stat"),body+" no material/stat overrides")
	check(Forge.clean(body,JSON.parse_string(JSON.stringify(d)))==d,body+" JSON round trip")
	var seed_a:=RandomNumberGenerator.new()
	var seed_b:=RandomNumberGenerator.new()
	seed_a.seed=211;seed_b.seed=211
	check(Forge.randomize(body,seed_a)==Forge.randomize(body,seed_b),body+" reproducible variation")
	var base:=Forge.build(body,d)
	validate_mesh(base,body)
	var tinted:=d.duplicate()
	tinted.cloth_tint="forest"
	tinted.polish=100
	tinted.badge_x=14
	tinted.badge_y=98
	tinted.badge_size=34
	check(Forge.build(body,tinted)==base,body+" tint, badge placement or polish reuses geometry")
	for style: String in Forge.CHEST_LABELS:
		var adjusted:=d.duplicate()
		adjusted.chest_style=style
		if style not in Forge.chest_styles(body):
			check(Forge.clean(body,adjusted).chest_style=="smooth",body+" rejected incompatible breast "+style)
		elif style!="smooth":
			var next:=Forge.build(body,adjusted)
			check(next.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],body+" geometric breast "+style)
			validate_mesh(next,body+" "+style)
	for cap: int in [0,1]:
		var probe:=d.duplicate()
		probe.mythic=true
		var limits:=Forge.ranges(body)
		for key: String in limits:probe[key]=limits[key][cap]
		for style: String in Forge.chest_styles(body):
			probe.chest_style=style
			validate_mesh(Forge.build(body,probe),body+" extreme "+style+" "+str(cap))
	for key: String in ["chest_curve","chest_width","chest_ridge","collar","left_width","left_angle","left_curve","left_count","left_height","left_overlap","waist_width","belt_width","buckle","hem_flare","hem_curve","hem_length","hem_count","hem_overlap"]:
		var next:=d.duplicate()
		next[key]=0 if next[key]!=0 else 1
		var candidate:=Forge.build(body,next)
		check(candidate.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],body+" geometric control "+key)
	for shape: String in Forge.SHOULDER_LABELS:
		var spec:=Forge.clean(body,{"left_shape":shape,"right_shape":"round","mirror":false})
		var legal:=shape in Forge.shoulder_shapes(body)
		check(spec.left_shape==(shape if legal else "round") and spec.right_shape=="round",body+" compatible independent shoulder "+shape)
		spec.mirror=true
		spec=Forge.clean(body,spec)
		check(spec.left_shape==spec.right_shape,body+" mirrored shoulder "+shape)
		if legal and shape!="round":
			var cap:=Forge.build(body,spec)
			check(cap.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],body+" geometric cap "+shape)
			validate_mesh(cap,body+" cap "+shape)
	for shape: String in Forge.HEM_LABELS:
		var legal:=shape in Forge.hem_shapes(body)
		var spec:=Forge.clean(body,{"hem_shape":shape,"hem_count":1})
		check(spec.hem_shape==(shape if legal else "round"),body+" compatible hem "+shape)
		if legal and shape!="round":
			var hem:=Forge.build(body,spec)
			check(hem.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],body+" geometric hem "+shape)
			validate_mesh(hem,body+" hem "+shape)
	var one:=d.duplicate()
	one.mirror=false
	var a:=Forge.handles(body,one)
	one.left_width=96
	var b:=Forge.handles(body,one)
	check(a.left_width!=b.left_width and a.right_width==b.right_width,body+" independent shoulders")

func validate_atelier(body: String) -> void:
	var v2:=Forge.defaults(body)
	for key: String in ["collar_style","buckle_style","drape_style","drape_length","border_style"]:v2.erase(key)
	var d:=Forge.clean(body,v2)
	check(d==Forge.defaults(body),body+" precision v1 compatible defaults")
	check(Forge.clean(body,{"drape_length":-140}).drape_length==0 and Forge.clean(body,{"drape_length":120}).drape_length==100,body+" panel length clamped")
	var base:=Forge.build(body,d)
	if "lamellar" in Forge.chest_styles(body):
		var far_recipe:=d.duplicate()
		far_recipe.chest_style="lamellar"
		var layout:=Forge.Form.new()
		layout.bake(far_recipe,{})
		var points:=layout.vertices
		var valid:=true
		var pointed_tiles:=0
		for i: int in range(0,layout.far_indices.size(),3):
			var a:=layout.far_indices[i]
			var b:=layout.far_indices[i+1]
			var c:=layout.far_indices[i+2]
			if mini(a,mini(b,c))<0 or maxi(a,maxi(b,c))>=points.size():
				valid=false
				break
			if roundi(layout.colours[a].r*16)!=Forge.Form.SCALE_TILE:continue
			var normal: Vector3=(points[c]-points[a]).cross(points[b]-points[a])
			if normal.dot(layout.normals[a])<=0.:valid=false
			pointed_tiles+=1
		check(valid and pointed_tiles==3*4*16,body+" far mesh retains staggered scale edges")
	var plain:=d.duplicate()
	plain.drape_length=0
	check(Forge.build(body,plain)==base,body+" inactive length changes no geometry")
	check(("brigandine" in Forge.chest_styles(body))==(body in ["mil_mail_hauberk","mil_plate_cuirass"]),body+" studded jack only on later-era metal cuts")
	for group: Array in [
		["collar_style",Forge.COLLAR_LABELS,Forge.collar_styles(body)],
		["buckle_style",Forge.BUCKLE_LABELS,Forge.buckle_styles(body)],
		["drape_style",Forge.DRAPE_LABELS,Forge.drape_styles(body)],
		["border_style",Forge.BORDER_LABELS,Forge.border_styles(body)]]:
		var field: String=group[0]
		for id: String in group[1]:
			var probe:=d.duplicate()
			probe[field]=id
			var safe:=Forge.clean(body,probe)
			var ok: bool=id in group[2]
			check(safe[field]==(id if ok else d[field]),body+" valid "+field+" "+id)
			if not ok or d[field]==id:continue
			check(Forge.clean(body,JSON.parse_string(JSON.stringify(safe)))==safe,body+" JSON "+id)
			var changed:=Forge.build(body,safe)
			if field=="border_style":
				check(changed==base,body+" decorative pattern reuses mesh "+id)
				continue
			var pos: PackedVector3Array=changed.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			check(pos!=base.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],body+" geometric choice "+id)
			validate_mesh(changed,body+" "+id)
			if field=="drape_style":
				safe.drape_length=99
				var longer:=Forge.build(body,safe)
				check(pos!=longer.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],body+" length of "+id)
		var bad: Dictionary={}
		bad[field]=["junk"]
		check(Forge.clean(body,bad).is_empty(),body+" non-string variant rejected "+field)
	var rng:=RandomNumberGenerator.new()
	rng.seed=781
	for i: int in 24:
		var recipe:=Forge.randomize(body,rng)
		var coherent:=true
		for field: String in ["left_shape","right_shape","collar_style","buckle_style","border_style"]:
			if not recipe.mythic and recipe[field] in Forge.FANTASY:coherent=false
		check(coherent and recipe==Forge.clean(body,recipe),body+" random choice remains usable "+str(i))
	var limits:=Forge.ranges(body)
	for cap: int in [0,1]:
		var probe:=d.duplicate()
		probe.mythic=true
		for field: String in limits:probe[field]=limits[field][cap]
		probe.collar_style=Forge.collar_styles(body)[-1]
		probe.buckle_style=Forge.buckle_styles(body)[-1]
		probe.left_shape=Forge.shoulder_shapes(body)[-1]
		probe.drape_style=Forge.drape_styles(body)[-1]
		for chest: String in Forge.chest_styles(body):
			probe.chest_style=chest
			probe.hem_shape="pennon" if cap==1 else "rider"
			validate_mesh(Forge.build(body,probe),body+" simultaneous limits "+chest+" "+str(cap))

func shot(dialog: Workshop,tag: String) -> void:
	if out.is_empty():return
	for i: int in 3:await process_frame
	await RenderingServer.frame_post_draw
	var pic: Image=dialog.preview.get_child(0).get_texture().get_image()
	check(pic.save_png(out.path_join(tag+".png"))==OK,"wrote "+tag)
	print("Shot ",tag," ",pic.get_size())

func run() -> void:
	root.gui_embed_subwindows=true
	root.size=Vector2i(1536,960)
	TranslationServer.set_locale("et")
	Tailor.data()
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		out=args[0]
		DirAccess.make_dir_recursive_absolute(out)
	if not out.is_empty() and args.has("gallery"):
		await gallery()
		print("ARMOUR_GALLERY checks=",checks," failures=",failures)
		quit(1 if failures>0 else 0)
		return
	check(not Forge.supports("mil_plate_carrier") and not Forge.supports("mil_team_coat") and Forge.clean("",{"mythic":true}).is_empty(),"no medieval geometry on unrelated uniforms")
	for row: Array in Cases:
		var kind: String=row[0]
		var cut: String=row[1]
		if args.has("quick") and cut not in ["mil_plate_cuirass","mil_gambeson"]:continue
		var kit:=Profiles.armour({},cut,row[2])
		kit.armour_forge.mythic=true
		kit.armour_forge.cloth_tint="forest"
		kit.armour_forge.edge_tint="natural"
		var plain:={"body":cut}
		var dialog:=Workshop.new()
		dialog.popup_window=false
		root.add_child(dialog)
		dialog.open(kind,0,"standard","standard",plain)
		dialog.size=Vector2i(1360,820)
		dialog.position=(root.size-dialog.size)/2
		await process_frame
		check(dialog.actor.find_child("ArmourForge",true,false)==null,cut+" no overlay for existing kit")
		dialog.precision.toggle.button_pressed=true
		dialog.precision.switch("chest")
		dialog.replace(kit)
		await process_frame
		var meshes:=dialog.actor.find_children("ArmourForge","MeshInstance3D",true,false)
		check(meshes.size()==1,cut+" exactly one skinned shell")
		if meshes.size()==1:
			var obj:=meshes[0] as MeshInstance3D
			check(obj.skin!=null and obj.skin==obj.get_parent().skin and obj.get_node_or_null(obj.skeleton) is Skeleton3D,cut+" same rig")
			validate_mesh(obj.mesh,cut+" live",obj.skin)
			dialog.preview.distance=2.31;dialog.preview.forge_height=1.20
			dialog.preview.frame()
			dialog.preview.pivot.rotation.y=.27
			await shot(dialog,cut)
			if cut in ["mil_plate_cuirass","mil_gambeson"]:
				for chest: String in Forge.chest_styles(cut):
					if chest=="smooth":continue
					var design:=kit.duplicate(true)
					design.armour_forge.chest_style=chest
					design.armour_forge.mythic=false
					dialog.replace(design)
					await shot(dialog,chest)
				dialog.replace(kit)
			if cut=="mil_plate_cuirass":
				for yaw: float in [0.,1.43,2.95]:
					dialog.preview.pivot.rotation.y=yaw
					await shot(dialog,cut+str(yaw))
				for style: String in ["light","long","asym"]:
					dialog.replace(Profiles.armour(kit,cut,style))
					dialog.preview.pivot.rotation.y=-.3
					await shot(dialog,style)
				debug_positions(dialog)
				var posted:=kit.duplicate(true)
				posted.armour_mark="wing"
				posted.armour_forge.badge_x=90
				posted.armour_forge.badge_y=70
				posted.armour_forge.badge_size=18
				dialog.replace(posted)
				await shot(dialog,"offset_wing")
				var onbody:=dialog.actor.find_child("ArmourForge",true,false) as MeshInstance3D
				var shader:=onbody.material_override as ShaderMaterial
				var dr: Vector3=shader.get_shader_parameter("badge_drag")
				check(shader.get_shader_parameter("badge")==2 and dr.is_equal_approx(Vector3(.90,.70,.18)),"badge and placement supplied to live shader")
				for phase: float in [.15,.52]:
					dialog.motion.apply(dialog.actor,phase,true,"")
					var rig:=onbody.get_node(onbody.skeleton) as Skeleton3D
					rig.force_update_all_bone_transforms()
					debug_positions(dialog)
					await shot(dialog,"walking"+str(phase))
			dialog.replace(plain)
			check(dialog.actor.find_child("ArmourForge",true,false)==null,cut+" old cut restored")
		dialog.queue_free()
		await process_frame
		validate_spec(cut)
		validate_atelier(cut)
	check(Forge.forms.size()<=Forge.FORM_LIMIT and Forge.paints.size()<=Forge.PAINT_LIMIT,"bounded caches")
	print("ARMOUR_FORGE checks=",checks," failures=",failures," peak triangles=",largest," far=",far_peak)
	quit(1 if failures>0 else 0)

func debug_positions(dialog: Workshop) -> void:
	var points:=Forge.handles("mil_plate_cuirass",dialog.draft.armour_forge,dialog.actor)
	for key: String in points:
		check(points[key].is_finite() and points[key].y>.5 and points[key].y<1.78,"projected "+key)


## The plates below come directly from the native equipment viewport; only
## the two captions are added outside it. Nothing is redrawn over the model.
func gallery() -> void:
	var cut:="mil_plate_cuirass"
	var kind:="man_at_arms"
	var labels:=[
		["Sile rinnaturvis","Ümarad õlad · kaarjas alläär"],
		["Kattuvad ribad","Eri õlad · jaotatud alläär"],
		["Soomusplaadid","Tiivulised õlad · terav alläär"],
	]
	var details:=[
		{"chest_style":"smooth","left_shape":"round","left_width":60,"left_height":62,"left_count":3,"mythic":true,
			"hem_count":3,"hem_shape":"round","hem_length":52,"hem_curve":60,"badge_size":27},
		{"chest_style":"banded","left_shape":"square","left_width":66,"left_height":47,"left_count":4,
			"mirror":false,"right_shape":"leaf","right_width":17,"right_height":24,"right_count":1,
			"hem_shape":"tabs","hem_count":1,"hem_length":33,"belt_width":56,"buckle":47},
		{"chest_style":"lamellar","left_shape":"wing","left_width":54,"left_angle":46,"left_height":74,"left_count":2,
			"hem_shape":"pointed","hem_count":2,"hem_length":57,"hem_flare":42,"hem_curve":78,"collar":68},
	]
	var extra:=OS.get_cmdline_user_args().has("details")
	if OS.get_cmdline_user_args().has("atelier") or extra:
		labels=[
			["Metsavaht","Ristpaelad · volditud sall"],
			["Päikesevaht","V-kujulised plaadid · kõrge krae"],
			["Koidutiib","Grifi suled · lehvikkrae"],
		]
		details=[
			{"chest_style":"crosswrap","left_shape":"mantle","left_count":1,"left_width":39,"left_height":42,
				"hem_shape":"rider","hem_count":1,"hem_length":68,"collar_style":"shawl","buckle_style":"lozenge",
				"border_style":"braid","cloth_tint":"forest","polish":33},
			{"chest_style":"chevron","left_shape":"crested","left_count":3,"left_width":66,"left_height":70,
				"hem_shape":"pennon","hem_count":2,"hem_length":48,"collar_style":"gorget","buckle_style":"round",
				"border_style":"frets","drape_style":"kite","drape_length":35,"cloth_tint":"ochre","polish":66},
			{"chest_style":"ribbed","left_shape":"gryphon","left_count":2,"left_width":62,"left_height":76,
				"hem_shape":"pointed","hem_count":3,"hem_length":64,"collar_style":"fan","buckle_style":"rose",
				"border_style":"runes","drape_style":"twin","drape_length":48,"cloth_tint":"forest","mythic":true,"polish":80},
		]
		if extra:
			details.append({"chest_style":"brigandine","left_shape":"square","left_count":2,"left_width":40,"left_height":36,
				"hem_shape":"rider","hem_count":1,"hem_length":54,"collar_style":"rolled","buckle_style":"lozenge",
				"border_style":"vine","drape_style":"fork","drape_length":65,"cloth_tint":"navy","polish":48})
	var spec:=Profiles.helmet({"body":cut},"mil_great_helm","pointed")
	spec.forge_helmet.metal_tone="dark"
	var dialog:=Workshop.new()
	dialog.popup_window=false
	root.add_child(dialog)
	dialog.open(kind,0,"standard","standard",spec)
	dialog.size=Vector2i(1360,820)
	dialog.position=(root.size-dialog.size)/2
	await process_frame
	dialog.precision.toggle.button_pressed=true
	dialog.precision.switch("chest")
	if OS.get_cmdline_user_args().has("far"):
		dialog.preview.get_child(0).mesh_lod_threshold=256.
	var shots: Array[ImageTexture]=[]
	for i: int in details.size():
		var d:=Forge.defaults(cut)
		d.cloth_tint="forest"
		d.edge_tint="natural"
		d.polish=66
		d.merge(details[i],true)
		spec.armour_forge=d
		dialog.replace(Issue.clean(kind,spec))
		dialog.preview.pivot.rotation.y=.215
		dialog.preview.distance=2.84
		dialog.preview.forge_height=1.255
		dialog.preview.frame()
		for k: int in 4:await process_frame
		await RenderingServer.frame_post_draw
		check(dialog.draft.armour_forge==Forge.clean(cut,d),"authored comparison "+str(i))
		check(dialog.actor.find_child("ArmourForge",true,false)!=null,"game shell "+str(i))
		var pic: Image=dialog.preview.get_child(0).get_texture().get_image()
		check(pic.get_pixel(4,4).v>.035 and pic.get_pixel(pic.get_width()/2,pic.get_height()/2)!=pic.get_pixel(4,4),"visible actor "+str(i))
		check(pic.save_png(out.path_join("ruu-"+str(i+1)+".png"))==OK,"saved frame "+str(i))
		shots.append(ImageTexture.create_from_image(pic))
		if extra:
			for yaw: float in [0.,1.32,2.81]:
				dialog.preview.pivot.rotation.y=yaw
				await shot(dialog,"angle-"+str(i+1)+"-"+str(yaw))
			dialog.preview.distance=1.89
			dialog.preview.forge_height=1.29
			dialog.preview.pivot.rotation.y=-.25
			dialog.preview.frame()
			await shot(dialog,"detail-"+str(i+1))
	dialog.queue_free()
	await process_frame
	if extra:return
	var w:=shots[0].get_width()
	var h:=shots[0].get_height()
	var page:=SubViewport.new()
	page.size=Vector2i(w*3,h+104)
	page.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(page)
	var paper:=ColorRect.new()
	paper.size=page.size
	paper.color=Color("111e23")
	page.add_child(paper)
	for i: int in shots.size():
		var panel:=TextureRect.new()
		panel.texture=shots[i]
		panel.position=Vector2(w*i,0)
		panel.size=Vector2(w,h)
		paper.add_child(panel)
		if i>0:
			var rule:=ColorRect.new()
			rule.color=Color("394548")
			rule.size=Vector2(2,page.size.y)
			rule.position=Vector2(w*i-1,0)
			paper.add_child(rule)
		for line: int in 2:
			var text:=Label.new()
			text.text=labels[i][line]
			text.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			text.position=Vector2(w*i,h+(8 if line==0 else 50))
			text.size=Vector2(w,43)
			text.add_theme_font_override("font",Ui.bold() if line==0 else Ui.font())
			text.add_theme_font_size_override("font_size",29 if line==0 else 23)
			text.add_theme_color_override("font_color",Color("f1c884" if line==0 else "cedadb"))
			paper.add_child(text)
	for i: int in 3:await process_frame
	await RenderingServer.frame_post_draw
	var picture: Image=page.get_texture().get_image()
	check(picture.save_png(out.path_join("Founders-ruu-variandid.png"))==OK,"saved comparison")
	page.free()
