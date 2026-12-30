extends RefCounted
## One look for the whole interface, taken from the top bar and the map corner: dark blue
## enamel in carved gilt frames, round gilt buttons, names on parchment. The frames are
## pictures of assets/ui/kit; every dialog, menu and panel gets its surfaces from here.
const Gilt:=preload("res://scripts/gilt_box.gd")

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
const TITLE_HEIGHT:=58
const INK:=Color("3a230c")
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

## The great frame of a window: carved corners, enamel, a soft shadow. The frame stands
## outside the rectangle, so `margin` is measured from its inner edge.
static func window_box(margin:=16.0) -> StyleBox:
	var style:=Gilt.make("window_frame",118.0,2.0,margin,margin)
	style.out=17.0;style.ground=Gilt.kit("enamel");style.ground_in=9.0;style.depth=.9;style.shade=.62
	return style

static func panel_box(margin:=16.0) -> StyleBox:
	return window_box(margin)

## Lighter frame of the dock, of side panels and notices; all of it inside the rectangle.
static func sheet(margin:=14.0) -> StyleBox:
	var style:=Gilt.make("panel_frame",58.0,2.4,margin+5.0,margin+5.0)
	style.ground=Gilt.kit("enamel");style.ground_in=5.0;style.depth=.85;style.shade=.42
	return style

static func gilt(_edge:=12.0, pad_x:=12.0, pad_y:=10.0, tint:=Color.WHITE) -> StyleBox:
	var style:=sheet()
	style.content_margin_left=pad_x+4;style.content_margin_right=pad_x+4
	style.content_margin_top=pad_y+4;style.content_margin_bottom=pad_y+4
	style.ground_tint=tint;style.size=.8
	return style

## Cards inside a panel: a thin frame, lit when chosen, reddish as a warning.
static func card(state:="normal",margin_h:=11.0,margin_v:=9.0) -> StyleBox:
	var style:=Gilt.make({"normal":"card_frame","lit":"card_frame_lit","warn":"card_frame_warn"}.get(state,"card_frame"),14.0,3.0,margin_h,margin_v)
	style.ground=Gilt.kit("enamel");style.ground_in=3.5;style.depth=.55
	style.ground_tint={"normal":Color(1.35,1.32,1.28),"lit":Color(1.75,1.62,1.45),"warn":Color(2.4,1.15,.85)}.get(state,Color.WHITE)
	return style

static func card_box(warn:=false) -> StyleBox:
	return card("warn" if warn else "normal")

## Raised plate in free colours, for marks and labels that belong to no button.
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

const PLATES:={"normal":"button","hover":"button_hover","pressed":"tab_on","disabled":"button_off","primary":"button_gold","primary_hover":"button_gold_hover","danger":"button_red","danger_hover":"button_red_hover","down":"button_pressed"}
static func button_plate(state:="normal",margin_h:=14.0,margin_v:=8.0) -> StyleBox:
	var style:=Gilt.make(PLATES.get(state,"button"),12.0,3.0,margin_h,margin_v)
	style.studs=state!="disabled"
	return style

## Turn one button of a group into the obvious next step.
static func make_primary(button: Button) -> void:
	for state in ["normal","hover","pressed","hover_pressed"]:button.add_theme_stylebox_override(state,button_plate("primary" if state=="normal" else "primary_hover"))
	for tint in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:button.add_theme_color_override(tint,Color("2a1805"))
	button.add_theme_font_override("font",bold())

## A button that cannot be taken back.
static func make_danger(button: Button) -> void:
	for state in ["normal","hover","pressed","hover_pressed"]:button.add_theme_stylebox_override(state,button_plate("danger" if state=="normal" else "danger_hover"))

## One of several choices; the chosen one is gilt.
static func choose(button: Button,on: bool,margin_h:=12.0,margin_v:=6.0) -> void:
	button.add_theme_stylebox_override("normal",button_plate("pressed" if on else "normal",margin_h,margin_v))
	button.add_theme_stylebox_override("hover",button_plate("primary_hover" if on else "hover",margin_h,margin_v))
	button.add_theme_stylebox_override("pressed",button_plate("pressed",margin_h,margin_v))
	for tint in ["font_color","font_hover_color","font_focus_color"]:button.add_theme_color_override(tint,Color("2a1805") if on else TEXT)

