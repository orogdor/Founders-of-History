extends PanelContainer
## A small, non-modal placement strip. The main view still handles camera
## dragging, ray casting, touch emulation and normal keyboard shortcuts.
const Works=preload("res://scripts/public_spaces.gd")
const C=Works.C
const Art=preload("res://scripts/civic_art.gd")
const Medals=preload("res://scripts/ui_action_art.gd")
const UI=preload("res://scripts/ui_theme.gd")
const Tips:={
	"square":"From the Bronze Age, the square has a hero notice board and a market from 07:00 to 12:00 and 17:00 to 18:00.",
	"seat":"Neighbours stop here to rest.",
	"lamp":"Lights the street from dusk until dawn.",
	"game":"Two neighbours can play a game here.",
	"play":"Children play here outside school hours.",
	"music":"A musician plays while neighbours clap along.",
	"garden":"Residents tend the flowers in their free time.",
	"timber":"A wooden fence blocks walking. Leave a gap for access.",
	"stone":"A stone fence blocks walking. Leave a gap for access.",
	"road":"A permanent route that walkers and carts prefer.",
	"remove":"Select a public object, then confirm removal."
}
var host:Node
var town:Dictionary
var ctx:Dictionary
var runtime:Dictionary
var kind:String
var era:int
var yaw:=0.
var start:Variant
var pending:Variant
var location:=Vector2.INF
var ghost:Node3D
var caption:Label
var status:Label
var apply_button:Button
var turn_button:Button
var last_hover:=Vector2.INF
var refresh_left:=0.
var texture:TextureRect
var last_key:=[]

static func icon(key:String,age:int)->String:
	if key=="remove":return "res://assets/ui/medallions/tools.webp"
	return "res://assets/town_life/icons/%s_%d.webp"%[key,age]

static func cost_line(p:Dictionary,age:int)->String:
	var price:=C.cost(p,age)
	var bits:=PackedStringArray()
	for key in price:
		bits.append("%s %s"%[int(price[key]),TranslationServer.translate("wood" if key=="wood" else "stone")])
	return " · ".join(bits)

static func catalogue(dock:Control,city:Dictionary,dimensions:Vector2,filter:String)->void:
	var age:=int(dock.host.game.ages[int(city.team)])
	var parent:Dictionary=dock.host.game.cities[dock.host.active_city_index]
	var placed:=Works.has_square(parent)
	var found:=false
	for key:String in C.KINDS+["remove"]:
		var title:String=TranslationServer.translate("Remove") if key=="remove" else C.title(key,age)
		if not filter.is_empty() and not (title+" "+key+" "+TranslationServer.translate(Tips[key])).to_lower().contains(filter.to_lower()):continue
		var text:String=TranslationServer.translate("Town life")
		if key!="remove":
			text=cost_line(C.create(key,Vector2.ZERO,0.,Vector2.RIGHT),age)
			if key in C.LINES:text+=" / "+("4 m" if key=="road" else "2 m")
		var enabled:=key!="square" or not placed
		if not enabled:text=TranslationServer.translate("Already built")
		var card:Button=dock.make_card(title,icon(key,age),text,dock.choose_public.bind(key),enabled,dimensions)
		card.name="Civic_"+key
		card.tooltip_text+="\n"+TranslationServer.translate(Tips[key])
		var picture:TextureRect=card.get_child(0)
		picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not enabled:card.modulate=Color(.68,.69,.68)
		dock.row.add_child(card)
		found=true
	if not found:
		var message:=Label.new()
		message.text=TranslationServer.translate("No structures found.")
		message.add_theme_font_size_override("font_size",14)
		dock.row.add_child(message)

func setup(owner_host:Node,key:String)->void:
	name="TownLifePlacement"
	host=owner_host
	kind=key
	ctx=host.current_build_context()
	town=host.game.cities[host.active_city_index]
	runtime=host.ensure_city_runtime(ctx)
	era=int(host.game.ages[0])
	add_theme_stylebox_override("panel",UI.gilt(11,12,8,Color(1.46,1.46,1.49)))
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	add_child(row)
	texture=Medals.picture("medallions/tools",Vector2(53,50))
	texture.texture=load(icon(kind,era))
	row.add_child(texture)
	var info:=VBoxContainer.new()
	info.add_theme_constant_override("separation",1)
	info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(info)
	caption=Label.new()
	caption.add_theme_font_override("font",UI.bold())
	caption.add_theme_color_override("font_color",Color("ffdb88"))
	caption.add_theme_font_size_override("font_size",16)
	caption.clip_text=true
	info.add_child(caption)
	status=Label.new()
	status.add_theme_font_size_override("font_size",13)
	status.clip_text=true
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.max_lines_visible=2
	status.custom_minimum_size.y=34
	info.add_child(status)
	add_button(row,"return",tr("Menu"),back)
	turn_button=add_button(row,"rotate",tr("New line") if kind in C.LINES else tr("Rotate"),rotate_item)
	turn_button.visible=kind!="remove"
	apply_button=add_button(row,"accept",tr("Confirm"),confirm)
	apply_button.visible=false
	add_button(row,"close",tr("Done"),cancel)
	reflow()
	get_viewport().size_changed.connect(reflow)
	prompt()

