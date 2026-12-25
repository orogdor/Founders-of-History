extends Control
## The corner of the chosen thing at the lower right, the twin of the map corner. Its picture
## stands in the disc, the name lies over it on parchment and the figures below that. The four
## commands sit in the rings along the edge; their names hang out from behind the frame.
const UiTheme=preload("res://scripts/ui_theme.gd")
const Gilt=preload("res://scripts/gilt_box.gd")
const Shield=preload("res://scripts/realm_shield.gd")
const FRAME:=Vector2(346,378)
const DISC:=Rect2(87,94,226,226)
## Share of the disc above the band of the name.
const CUT:=.522
const RINGS:=[Vector2(86.4,97.6),Vector2(52.6,152.5),Vector2(47.6,214.5),Vector2(47.6,276.5)]
## Where the outer edge of the frame runs beside each ring.
const EDGES:=[50.,23.,14.,14.]
## Room for the longest name of a command beyond the frame.
const REACH:=150.
const LINES:=[243.,261.5,279.]
const INK:=Color("2f1b08")
const OUTLINE:=[Vector2(344,0),Vector2(327,12),Vector2(311,16),Vector2(241,21),Vector2(175,25),Vector2(129,37),Vector2(93,56),Vector2(59,83),Vector2(39,109),Vector2(25,137),Vector2(16,167),Vector2(12,200),Vector2(12,330),Vector2(22,340),Vector2(248,340),Vector2(297,346),Vector2(343,376)]

class Plate extends TextureRect:
	## Clicks beside the curved edge belong to the map.
	func _has_point(at:Vector2)->bool:return Geometry2D.is_point_in_polygon(at*FRAME/size.max(Vector2.ONE),PackedVector2Array(OUTLINE))

var fit:=1.
var narrow:=false
var plate:Plate
var ring:TextureRect
var painting:TextureRect
var band:UiTheme.Tag
var shield:Control
var spot:Button
var slab:Panel
var figures:Array[Label]=[]
var tags:Array[UiTheme.Tag]=[]
var medals:Array[TextureRect]=[]
var orders:Array[Button]=[]
var picture_for:=""

func _init()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE;theme=UiTheme.shared()
	slab=Panel.new();slab.add_theme_stylebox_override("panel",UiTheme.sheet(8));add_child(slab)
	for i in 4:
		var tag:=UiTheme.tag("");tag.name="Tag%d"%i;add_child(tag);tags.append(tag)
	plate=Plate.new();plate.texture=Gilt.kit("pick_corner");plate.mouse_filter=Control.MOUSE_FILTER_STOP;plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;plate.stretch_mode=TextureRect.STRETCH_SCALE;add_child(plate)
	painting=image("");painting.name="Painting"
	var cut:=Shader.new()
	cut.code="""shader_type canvas_item;
uniform float bottom = 1.0;   // the band of the name covers the edge of the picture
uniform vec2 focus = vec2(0.5, 0.3);
uniform float zoom = 1.0;     // share of the picture's width that fills the disc
uniform float aspect = 1.0;
void fragment() {
	vec2 at = focus + (UV - vec2(0.5, bottom * 0.5)) * vec2(1.0, aspect) * zoom;
	vec4 c = texture(TEXTURE, at);
	if (at.x < 0.0 || at.y < 0.0 || at.x > 1.0 || at.y > 1.0) c.a = 0.0;
	vec3 night = mix(vec3(0.17, 0.31, 0.45), vec3(0.03, 0.07, 0.12), smoothstep(0.0, 0.55, distance(UV, vec2(0.5, bottom * 0.45))));
	float d = distance(UV, vec2(0.5));
	COLOR = vec4(mix(night, c.rgb, c.a), (1.0 - smoothstep(0.5 - fwidth(d) * 1.5, 0.5, d)) * step(UV.y, bottom));
}"""
	var paint:=ShaderMaterial.new();paint.shader=cut;painting.material=paint
	ring=image("pick_ring")
	for i in 4:
		var medal:=image("medal");medal.name="Medal%d"%i;medals.append(medal)
	shield=Shield.of(0,Vector2.ZERO);add_child(shield)
	band=UiTheme.tag("");band.face_=UiTheme.title_font();add_child(band)
	for i in 3:
		var line:=Label.new();line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;line.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		line.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		line.add_theme_font_override("font",UiTheme.bold());line.add_theme_color_override("font_color",Color("f6e8c6") if i==0 else Color("ddd3bb"));add_child(line);figures.append(line)
	spot=Button.new();spot.flat=true;spot.name="Portrait";spot.focus_mode=Control.FOCUS_NONE;add_child(spot)
	for state:String in ["normal","hover","pressed","focus"]:spot.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for i in 4:
		var order:=Button.new();order.name="Order%d"%i;order.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		order.expand_icon=true;order.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;order.clip_text=true
		for signal_:String in ["mouse_entered","mouse_exited","focus_entered","focus_exited","button_down","button_up"]:order.connect(signal_,light.bind(i))
		add_child(order);orders.append(order)

func image(piece:String)->TextureRect:
	var node:=TextureRect.new();node.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;node.stretch_mode=TextureRect.STRETCH_SCALE;node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	if not piece.is_empty():node.texture=Gilt.kit(piece)
	add_child(node);return node

