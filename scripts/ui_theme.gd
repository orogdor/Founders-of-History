extends RefCounted
## Ühtne kasutajaliidese teema: tumesinine paneel, kuldne raam, Georgia kiri.
## Kõik dialoogid, menüüd ja paneelid kasutavad sama teemat, et mängul oleks üks ilme.

const NAVY:=Color("0f2231")
const NAVY_DARK:=Color("0b1a26")
const NAVY_LIGHT:=Color("172b38")
const GOLD:=Color("c9a25a")
const GOLD_DIM:=Color("8f7444")
const GOLD_BRIGHT:=Color("f2d184")
const TEXT:=Color("f3deb1")
const TEXT_DIM:=Color("c8bb9d")
const TEXT_TITLE:=Color("f5dfa3")
const GOOD:=Color("a8d9a7")
const BAD:=Color("e8907a")
const WARN:=Color("f2ca8a")
const FONT_SIZE:=16
const SMALL_FONT_SIZE:=14
const TITLE_HEIGHT:=40
## Puudutatava nupu väikseim kõrgus (telefonis ~44 px).
const TOUCH_MIN:=36

static var _theme: Theme
static var _faces:={}

## The game brings its own typefaces, so that every machine shows the same page: Source
## Sans 3 for reading and figures, Cinzel for titles. Both under the SIL Open Font License.
static func face(file: String) -> Font:
	if not _faces.has(file):
		var main:FontFile=load("res://assets/ui/fonts/%s.woff2"%file)
		var more:FontFile=load("res://assets/ui/fonts/%s.woff2"%file.replace("latin-","latin-ext-"))
		var spare:=SystemFont.new();spare.font_names=PackedStringArray(["Segoe UI","Noto Sans","DejaVu Sans","sans-serif"])
		main.fallbacks=[more,spare]
		_faces[file]=main
	return _faces[file]

static func font() -> Font:return face("source-sans-latin-400")
static func bold() -> Font:return face("source-sans-latin-600")
static func title_font() -> Font:return face("cinzel-latin-600")

static func box(color: Color, border: Color, width:=1, radius:=4, margin_h:=10.0, margin_v:=6.0) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=color;style.border_color=border
	style.set_border_width_all(width);style.set_corner_radius_all(radius)
	style.content_margin_left=margin_h;style.content_margin_right=margin_h
	style.content_margin_top=margin_v;style.content_margin_bottom=margin_v
	style.anti_aliasing=true
	return style

## Akna/paneeli põhi: tume, kuldse raamiga, ümarate nurkadega.
static func panel_box(margin:=16.0) -> StyleBoxFlat:
	var style:=box(Color(NAVY,0.97),GOLD,2,7,margin,margin)
	style.shadow_color=Color(0,0,0,0.45);style.shadow_size=10;style.shadow_offset=Vector2(0,3)
	return style

## Sisemine kaart (nt linna ülevaate näitajad).
static func card_box(warn:=false) -> StyleBox:
	return plate(Color("55382a") if warn else Color("1b3543"),Color("38241c") if warn else Color("112430"),Color("c98a4a") if warn else Color("5f5439"),7,11,8,.07)

# Nine-slice the HUD artwork so filigree stays sharp on long panels.
class GiltBox extends StyleBox:
	var edge := 12.0
	var tint := Color.WHITE
	func _draw(canvas_item: RID, rect: Rect2) -> void:
		var texture := preload("res://assets/ui/ui-art-v304_panel.webp")
		preload("res://scripts/panel_frame.gd").draw_region(canvas_item,texture,rect,edge,tint)

static func gilt(edge := 12.0, pad_x := 12.0, pad_y := 10.0, tint := Color.WHITE) -> StyleBox:
	var style := GiltBox.new()
	style.edge = edge
	style.tint = tint
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style