func add_button(row:HBoxContainer,medal:String,title:String,action:Callable)->Button:
	var button:=Medals.medal(medal,title,action)
	button.custom_minimum_size=Vector2(63,52)
	button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	button.focus_mode=Control.FOCUS_NONE
	row.add_child(button)
	return button

func reflow()->void:
	var width:float=get_viewport_rect().size.x
	var narrow:=width<704.
	texture.visible=not narrow
	for child in get_child(0).get_children():
		if child is Button:
			child.text="" if narrow else child.tooltip_text
			child.custom_minimum_size.x=43 if narrow else 70
	size=Vector2(minf(width-14,735),75)
	position=Vector2((width-size.x)*.5,clampf(get_viewport_rect().size.y*.073,42.,92.))

func active()->bool:
	return is_instance_valid(host) and host.city_created and host.can_build_on_detail() and not host.settler_mode and host.battle_view==null and is_same(host.current_build_context(),ctx) and int(ctx.team)==0 and is_instance_valid(host.detail_root)

func _process(delta:float)->void:
	if not active():cancel();return
	if host.menu_open:return
	if int(host.game.ages[0])!=era:
		era=int(host.game.ages[0])
		texture.texture=load(icon(kind,era))
		prompt()
		if pending!=null:preview(pending)
	if pending!=null or host.dragging:return
	refresh_left-=delta
	if refresh_left>0.:return
	refresh_left=.056
	var screen:=get_viewport().get_mouse_position()
	if get_global_rect().has_point(screen):return
	var hit:Variant=host.detail_point(screen)
	if hit!=null:
		var at:=snap(Vector2(hit.x,hit.z))
		if at!=last_hover or last_key!=[runtime.nav.revision,era]:
			last_hover=at
			last_key=[runtime.nav.revision,era]
			preview(at)

func snap(point:Vector2)->Vector2:
	return C.joint(ctx,kind,point.snapped(Vector2(.25,.25)))

func cancel()->void:
	if is_instance_valid(ghost):ghost.queue_free()
	if is_instance_valid(host) and host.town_tool==self:host.town_tool=null
	set_process(false)
	queue_free()

func back()->void:
	cancel()
	host.game_hud.dock_menu.build_category="commons"
	host.game_hud.dock_menu.open_menu("build")

func inform(message:String,warning:=false)->void:
	status.text=message
	status.tooltip_text=message
	status.add_theme_color_override("font_color",Color("ffad89") if warning else Color("f0e2bc"))

func prompt()->void:
	caption.text=tr("Remove") if kind=="remove" else C.title(kind,era)
	inform(tr(Tips[kind]))
	last_hover=Vector2.INF

func rotate_item()->void:
	if kind in C.LINES:
		start=null
		pending=null
		apply_button.visible=false
		prompt()
	else:
		yaw=wrapf(yaw+PI/12.,-PI,PI)
	if location.is_finite():preview(location)

func right_click()->void:
	if pending!=null or start!=null:
		pending=null
		start=null
		apply_button.visible=false
		prompt()
		if is_instance_valid(ghost):ghost.queue_free()
	else:cancel()

func candidate(point:Vector2)->Dictionary:
	if kind=="remove":return Works.picked(ctx,point)
	if kind in C.LINES:
		if start==null:return {}
		return C.create(kind,start,0.,point)
	return C.create(kind,point,yaw)

func tap(screen:Vector2,touch:bool)->void:
	if not active():cancel();return
	var hit:Variant=host.detail_point(screen)
	if hit==null:return
	var point:=snap(Vector2(hit.x,hit.z))
	if kind in C.LINES and start==null:
		var existing:=Works.picked(ctx,point)
		var fence_end:bool=kind!="road" and existing.get("kind","") in ["timber","stone"] and absf(absf(C.local(existing,point).x)-existing.length*.5)<.05
		if not fence_end and not runtime.nav.is_open(point.x,point.y):
			inform(tr("Choose an open starting point."),true)
			return
		start=point
		preview(point)
		return
	if touch or kind=="remove":
		pending=point
		preview(point)
		apply_button.visible=not candidate(point).is_empty()
		return
	submit(point)