## focus: the point of the picture that comes to the middle of the upper half of the disc.
func show_picture(path:String,focus:=Vector2(.5,.31),zoom:=1.)->void:
	if path==picture_for:return
	picture_for=path
	var texture:Texture2D=load(path);painting.texture=texture
	var paint:ShaderMaterial=painting.material
	paint.set_shader_parameter("focus",focus);paint.set_shader_parameter("zoom",zoom);paint.set_shader_parameter("aspect",float(texture.get_width())/maxf(1.,texture.get_height()))

func show_name(words:String)->void:
	if band.text!=words:band.text=words

func show_figures(lines:Array)->void:
	for i in 3:
		var words:String=str(lines[i]) if i<lines.size() else ""
		if figures[i].text==words:continue
		figures[i].text=words;fit_line(i)

## Every line is as large as the disc is wide at its height.
func fit_line(i:int)->void:
	var line:=figures[i];var face:=UiTheme.bold()
	var down:float=LINES[i]-DISC.get_center().y+7.
	var room:=2.*sqrt(maxf(0.,pow(DISC.size.x*.5-7.,2)-down*down))*fit
	var letters:=clampi(roundi((16. if i==0 else 15.)*fit),11,20)
	while letters>10 and face.get_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x>room:letters-=1
	line.add_theme_font_size_override("font_size",letters)
	line.position=Vector2(DISC.get_center().x-DISC.size.x*.5,LINES[i]-10.)*fit;line.size=Vector2(DISC.size.x,20.)*fit

func relayout(viewport:Vector2,fit_:float,narrow_:bool)->void:
	fit=fit_;narrow=narrow_
	for part:CanvasItem in [plate,painting,ring,band,shield,spot]+tags+medals:part.visible=not narrow
	slab.visible=narrow
	for line in figures:line.visible=not narrow
	if narrow:
		size=Vector2(viewport.x-12.,40.);position=Vector2(6,viewport.y-126.);slab.position=Vector2.ZERO;slab.size=size
	else:
		size=FRAME*fit;position=viewport-size
		plate.size=size;ring.size=size
		painting.position=DISC.position*fit;painting.size=DISC.size*fit;painting.material.set_shader_parameter("bottom",CUT)
		spot.position=painting.position;spot.size=painting.size*Vector2(1.,CUT)
		band.size=Vector2(276,40)*fit;band.position=Vector2(DISC.get_center().x-138.,193.)*fit;band.letters=clampi(roundi(20.*fit),12,26)
		shield.size=Vector2(47,55)*fit;shield.position=(Vector2(278.7,71.)-Vector2(23.5,27.5))*fit
		for i in 3:fit_line(i)
	place_orders()

## The names are as long as their words; a very long one gets smaller letters.
func place_orders()->void:
	var face:=UiTheme.bold()
	for i in 4:
		var order:=orders[i]
		if narrow:
			for state:String in ["normal","hover","pressed","disabled"]:order.add_theme_stylebox_override(state,UiTheme.button_plate(state,6,4))
			for tint:String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color","font_hover_pressed_color"]:order.remove_theme_color_override(tint)
			order.icon_alignment=HORIZONTAL_ALIGNMENT_LEFT;order.alignment=HORIZONTAL_ALIGNMENT_LEFT;order.add_theme_font_size_override("font_size",11);order.add_theme_constant_override("icon_max_width",18)
			order.add_theme_constant_override("h_separation",4);order.position=Vector2(4.+i*(size.x-8.)/4.,4);order.size=Vector2((size.x-8.)/4.-4.,32);continue
		var at:Vector2=RINGS[i];var edge:float=EDGES[i];var letters:=clampi(roundi(16.*fit),12,20)
		var words:=order.text;var most:=(REACH+edge-32.)*fit
		while letters>10 and face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x>most:letters-=1
		var long:=minf(face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,letters).x/fit,most/fit)
		var left:=edge-maxf(long+34.,86.);var high:=34.
		tags[i].position=Vector2(left,at.y-high*.42)*fit;tags[i].size=Vector2(at.x-left,high)*fit
		medals[i].position=(at-Vector2.ONE*27.8)*fit;medals[i].size=Vector2.ONE*55.6*fit
		order.position=Vector2(left,at.y-24.)*fit;order.size=Vector2(at.x+27.8-left,48.)*fit
		order.add_theme_font_override("font",face);order.add_theme_font_size_override("font_size",letters)
		order.alignment=HORIZONTAL_ALIGNMENT_CENTER;order.icon_alignment=HORIZONTAL_ALIGNMENT_RIGHT
		order.add_theme_constant_override("icon_max_width",roundi(31.*fit));order.add_theme_constant_override("h_separation",roundi((at.x-15.5-edge)*fit))
		var clear:=StyleBoxEmpty.new();clear.content_margin_left=15.*fit;clear.content_margin_right=12.3*fit;clear.content_margin_top=2.*fit;clear.content_margin_bottom=2.*fit
		for state:String in ["normal","hover","pressed","disabled","focus","hover_pressed"]:order.add_theme_stylebox_override(state,clear)
		for tint:String in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_hover_pressed_color"]:order.add_theme_color_override(tint,INK)
		order.add_theme_color_override("font_disabled_color",Color(INK,.62));order.add_theme_color_override("icon_disabled_color",Color(.62,.62,.62,.75))
		light(i)

func light(i:int)->void:
	var order:=orders[i];var on:=order.is_hovered() or order.has_focus()
	medals[i].texture=Gilt.kit("medal_off" if order.disabled else "medal_on" if order.button_pressed or order.is_pressed() else "medal_hover" if on else "medal")
	tags[i].self_modulate=Color(.80,.78,.74) if order.disabled else Color(1.10,1.08,1.02) if on else Color.WHITE