## Raised plate for buttons, tabs and small cards: a soft fall of light, a fine gilt edge.
static var _plates:={}
static func plate(top: Color,bottom: Color,edge: Color,radius:=6,margin_h:=12.0,margin_v:=7.0,shine:=.16) -> StyleBoxTexture:
	var key:=[top,bottom,edge,radius,shine]
	if not _plates.has(key):
		var s:=48;var image:=Image.create(s,s,false,Image.FORMAT_RGBA8)
		for y in s:
			for x in s:
				var q:=Vector2(absf(x+.5-s*.5),absf(y+.5-s*.5))-Vector2.ONE*(s*.5-radius-.5)
				var d:=Vector2(maxf(q.x,0),maxf(q.y,0)).length()+minf(maxf(q.x,q.y),0)-radius
				var cover:=clampf(.5-d,0,1)
				if cover<=0.0:continue
				var ink:=top.lerp(bottom,smoothstep(0.0,1.0,float(y)/s))
				var rim:=clampf(d+1.9,0,1)
				if d>-3.0 and d<-1.4 and y<s*.5:ink=ink.lerp(Color.WHITE,shine)
				ink=ink.lerp(edge,rim*edge.a);ink.a=lerpf(lerpf(top.a,bottom.a,float(y)/s),1.0,rim*edge.a)*cover
				image.set_pixel(x,y,ink)
		_plates[key]=ImageTexture.create_from_image(image)
	var style:=StyleBoxTexture.new();style.texture=_plates[key]
	style.set_texture_margin_all(radius+5.0)
	style.content_margin_left=margin_h;style.content_margin_right=margin_h;style.content_margin_top=margin_v;style.content_margin_bottom=margin_v
	return style

static func button_plate(state:="normal",margin_h:=12.0,margin_v:=7.0) -> StyleBoxTexture:
	match state:
		"hover":return plate(Color("38566a"),Color("223d4f"),Color("e6c07a"),6,margin_h,margin_v,.24)
		"pressed":return plate(Color("6b5327"),Color("8a6c33"),Color("f6d794"),6,margin_h,margin_v,.10)
		"disabled":return plate(Color("16252f"),Color("132029"),Color("463f31"),6,margin_h,margin_v,.03)
		"primary":return plate(Color("d9b160"),Color("a87c34"),Color("fbe3a8"),6,margin_h,margin_v,.40)
		"danger":return plate(Color("7a3429"),Color("55221b"),Color("d98a6c"),6,margin_h,margin_v,.16)
	return plate(Color("284253"),Color("182c3a"),Color("a5844a"),6,margin_h,margin_v)

## Turn one button of a group into the obvious next step.
static func make_primary(button: Button) -> void:
	for state in ["normal","hover","pressed"]:button.add_theme_stylebox_override(state,button_plate("primary"))
	for tint in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:button.add_theme_color_override(tint,Color("23170a"))
	button.add_theme_font_override("font",bold())

## Large calm panel with a fine double line.
static func sheet(margin:=14.0) -> StyleBoxTexture:
	return plate(Color(.075,.150,.205,.975),Color(.040,.090,.130,.985),Color("b8935090"),10,margin,margin,.10)

static func shared() -> Theme:
	if _theme==null:_theme=build()
	return _theme