## A whole card that can be pressed.
static func card_button(button: Button,on:=false,margin_h:=0.0,margin_v:=0.0) -> void:
	button.add_theme_stylebox_override("normal",card("lit" if on else "normal",margin_h,margin_v))
	button.add_theme_stylebox_override("hover",card("lit",margin_h,margin_v))
	button.add_theme_stylebox_override("pressed",card("lit",margin_h,margin_v))
	var off:=card("normal",margin_h,margin_v);off.ground_tint=Color(.62,.64,.68);off.tint=Color(1,1,1,.6)
	button.add_theme_stylebox_override("disabled",off)

static func heading(text: String,size:=19) -> Label:
	var label:=Label.new();label.text=text
	label.add_theme_font_override("font",title_font());label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",TEXT_TITLE)
	return label

static var round_cut: Shader
## Cuts a picture round; `cell` is the part of the texture that an atlas shows.
static func round_material(texture: Texture2D,radius:=.5) -> ShaderMaterial:
	if round_cut==null:
		round_cut=Shader.new()
		round_cut.code="shader_type canvas_item; uniform float radius=.5; uniform vec4 cell=vec4(0.,0.,1.,1.); void fragment(){vec2 p=(UV-cell.xy)/cell.zw; float d=distance(p,vec2(.5)); COLOR.a*=1.-smoothstep(radius-fwidth(d),radius,d);}"
	var made:=ShaderMaterial.new();made.shader=round_cut;made.set_shader_parameter("radius",radius)
	if texture is AtlasTexture:
		var full:Vector2=texture.atlas.get_size()
		made.set_shader_parameter("cell",Vector4(texture.region.position.x/full.x,texture.region.position.y/full.y,texture.region.size.x/full.x,texture.region.size.y/full.y))
	return made

## The middle square of a picture, a little higher for standing ones.
static func square(texture: Texture2D) -> Texture2D:
	if texture==null or texture is AtlasTexture:return texture
	var full:=texture.get_size()
	if is_equal_approx(full.x,full.y):return texture
	var side:=minf(full.x,full.y);var cut:=AtlasTexture.new();cut.atlas=texture;cut.filter_clip=true
	cut.region=Rect2((full.x-side)*.5,(full.y-side)*.3,side,side)
	return cut

## A round picture in a carved ring.
static func portrait(texture: Texture2D,size: float,lit:=false) -> Control:
	var holder:=Control.new();holder.custom_minimum_size=Vector2(size,size);holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var inner:=size*.79
	var face_:=TextureRect.new();face_.name="Painting";face_.texture=square(texture);face_.material=round_material(face_.texture)
	face_.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;face_.stretch_mode=TextureRect.STRETCH_SCALE;face_.mouse_filter=Control.MOUSE_FILTER_IGNORE
	face_.position=Vector2.ONE*(size-inner)*.5;face_.size=Vector2.ONE*inner
	var ring:=TextureRect.new();ring.name="Ring";ring.texture=Gilt.kit("ring_lit" if lit else "ring");ring.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	ring.stretch_mode=TextureRect.STRETCH_SCALE;ring.mouse_filter=Control.MOUSE_FILTER_IGNORE;ring.size=Vector2.ONE*size
	var ground_:=Panel.new();ground_.mouse_filter=Control.MOUSE_FILTER_IGNORE;ground_.position=face_.position;ground_.size=face_.size
	ground_.add_theme_stylebox_override("panel",box(Color("0b1826"),Color(0,0,0,0),0,int(size),0,0))
	holder.add_child(ground_);holder.add_child(face_);holder.add_child(ring)
	return holder

## Round gilt button with a carved sign: close, back, next, plus, search ...
static func round_button(sign_: String,hint: String,action: Callable,size:=40.0) -> TextureButton:
	var button:=TextureButton.new()
	button.texture_normal=Gilt.kit("round_"+sign_)
	button.ignore_texture_size=true;button.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.custom_minimum_size=Vector2(size,size)
	button.tooltip_text=hint;button.accessibility_name=hint
	button.mouse_entered.connect(func():if not button.disabled:button.self_modulate=Color(1.22,1.18,1.08))
	button.mouse_exited.connect(func():button.self_modulate=Color.WHITE)
	button.focus_entered.connect(func():button.self_modulate=Color(1.22,1.18,1.08))
	button.focus_exited.connect(func():button.self_modulate=Color.WHITE)
	if action.is_valid():button.pressed.connect(action)
	return button

