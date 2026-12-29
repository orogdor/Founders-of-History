extends Control
## Stable logical canvas, scaled uniformly to the PC window. Centralised control
## creation keeps the short pages keyboard-friendly and the artwork unwarped.
const Ui=preload("res://scripts/ui_theme.gd")
const Art=preload("res://scripts/gilt_box.gd")
const Kit=preload("res://scripts/player_kit.gd")
const Journey=preload("res://scripts/player_journey.gd")
const Arms=preload("res://scripts/player_arms.gd")
const BOOK_SIZE:=Vector2(1088.,622.)
const PAPER:=Color("f1e4c7")
const FAINT:=Color("b8c2c3")
const GOLD:=Color("f4d18c")
const OK:=Color("a7daaf")
const BAD:=Color("f89c79")
const DARK:=Color("081726cf")
var s:Node
var base:Control
var canvas:Control
var toast:Label
var tooltip:Label
var art_cache:Dictionary={}
var actor:Node3D
var preview:SubViewport
var signature:=""
var turn:=.50
var p:Dictionary={}
var a:Dictionary={}

func setup(owner_:Node)->void:
	s=owner_
	theme=Ui.shared()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new()
	shade.color=Color(.012,.026,.037,.58)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	base=Panel.new()
	base.add_theme_stylebox_override("panel",Ui.window_box(0.))
	base.size=BOOK_SIZE
	add_child(base)
	resized.connect(layout)
	layout()
	prepare_mirror()
	hide()

func layout()->void:
	if not is_instance_valid(base):return
	var scale_:=clampf(minf(size.x/(BOOK_SIZE.x+62.),size.y/(BOOK_SIZE.y+70.)),.38,1.8)
	base.scale=Vector2.ONE*scale_
	base.position=((size-BOOK_SIZE*scale_)*.5).round()

func clear_page()->void:
	if is_instance_valid(canvas):
		base.remove_child(canvas)
		canvas.queue_free()
	canvas=Control.new()
	# All captions have already been translated with player_hero context.
	# Running them through the general dictionary again changes names and
	# homonyms such as the Estonian "Side" (bandage).
	canvas.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.add_child(canvas)
	p=s.p
	a=s.stats
	toast=label("",31.,572.,1026.,32.,17,OK,true)
	toast.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func message(line:String)->void:
	if is_instance_valid(toast):toast.text=line

func panel(rect:Rect2,style:StyleBox)->Panel:
	var control:=Panel.new()
	control.mouse_filter=Control.MOUSE_FILTER_IGNORE
	control.position=rect.position
	control.size=rect.size
	control.add_theme_stylebox_override("panel",style)
	canvas.add_child(control)
	return control

func label(line:String,x:float,y:float,width:float,height:float,pt:=17,color:=PAPER,middle:=false,wrap:=false,title:=false)->Label:
	var l:=Label.new()
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.position=Vector2(x,y)
	l.size=Vector2(width,height)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER if middle else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",Ui.title_font() if title else Ui.bold() if pt>=18 else Ui.font())
	l.add_theme_font_size_override("font_size",pt)
	l.add_theme_color_override("font_color",color)
	l.add_theme_constant_override("line_spacing",1)
	if wrap:l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text=true
	l.text=line
	canvas.add_child(l)
	return l

func heading(words:String,x:float,y:float,width:float,pt:=20)->Label:
	return label(words,x,y,width,37.,pt,GOLD,true,false,true)

func image(tex:Texture2D,x:float,y:float,width:float,height:float,crop:=false)->TextureRect:
	var rect:=TextureRect.new()
	rect.texture=tex
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED if crop else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.position=Vector2(x,y)
	rect.size=Vector2(width,height)
	rect.clip_contents=true
	canvas.add_child(rect)
	return rect

func art(key:String)->Texture2D:
	if not art_cache.has(key):art_cache[key]=load("res://assets/ui/"+key+".webp")
	return art_cache[key]