static func build() -> Theme:
	var theme:=Theme.new()
	theme.default_font=font()
	theme.default_font_size=FONT_SIZE
	# Nupud
	var normal:=button_plate()
	var hover:=button_plate("hover")
	var pressed:=button_plate("pressed")
	var disabled:=button_plate("disabled")
	var focus:=box(Color(0,0,0,0),Color("ffe2a0"),2)
	for kind in ["Button","OptionButton","MenuButton"]:
		theme.set_stylebox("normal",kind,normal)
		theme.set_stylebox("hover",kind,hover)
		theme.set_stylebox("pressed",kind,pressed)
		theme.set_stylebox("hover_pressed",kind,pressed)
		theme.set_stylebox("disabled",kind,disabled)
		theme.set_stylebox("focus",kind,focus)
		theme.set_color("font_color",kind,TEXT)
		theme.set_color("font_hover_color",kind,Color("fff0cc"))
		theme.set_color("font_pressed_color",kind,Color("fff0cc"))
		theme.set_color("font_hover_pressed_color",kind,Color("fff0cc"))
		theme.set_color("font_focus_color",kind,TEXT)
		theme.set_color("font_disabled_color",kind,Color("8d8a80"))
	theme.set_icon("arrow","OptionButton",arrow_icon())
	# Lülitid ja märkeruudud: läbipaistev taust, ikoon kannab olekut.
	var flat:=box(Color(0,0,0,0),Color(0,0,0,0),0,4,4,4)
	var flat_hover:=box(Color(1,1,1,0.05),Color(0,0,0,0),0,4,4,4)
	for kind in ["CheckButton","CheckBox"]:
		for state in ["normal","pressed","disabled","hover_pressed"]:theme.set_stylebox(state,kind,flat)
		theme.set_stylebox("hover",kind,flat_hover)
		theme.set_stylebox("focus",kind,StyleBoxEmpty.new())
		for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color"]:theme.set_color(state,kind,TEXT)
		theme.set_color("font_disabled_color",kind,Color("8d8a80"))
		theme.set_constant("h_separation",kind,8)
	theme.set_icon("checked","CheckBox",check_icon(true));theme.set_icon("unchecked","CheckBox",check_icon(false))
	theme.set_icon("checked","CheckButton",toggle_icon(true));theme.set_icon("unchecked","CheckButton",toggle_icon(false))
	# Tekst
	theme.set_color("font_color","Label",TEXT)
	theme.set_color("default_color","RichTextLabel",TEXT)
	for kind in ["LineEdit","TextEdit"]:
		theme.set_stylebox("normal",kind,box(NAVY_DARK,Color("9c7b43")))
		theme.set_stylebox("focus",kind,box(Color(0,0,0,0),GOLD_BRIGHT,1))
		theme.set_stylebox("read_only",kind,box(NAVY_DARK,Color("4f4532")))
		theme.set_color("font_color",kind,TEXT)
		theme.set_color("font_placeholder_color",kind,Color(TEXT_DIM,0.6))
		theme.set_color("caret_color",kind,GOLD_BRIGHT)
		theme.set_color("selection_color",kind,Color(GOLD,0.35))
	# Rippmenüüd
	theme.set_stylebox("panel","PopupMenu",plate(Color("1a3344"),Color("0f212d"),Color("ba9b57"),7,8,8,.08))
	theme.set_stylebox("hover","PopupMenu",hover)
	theme.set_color("font_color","PopupMenu",TEXT)
	theme.set_color("font_hover_color","PopupMenu",Color("fff0cc"))
	theme.set_color("font_disabled_color","PopupMenu",Color("8d8a80"))
	theme.set_color("font_separator_color","PopupMenu",TEXT_DIM)
	theme.set_constant("v_separation","PopupMenu",9)
	theme.set_constant("h_separation","PopupMenu",9)
	theme.set_icon("radio_checked","PopupMenu",dot_icon(true));theme.set_icon("radio_unchecked","PopupMenu",dot_icon(false))
	# Edenemisribad
	theme.set_stylebox("background","ProgressBar",box(Color("34424a"),Color(0,0,0,0),0,3,0,0))
	theme.set_stylebox("fill","ProgressBar",box(Color("93b887"),Color(0,0,0,0),0,3,0,0))
	theme.set_color("font_color","ProgressBar",TEXT)
	# Kerimisribad: kitsas kuldne liugur.
	for axis in ["VScrollBar","HScrollBar"]:
		theme.set_stylebox("scroll",axis,box(Color(0,0,0,0.25),Color(0,0,0,0),0,4,3,3))
		theme.set_stylebox("scroll_focus",axis,box(Color(0,0,0,0.25),Color(0,0,0,0),0,4,3,3))
		theme.set_stylebox("grabber",axis,box(Color(GOLD_DIM,0.85),Color(0,0,0,0),0,4,3,3))
		theme.set_stylebox("grabber_highlight",axis,box(GOLD,Color(0,0,0,0),0,4,3,3))
		theme.set_stylebox("grabber_pressed",axis,box(GOLD_BRIGHT,Color(0,0,0,0),0,4,3,3))
	# Liugurid
	theme.set_stylebox("slider","HSlider",box(Color("34424a"),Color(0,0,0,0),0,3,0,3))
	theme.set_stylebox("grabber_area","HSlider",box(GOLD_DIM,Color(0,0,0,0),0,3,0,3))
	theme.set_stylebox("grabber_area_highlight","HSlider",box(GOLD,Color(0,0,0,0),0,3,0,3))
	# Eraldajad
	var line:=StyleBoxLine.new();line.color=Color(GOLD_DIM,0.6);line.thickness=1
	theme.set_stylebox("separator","HSeparator",line)
	theme.set_constant("separation","HSeparator",10)
	# Vahelehed
	theme.set_stylebox("panel","TabContainer",box(Color(0,0,0,0),Color(0,0,0,0),0,0,0,8))
	theme.set_stylebox("tab_selected","TabContainer",button_plate("pressed",14,6))
	theme.set_stylebox("tab_unselected","TabContainer",button_plate("normal",14,6))
	theme.set_stylebox("tab_hovered","TabContainer",button_plate("hover",14,6))
	theme.set_stylebox("tab_focus","TabContainer",StyleBoxEmpty.new())
	theme.set_color("font_selected_color","TabContainer",Color("fff0cc"))
	theme.set_color("font_unselected_color","TabContainer",TEXT_DIM)
	theme.set_color("font_hovered_color","TabContainer",TEXT)
	theme.set_constant("side_margin","TabContainer",0)
	# Vihjed
	theme.set_stylebox("panel","TooltipPanel",plate(Color("1a3344"),Color("0f212d"),GOLD_DIM,6,12,8,.08))
	theme.set_color("font_color","TooltipLabel",TEXT)
	theme.set_font_size("font_size","TooltipLabel",SMALL_FONT_SIZE+1)
	# Aknad: üks raam, kuldne pealkiri ja ümmargune sulgemisnupp.
	var border:=panel_box(0)
	border.expand_margin_top=TITLE_HEIGHT;border.expand_margin_left=2;border.expand_margin_right=2;border.expand_margin_bottom=2
	border.set_border_width_all(2)
	theme.set_stylebox("embedded_border","Window",border)
	var unfocused:=border.duplicate();unfocused.border_color=GOLD_DIM
	theme.set_stylebox("embedded_unfocused_border","Window",unfocused)
	theme.set_font("title_font","Window",title_font())
	theme.set_font_size("title_font_size","Window",19)
	theme.set_color("title_color","Window",TEXT_TITLE)
	theme.set_constant("title_height","Window",TITLE_HEIGHT)
	theme.set_constant("close_h_offset","Window",34)
	theme.set_constant("close_v_offset","Window",34)
	theme.set_icon("close","Window",close_icon(false))
	theme.set_icon("close_pressed","Window",close_icon(true))
	# Aknasisu on oma vaateava: taust peab olema läbipaistmatu, muidu paistab hall.
	theme.set_stylebox("panel","AcceptDialog",box(NAVY,Color(0,0,0,0),0,0,16,12))
	theme.set_constant("buttons_separation","AcceptDialog",12)
	theme.set_constant("buttons_min_width","AcceptDialog",110)
	theme.set_constant("buttons_min_height","AcceptDialog",TOUCH_MIN)
	return theme