## A small round place with a picture only: goods of a tile, tools, colours.
static func seat(button: Button,size:=46.0,on:=false,inset:=.19) -> void:
	button.custom_minimum_size=Vector2(size,size);button.expand_icon=true;button.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var pad:=size*inset
	for state:Array in [["normal","medal_on" if on else "medal"],["hover","medal_hover"],["pressed","medal_on"],["disabled","medal_off"]]:
		button.add_theme_stylebox_override(state[0],Gilt.make(state[1],32.0,3.0,pad,pad))

## Thin gilt line with a stone in its middle.
static func divider(height:=12.0) -> TextureRect:
	var line:=TextureRect.new();line.texture=Gilt.kit("divider")
	line.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;line.stretch_mode=TextureRect.STRETCH_SCALE
	line.custom_minimum_size=Vector2(0,height);line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return line

## Small parchment label, as on the research pennant: under round pictures and on cards.
class Tag extends Control:
	var text:="":
		set(value):
			if value!=text:text=value;queue_redraw()
	var letters:=14
	var face_:Font
	func _draw()->void:
		var paper:=Gilt.kit("small_ribbon");var k:=size.y/30.
		var px:=paper.get_width()/120.;var end:=22.*k;var middle:=maxf(4.,size.x-end*2.)
		var item:=get_canvas_item()
		for part:Array in [[0.,22.,0.,end],[22.,76.,end,middle],[98.,22.,end+middle,end]]:
			RenderingServer.canvas_item_add_texture_rect_region(item,Rect2(part[2],0,part[3],size.y),paper.get_rid(),Rect2(part[0]*px,0,part[1]*px,paper.get_height()))
		if face_==null:return
		var size_:=letters
		while size_>8 and face_.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x>size.x-26.*k:size_-=1
		draw_string(face_,Vector2(0,12.6*k+size_*.36),text,HORIZONTAL_ALIGNMENT_CENTER,size.x,size_,Color("2f1b08"))

static func tag(text:String,letters:=14)->Tag:
	var made:=Tag.new();made.face_=bold();made.letters=letters;made.text=text;made.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return made

static func banner(text:String,letters:=22)->Banner:
	var made:=Banner.new();made.face_=title_font();made.letters=letters;made.mouse_filter=Control.MOUSE_FILTER_IGNORE
	made.text=text
	return made

## Hangs a name on parchment over the upper edge of a panel; it follows the panel about.
static func crown(panel:Control,text:String,letters:=24)->Banner:
	var made:=banner(text,letters);made.top_level=true;panel.add_child(made)
	var follow:=func():
		made.size=made.custom_minimum_size
		made.global_position=(panel.global_position+Vector2((panel.size.x-made.size.x)*.5,-letters*1.25)).round()
	panel.item_rect_changed.connect(follow);made.minimum_size_changed.connect(follow);follow.call_deferred()
	return made