func confirm()->void:
	if pending==null:return
	var point:Vector2=pending
	pending=null
	apply_button.visible=false
	submit(point)

func submit(point:Vector2)->void:
	if not active():cancel();return
	var p:=candidate(point)
	if p.is_empty():return
	if kind=="remove":
		if not Works.remove(town,ctx,runtime,p):return
	else:
		var reason:=Works.place(town,ctx,runtime,p,era,float(host.game.time))
		if not reason.is_empty():
			inform(tr(reason),true)
			return
	host.preview_site_cache.clear()
	if is_instance_valid(host.detail_root.commons):
		host.detail_root.commons.sync(float(host.game.time),era,host.daylight_hour())
	if kind=="square":
		host.update_status(tr("Construction started. The gathering place opens in %d s.")%int(C.entries(ctx).back().readyAt-host.game.time))
		cancel()
		return
	if kind in C.LINES:start=point
	last_hover=point
	if is_instance_valid(ghost):ghost.queue_free()
	inform(tr("Choose the next point or start a new line.") if kind in C.LINES else tr("Choose another spot or finish."))

func preview(point:Vector2)->void:
	location=point
	if is_instance_valid(ghost):ghost.queue_free()
	ghost=Node3D.new()
	ghost.name="PublicWorksPreview"
	host.detail_root.add_child(ghost)
	var p:=candidate(point)
	if p.is_empty() or (kind in C.LINES and p.length<1.):
		if kind=="remove":inform(tr(Tips.remove));return
		var pin:=point if start==null else Vector2(start)
		outline(C.create("lamp",pin),Color("ffdb88"))
		inform(tr("Choose the first point.") if start==null else tr("Choose the next point or start a new line."))
		return
	var reason:="" if kind=="remove" else Works.error(town,ctx,runtime,p,era,false)
	var tint:=Color("fd9266") if not reason.is_empty() or kind=="remove" else Color("76f1bf")
	var display:=C.title(p.kind,era)
	if kind=="remove":
		caption.text=tr("Remove %s?")%display
		inform(tr("Materials are not refunded. Confirm to remove."),true)
	else:
		caption.text=display+"  ·  "+cost_line(p,era)
		if kind in C.LINES:caption.text+="  ·  %.1f m"%p.length
		inform(tr(reason) if not reason.is_empty() else tr("Choose the end point.") if kind in C.LINES else tr("Place here or rotate with R."),not reason.is_empty())
	if p.length>Works.LIMIT:return
	outline(p,tint)
	if kind=="remove":return
	if kind in C.LINES:
		var ground:=ArtGround.new(host.detail_root.display_height,era)
		if kind=="road":ground.street(p);ground.draw(ghost)
		else:
			var n:=maxi(1,roundi(p.length/2.))
			var span:=float(p.length)/n
			for i in n:
				var pos:=C.at(p,Vector2((i+.5)*span-p.length*.5,0.))
				var part:=preview_mesh(kind,pos,p.yaw)
				part.scale.x=span*.5
	else:
		preview_mesh(kind,C.center(p),p.yaw)
		if kind=="square":
			for i in C.BENCH_COUNT:
				var seat:=C.at(p,C.seat_offset(i))
				preview_mesh("seat",seat,atan2(p.x-seat.x,p.z-seat.y))
			if era>0:
				preview_mesh("board",C.at(p,C.BOARD),p.yaw)
				preview_mesh("stand",C.at(p,C.STAND),p.yaw)
			for offset in C.POSTS:preview_mesh("lamp",C.at(p,offset),p.yaw)

const ArtGround=preload("res://scripts/civic_ground.gd")

func preview_mesh(key:String,q:Vector2,rotation_y:float)->MeshInstance3D:
	var mesh:=Art.instance(ghost,key,era,Vector3(q.x,host.detail_root.display_height(q.x,q.y)+.11,q.y),rotation_y)
	mesh.transparency=.26
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh

func outline(p:Dictionary,tint:Color)->void:
	var stroke:=ImmediateMesh.new()
	var material:=StandardMaterial3D.new()
	material.albedo_color=tint
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.no_depth_test=true
	material.render_priority=3
	var polygon:=C.polygon(p,.06)
	var edge:=C.polygon(p,.18)
	stroke.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
	for i in polygon.size():
		var j:=(i+1)%polygon.size()
		for q:Vector2 in [polygon[i],polygon[j],edge[j],edge[j],edge[i],polygon[i]]:
			stroke.surface_add_vertex(Vector3(q.x,host.detail_root.display_height(q.x,q.y)+.09,q.y))
	stroke.surface_end()
	var rim:=MeshInstance3D.new()
	rim.mesh=stroke
	ghost.add_child(rim)