## Kasutatakse dialoogide puhul: üks teema, akna oma raam, pole topeltraami.
static func style_dialog(dialog: AcceptDialog, close_text:="Close") -> void:
	dialog.theme=shared()
	dialog.remove_theme_stylebox_override("panel")
	if not close_text.is_empty():dialog.get_ok_button().text=close_text
	dialog.get_ok_button().custom_minimum_size=Vector2(110,TOUCH_MIN)

## Väike pealkirjaga paneel (külgpaneelid, hüpikud): pealkiri ja ümmargune sulgemisnupp.
static func header(title: String, on_close: Callable, size:=19) -> HBoxContainer:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8)
	var label:=Label.new();label.name="Title";label.text=title;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.add_theme_font_override("font",title_font());label.add_theme_font_size_override("font_size",size);label.add_theme_color_override("font_color",TEXT_TITLE)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(label)
	row.add_child(close_button(on_close))
	return row

static func close_button(on_close: Callable) -> TextureButton:
	var close:=TextureButton.new();close.name="Close"
	close.texture_normal=close_icon(false);close.texture_pressed=close_icon(true);close.texture_hover=close_icon(true)
	close.ignore_texture_size=true;close.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	close.custom_minimum_size=Vector2(TOUCH_MIN,TOUCH_MIN)
	close.tooltip_text="Close (Esc)";close.accessibility_name="Close"
	close.pressed.connect(on_close)
	return close

## Sildiga rida: väike hall pealkiri ja selle all juhtelement.
static func labelled(heading: String, control: Control) -> VBoxContainer:
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",3)
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var label:=Label.new();label.text=heading.to_upper();label.add_theme_font_size_override("font_size",SMALL_FONT_SIZE-1);label.add_theme_color_override("font_color",TEXT_DIM)
	column.add_child(label);column.add_child(control)
	return column

static func section(text: String) -> Label:
	var label:=Label.new();label.text=text.to_upper()
	label.add_theme_font_size_override("font_size",SMALL_FONT_SIZE-1);label.add_theme_color_override("font_color",TEXT_DIM)
	return label

# --- Joonistatud ikoonid (pole vaja eraldi pildifaile) ---

static var _icons: Dictionary={}

static func _canvas(size: int) -> Image:
	return Image.create(size,size,false,Image.FORMAT_RGBA8)