## A name on a parchment band that is as wide as the name needs.
class Banner extends Control:
	var text:="":
		set(value):text=value;refit()
	var letters:=22
	var face_:Font
	func refit()->void:
		if face_==null:return
		var wide:=face_.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x
		custom_minimum_size=Vector2(wide+(118.*letters/22.),62.*letters/22.);update_minimum_size();queue_redraw()
	func _draw()->void:
		var k:=letters/22.
		var width:=minf(size.x,custom_minimum_size.x)
		var x:=(size.x-width)*.5
		Gilt.band(get_canvas_item(),Rect2(x,0,width,0),k)
		var font_:=face_;var size_:=letters
		while size_>10 and font_.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size_).x>width-84.*k:size_-=1
		draw_string(font_,Vector2(x,30.*k+size_*.36),text,HORIZONTAL_ALIGNMENT_CENTER,width,size_,INK)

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
	var focus:=box(Color(0,0,0,0),Color("ffe9b4b0"),2,8)
	for kind in ["Button","OptionButton","MenuButton"]:
		theme.set_stylebox("normal",kind,normal)
		theme.set_stylebox("hover",kind,hover)
		theme.set_stylebox("pressed",kind,pressed)
		theme.set_stylebox("hover_pressed",kind,pressed)
		theme.set_stylebox("disabled",kind,disabled)
		theme.set_stylebox("focus",kind,focus)
		theme.set_color("font_color",kind,TEXT)
		theme.set_color("font_hover_color",kind,Color("fff0cc"))
		theme.set_color("font_pressed_color",kind,Color("2a1805"))
		theme.set_color("font_hover_pressed_color",kind,Color("2a1805"))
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
		theme.set_stylebox("normal",kind,field())
		theme.set_stylebox("focus",kind,box(Color(0,0,0,0),Color("ffe9b490"),1,6))
		theme.set_stylebox("read_only",kind,field(.6))
		theme.set_color("font_color",kind,TEXT)
		theme.set_color("font_placeholder_color",kind,Color(TEXT_DIM,0.6))
		theme.set_color("caret_color",kind,GOLD_BRIGHT)
		theme.set_color("selection_color",kind,Color(GOLD,0.35))
	# Rippmenüüd
	theme.set_stylebox("panel","PopupMenu",sheet(9))
	theme.set_stylebox("hover","PopupMenu",button_plate("hover",8,3))
	theme.set_color("font_color","PopupMenu",TEXT)
	theme.set_color("font_hover_color","PopupMenu",Color("fff0cc"))
	theme.set_color("font_disabled_color","PopupMenu",Color("8d8a80"))
	theme.set_color("font_separator_color","PopupMenu",TEXT_DIM)
	theme.set_constant("v_separation","PopupMenu",9)
	theme.set_constant("h_separation","PopupMenu",9)
	theme.set_icon("radio_checked","PopupMenu",dot_icon(true));theme.set_icon("radio_unchecked","PopupMenu",dot_icon(false))
	# Edenemisribad
	theme.set_stylebox("background","ProgressBar",gauge())
	theme.set_stylebox("fill","ProgressBar",gauge("green"))
	theme.set_color("font_color","ProgressBar",TEXT)
	# Kerimisribad: kitsas kuldne liugur.
	for axis in ["VScrollBar","HScrollBar"]:
		theme.set_stylebox("scroll",axis,box(Color(0,0,0,0.30),Color("6b543080"),1,5,5,5))
		theme.set_stylebox("scroll_focus",axis,box(Color(0,0,0,0.30),Color("c9a25a80"),1,5,5,5))
		var lying:bool=axis=="HScrollBar"
		theme.set_stylebox("grabber",axis,grip(false,lying))
		theme.set_stylebox("grabber_highlight",axis,grip(true,lying))
		theme.set_stylebox("grabber_pressed",axis,grip(true,lying))
	# Liugurid
	var groove:=Gilt.make("groove",6.0,4.0,0,6)
	var filled:=Gilt.make("groove_full",6.0,4.0,0,6)
	theme.set_stylebox("slider","HSlider",groove)
	theme.set_stylebox("grabber_area","HSlider",filled)
	theme.set_stylebox("grabber_area_highlight","HSlider",filled)
	theme.set_icon("grabber","HSlider",icon("knob",26));theme.set_icon("grabber_highlight","HSlider",icon("knob_hover",26));theme.set_icon("grabber_disabled","HSlider",icon("knob",26))
	# Eraldajad
	var line:=StyleBoxLine.new();line.color=Color(GOLD_DIM,0.6);line.thickness=1
	theme.set_stylebox("separator","HSeparator",line)
	theme.set_constant("separation","HSeparator",10)
	# Vahelehed
	theme.set_stylebox("panel","TabContainer",box(Color(0,0,0,0),Color(0,0,0,0),0,0,0,10))
	theme.set_stylebox("tab_selected","TabContainer",button_plate("pressed",14,6))
	theme.set_stylebox("tab_unselected","TabContainer",button_plate("normal",14,6))
	theme.set_stylebox("tab_hovered","TabContainer",button_plate("hover",14,6))
	theme.set_stylebox("tab_focus","TabContainer",StyleBoxEmpty.new())
	theme.set_color("font_selected_color","TabContainer",Color("2a1805"))
	theme.set_color("font_unselected_color","TabContainer",TEXT_DIM)
	theme.set_color("font_hovered_color","TabContainer",TEXT)
	theme.set_constant("side_margin","TabContainer",0)
	# Paint native lists and selectors with the same enamel and metalwork as the HUD.
	theme.set_stylebox("panel","Panel",card("normal",0,0))
	theme.set_stylebox("panel","PanelContainer",card("normal",0,0))
	for kind in ["Tree","ItemList"]:
		theme.set_stylebox("panel",kind,field())
		theme.set_stylebox("focus",kind,focus)
		theme.set_stylebox("selected",kind,card("lit",2,1))
		theme.set_stylebox("selected_focus",kind,card("lit",2,1))
		theme.set_stylebox("hovered",kind,card("normal",2,1))
		theme.set_color("font_color",kind,TEXT)
		theme.set_color("font_selected_color",kind,GOLD_BRIGHT)
		theme.set_constant("v_separation",kind,6)
	for kind in ["Label","Button","OptionButton","MenuButton"]:
		theme.set_color("font_shadow_color",kind,Color(.02,.012,.008,.54))
		theme.set_constant("shadow_offset_x",kind,0)
		theme.set_constant("shadow_offset_y",kind,1)
	# Vihjed
	theme.set_stylebox("panel","TooltipPanel",tip())
	theme.set_color("font_color","TooltipLabel",TEXT)
	theme.set_font_size("font_size","TooltipLabel",SMALL_FONT_SIZE+1)
	# Aknad: üks raam, kuldne pealkiri ja ümmargune sulgemisnupp.
	var border:=window_box(0)
	border.ribbon=360.0;border.ribbon_y=-TITLE_HEIGHT
	theme.set_stylebox("embedded_border","Window",border)
	var unfocused:=border.duplicate();dress(unfocused,border);unfocused.tint=Color(.86,.86,.88)
	theme.set_stylebox("embedded_unfocused_border","Window",unfocused)
	# A theme with a default font answers for every type first, so each kind of window is named.
	for kind in ["Window","AcceptDialog","ConfirmationDialog","FileDialog"]:
		theme.set_font("title_font",kind,title_font())
		theme.set_font_size("title_font_size",kind,21)
	theme.set_color("title_color","Window",INK)
	theme.set_constant("title_height","Window",TITLE_HEIGHT)
	theme.set_constant("close_h_offset","Window",30)
	theme.set_constant("close_v_offset","Window",31)
	theme.set_icon("close","Window",close_icon(false))
	theme.set_icon("close_pressed","Window",close_icon(true))
	theme.set_stylebox("panel","AcceptDialog",floor_box())
	theme.set_constant("buttons_separation","AcceptDialog",12)
	theme.set_constant("buttons_min_width","AcceptDialog",110)
	theme.set_constant("buttons_min_height","AcceptDialog",TOUCH_MIN)
	return theme