func btn(caption:String,x:float,y:float,width:float,height:float,callback:Callable,on:=false,hint:="",pt:=17)->Button:
	var b:=Button.new()
	b.focus_mode=Control.FOCUS_NONE
	b.text=caption
	b.clip_text=true
	b.tooltip_text=hint
	b.position=Vector2(x,y)
	b.add_theme_font_size_override("font_size",pt)
	for state:String in ["normal","hover","pressed","disabled"]:
		b.add_theme_stylebox_override(state,Ui.button_plate("pressed" if on and state=="normal" else state,3.,2.))
	b.size=Vector2(width,height)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	if callback.is_valid():b.pressed.connect(callback)
	else:b.disabled=true
	canvas.add_child(b)
	return b

func primary(caption:String,x:float,y:float,width:float,height:float,callback:Callable)->Button:
	var b:=btn(caption,x,y,width,height,callback)
	Ui.make_primary(b)
	return b

func divider(x:float,y:float,width:float)->void:
	var line:=Ui.divider(10.)
	line.position=Vector2(x,y)
	line.size=Vector2(width,10.)
	canvas.add_child(line)

func metric(caption:String,value:String,x:float,y:float,width:float,colour:=PAPER)->void:
	label(caption,x,y,width*.60,24.,16,FAINT)
	var tail:=label(value,x+width*.50,y,width*.50,24.,17,colour)
	tail.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT

func gauge(caption:String,colour:String,ratio:float,x:float,y:float,w:float)->void:
	var track:=TextureRect.new()
	track.texture=Art.kit("gauge")
	track.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	track.mouse_filter=Control.MOUSE_FILTER_IGNORE
	track.position=Vector2(x,y)
	track.size=Vector2(w,21.)
	canvas.add_child(track)
	var inner:=image(Art.kit("gauge_"+colour),x+3.,y+3.,(w-6.)*clampf(ratio,0.,1.),15.)
	inner.stretch_mode=TextureRect.STRETCH_SCALE
	var title:=label(caption,x,y-1.,w,22.,15,Color.WHITE,true)
	title.add_theme_constant_override("outline_size",4)
	title.add_theme_color_override("font_outline_color",Color("08131b"))

## Single transparent portrait viewport. A new picture is only requested on a
## gear change or explicit turn, never on every frame of the inventory.
func prepare_mirror()->void:
	preview=SubViewport.new()
	preview.name="HeroPortrait"
	preview.transparent_bg=true
	preview.own_world_3d=true
	preview.render_target_update_mode=SubViewport.UPDATE_DISABLED
	preview.size=Vector2i(516,676)
	preview.msaa_3d=Viewport.MSAA_2X
	add_child(preview)
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.12
	camera.position=Vector3(0.,.94,7.)
	preview.add_child(camera)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0,0,0,0)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("f3f5ff")
	env.ambient_light_energy=.77
	camera.environment=env
	for row in [[Vector3(-29.,-31.,0.),Color("ffe7bf"),1.35],[Vector3(-18.,161.,0.),Color("fff1dc"),1.75]]:
		var light:=DirectionalLight3D.new()
		light.rotation_degrees=row[0]
		light.light_color=row[1]
		light.light_energy=row[2]
		preview.add_child(light)

func mirror(x:float,y:float,w:float,h:float)->void:
	if not is_instance_valid(actor) or signature!=s.signature:
		if is_instance_valid(actor):actor.free()
		actor=Arms.third_person(p,a,int(p.age))
		preview.add_child(actor)
		turn=Arms.pose_portrait(actor)
		actor.rotation.y=turn
		signature=s.signature
		preview.render_target_update_mode=SubViewport.UPDATE_ONCE
	image(preview.get_texture(),x,y,w,h)
	btn("‹",x+5.,y+h-44.,35.,34.,rotate_hero.bind(-.62),false,tr("Turn left","player_hero"),25)
	btn("›",x+w-40.,y+h-44.,35.,34.,rotate_hero.bind(.62),false,tr("Turn right","player_hero"),25)

func rotate_hero(amount:float)->void:
	if not is_instance_valid(actor):return
	turn+=amount
	actor.rotation.y=turn
	preview.render_target_update_mode=SubViewport.UPDATE_ONCE