static func _blend(image: Image, x: int, y: int, color: Color) -> void:
	if x<0 or y<0 or x>=image.get_width() or y>=image.get_height() or color.a<=0.0:return
	var under:=image.get_pixel(x,y)
	var a:=color.a+under.a*(1.0-color.a)
	if a<=0.0:return
	var rgb:=(Color(color.r,color.g,color.b)*color.a+Color(under.r,under.g,under.b)*under.a*(1.0-color.a))/a
	image.set_pixel(x,y,Color(rgb.r,rgb.g,rgb.b,a))

static func _disc(image: Image, center: Vector2, radius: float, color: Color) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var d:=Vector2(x+0.5,y+0.5).distance_to(center)
			var cover:=clampf(radius-d+0.5,0.0,1.0)
			if cover>0.0:_blend(image,x,y,Color(color,color.a*cover))

static func _segment(image: Image, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var p:=Vector2(x+0.5,y+0.5)
			var t:=clampf((p-a).dot(b-a)/maxf(0.0001,(b-a).length_squared()),0.0,1.0)
			var d:=p.distance_to(a.lerp(b,t))
			var cover:=clampf(width*0.5-d+0.5,0.0,1.0)
			if cover>0.0:_blend(image,x,y,Color(color,color.a*cover))

static func close_icon(active: bool) -> Texture2D:
	var key:="close_%s" % active
	if _icons.has(key):return _icons[key]
	var s:=56;var image:=_canvas(s);var c:=Vector2(s,s)*0.5
	_disc(image,c,s*0.46,GOLD_BRIGHT if active else GOLD)
	_disc(image,c,s*0.40,Color("30485a") if active else NAVY)
	var arm:=s*0.15
	_segment(image,c-Vector2(arm,arm),c+Vector2(arm,arm),s*0.075,GOLD_BRIGHT)
	_segment(image,c+Vector2(-arm,arm),c+Vector2(arm,-arm),s*0.075,GOLD_BRIGHT)
	image.resize(28,28,Image.INTERPOLATE_LANCZOS)
	_icons[key]=ImageTexture.create_from_image(image)
	return _icons[key]

static func arrow_icon() -> Texture2D:
	if _icons.has("arrow"):return _icons.arrow
	var image:=_canvas(32)
	_segment(image,Vector2(9,12),Vector2(16,20),3.2,GOLD)
	_segment(image,Vector2(16,20),Vector2(23,12),3.2,GOLD)
	image.resize(16,16,Image.INTERPOLATE_LANCZOS)
	_icons.arrow=ImageTexture.create_from_image(image)
	return _icons.arrow

static func check_icon(on: bool) -> Texture2D:
	var key:="check_%s" % on
	if _icons.has(key):return _icons[key]
	var image:=_canvas(40)
	for y in range(4,36):
		for x in range(4,36):
			var edge:=x<7 or x>32 or y<7 or y>32
			image.set_pixel(x,y,GOLD if edge else (Color("30485a") if on else NAVY_DARK))
	if on:
		_segment(image,Vector2(11,21),Vector2(17,28),4.0,GOLD_BRIGHT)
		_segment(image,Vector2(17,28),Vector2(30,12),4.0,GOLD_BRIGHT)
	image.resize(20,20,Image.INTERPOLATE_LANCZOS)
	_icons[key]=ImageTexture.create_from_image(image)
	return _icons[key]

static func toggle_icon(on: bool) -> Texture2D:
	var key:="toggle_%s" % on
	if _icons.has(key):return _icons[key]
	var image:=_canvas(84)
	var track:=Color("6f8f5e") if on else Color("34424a")
	_segment(image,Vector2(22,42),Vector2(62,42),36.0,GOLD_DIM)
	_segment(image,Vector2(22,42),Vector2(62,42),31.0,track)
	_disc(image,Vector2(62 if on else 22,42),13.5,GOLD_BRIGHT if on else Color("c8bb9d"))
	var cropped:=image.get_region(Rect2i(0,20,84,44))
	cropped.resize(42,22,Image.INTERPOLATE_LANCZOS)
	_icons[key]=ImageTexture.create_from_image(cropped)
	return _icons[key]

static func dot_icon(on: bool) -> Texture2D:
	var key:="dot_%s" % on
	if _icons.has(key):return _icons[key]
	var image:=_canvas(32)
	_disc(image,Vector2(16,16),11,GOLD)
	_disc(image,Vector2(16,16),8.5,NAVY_DARK)
	if on:_disc(image,Vector2(16,16),5,GOLD_BRIGHT)
	image.resize(16,16,Image.INTERPOLATE_LANCZOS)
	_icons[key]=ImageTexture.create_from_image(image)
	return _icons[key]