## A copy of a style box forgets what the script added to it.
static func dress(copy:StyleBox,from:StyleBox)->void:
	for key:String in ["picture","corner","density","size","out","ground","ground_tint","ground_in","depth","studs","tint","shade","ribbon","ribbon_y"]:copy.set(key,from.get(key))

## Inside of a window. The contents are a picture of their own, cut off at the border, so the
## same frame is drawn again there: its carved corners reach in and no seam appears.
static func floor_box(margin_h:=26.0,margin_v:=20.0) -> StyleBox:
	var style:=window_box(0);style.shade=0.0
	style.content_margin_left=margin_h;style.content_margin_right=margin_h
	style.content_margin_top=margin_v+4.0;style.content_margin_bottom=margin_v
	return style

## Sunk field for typing.
static func field(strength:=1.0) -> StyleBox:
	var style:=Gilt.make("card_frame",14.0,3.0,12,7)
	style.ground=Gilt.kit("enamel");style.ground_in=3.0;style.ground_tint=Color(.55,.55,.58);style.tint=Color(1,1,1,strength)
	return style

static func gauge(fill:="") -> StyleBox:
	var style:=Gilt.make("gauge" if fill.is_empty() else "gauge_"+fill,6.0 if fill.is_empty() else 3.0,4.0,0,0)
	if not fill.is_empty():style.out=-1.9
	return style

static func grip(lit:bool,lying:bool) -> StyleBox:
	if lying:
		# The same piece, turned.
		var key:="grip_lying_%s"%lit
		if not Gilt.pictures.has(key):
			var image:Image=Gilt.kit("grip_hover" if lit else "grip").get_image()
			if image.is_compressed():image.decompress()
			image.clear_mipmaps();image.rotate_90(COUNTERCLOCKWISE);image.generate_mipmaps()
			Gilt.pictures[key]=ImageTexture.create_from_image(image)
		var flat_:=Gilt.make("grip",7.0,4.0,5,5);flat_.picture=Gilt.pictures[key]
		return flat_
	return Gilt.make("grip_hover" if lit else "grip",7.0,4.0,5,5)

static func tip() -> StyleBox:
	var style:=card("normal",14,10)
	style.ground_tint=Color(1.05,1.05,1.05);style.shade=.35
	return style

## Used for dialogs: one theme, the frame of the window itself, the name on parchment.
static func style_dialog(dialog: AcceptDialog, close_text:="Close") -> void:
	dialog.remove_theme_stylebox_override("panel")
	if not close_text.is_empty():dialog.get_ok_button().text=close_text
	dialog.get_ok_button().custom_minimum_size=Vector2(130,TOUCH_MIN)
	style_window(dialog)

static func style_window(dialog: Window) -> void:
	dialog.theme=shared()
	dialog.canvas_item_default_texture_filter=Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var border:=window_box(0);border.ribbon_y=-TITLE_HEIGHT
	dialog.add_theme_stylebox_override("embedded_border",border)
	dialog.add_theme_stylebox_override("embedded_unfocused_border",border)
	var fit:=func():
		var wide:=title_font().get_string_size(TranslationServer.translate(dialog.title),HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
		border.ribbon=clampf(wide+150.0,240.0,maxf(240.0,dialog.size.x-90.0)) if not dialog.title.is_empty() else 0.0
		border.emit_changed()
	dialog.about_to_popup.connect(fit);dialog.title_changed.connect(fit);dialog.size_changed.connect(fit)
	fit.call()

## Small titled panel (side panels, pop-ups): the name in gilt capitals and the round close button.
static func header(title: String, on_close: Callable, size:=20) -> HBoxContainer:
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8)
	var label:=Label.new();label.name="Title";label.text=title;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.add_theme_font_override("font",title_font());label.add_theme_font_size_override("font_size",size);label.add_theme_color_override("font_color",TEXT_TITLE)
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(label)
	row.add_child(close_button(on_close))
	return row

## The bar along the top: one calm surface with a thin gilt edge below and no ornament.
static func bar() -> StyleBoxTexture:
	var box:=plate(Color("20384a"),Color("0c1a25"),Color("c39a54"),3,0,0,.05)
	box.expand_margin_left=8;box.expand_margin_right=8;box.expand_margin_top=8
	return box

static func close_button(on_close: Callable) -> TextureButton:
	var close:=round_button("close","Close (Esc)",on_close,TOUCH_MIN)
	close.name="Close";close.accessibility_name="Close"
	close.texture_hover=Gilt.kit("round_close_hover");close.texture_pressed=Gilt.kit("round_close_hover")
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

## A picture of the kit as an icon: `size` units large, with all its pixels for big screens.
static func icon(name: String, size: int, wide:=0) -> Texture2D:
	var key:="%s_%d_%d"%[name,size,wide]
	if not _icons.has(key):
		var image:Image=Gilt.kit(name).get_image()
		if image.is_compressed():image.decompress()
		if not image.has_mipmaps():image.generate_mipmaps()
		var made:=ImageTexture.create_from_image(image)
		made.set_size_override(Vector2i(wide if wide>0 else size,size))
		_icons[key]=made
	return _icons[key]

static func close_icon(active: bool) -> Texture2D:return icon("round_close_hover" if active else "round_close",44)

static func arrow_icon() -> Texture2D:
	if _icons.has("arrow"):return _icons.arrow
	var image:=_canvas(32)
	_segment(image,Vector2(9,12),Vector2(16,20),3.2,GOLD)
	_segment(image,Vector2(16,20),Vector2(23,12),3.2,GOLD)
	image.resize(16,16,Image.INTERPOLATE_LANCZOS)
	_icons.arrow=ImageTexture.create_from_image(image)
	return _icons.arrow

static func check_icon(on: bool) -> Texture2D:return icon("check_on" if on else "check_off",24)
static func toggle_icon(on: bool) -> Texture2D:return icon("switch_on" if on else "switch_off",26,48)
static func dot_icon(on: bool) -> Texture2D:return icon("radio_on" if on else "radio_off",20)
