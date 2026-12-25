extends Control

const Art = preload("res://scripts/ui_action_art.gd")
const Field = preload("res://scripts/battle_state.gd")
const OWN := Color("#77d9cd")
const FOE := Color("#ef9374")
const GOLD := Color("#f7d386")
const INK := Color("#14252a")
var view: Node3D
var hits: Array = []
const Contact=preload("res://scripts/battle_contact.gd")
static var banner_icons: Dictionary = {}
var map_input := Control.new()

static func insignia(kind: String) -> Texture2D:
	if not banner_icons.has(kind):
		var key := "ui-art-v263_unit_"+kind
		if not ResourceLoader.exists(Art.ROOT+key+".webp"):
			var role:=Contact.troop_role(kind)
			if role in ["vehicle","cavalry"]:key="tech/horsemanship" if role=="cavalry" or kind=="chariot" else "tech/mechanics"
			elif role=="siege":key="tech/ancient_artillery"
			elif kind=="crossbowman":key="tech/crossbows"
			elif role=="ranged":key="tech/archery" if "archer" in kind or kind=="javelinman" else "tech/gunpowder"
			elif "spear" in kind or kind in ["halberdier","pikeman"]:key="guard"
			else:key="tech/armor_craft"
		banner_icons[kind]=Art.texture(key)
	return banner_icons[kind]

func _ready() -> void:
	add_child(map_input)
	map_input.tooltip_text="Battlefield · click to move there"
	map_input.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	resized.connect(layout_map)
	map_input.gui_input.connect(map_event)
	layout_map()

func layout_map() -> void:
	map_input.position=Vector2(size.x-188,18)
	map_input.size=Vector2(165,143)
	map_input.visible=size.x>=720

func map_event(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var uv:Vector2=event.position/map_input.size
		var f:Dictionary=Field.FIELD
		view.host.camera_target=Vector3(lerpf(f.minX,f.maxX,uv.x),0,lerpf(f.minZ,f.maxZ,uv.y))
		view.host.update_camera()
		map_input.accept_event()

var next_update := 0.0
var last_camera := Transform3D()

func _process(delta: float) -> void:
	if view == null: return
	var camera: Camera3D = view.host.camera
	next_update -= delta
	if camera.global_transform != last_camera or next_update <= 0:
		last_camera = camera.global_transform
		next_update = 0.12
		queue_redraw()

func pick(at: Vector2) -> Variant:
	for i in range(hits.size()-1,-1,-1):
		if hits[i].rect.has_point(at): return hits[i].unit
	return null

func map_position(point: Dictionary, bounds: Rect2) -> Vector2:
	var f: Dictionary = Field.FIELD
	return bounds.position + bounds.size * Vector2(
		clampf(inverse_lerp(f.minX, f.maxX, point.x),0,1),
		clampf(inverse_lerp(f.minZ, f.maxZ, point.z),0,1))

var selection_box:=Rect2()
const Ui=preload("res://scripts/ui_theme.gd")
var frame:StyleBox

func marquee(start:Vector2,finish:Vector2)->void:
	selection_box=Rect2(start,finish-start).abs()
	queue_redraw()

var drag_arrow := PackedVector2Array()

func preview(start: Vector2, finish: Vector2) -> void:
	drag_arrow = PackedVector2Array([start, finish])
	queue_redraw()

func clear_preview() -> void:
	selection_box=Rect2()
	drag_arrow.clear()
	queue_redraw()

func _draw() -> void:
	hits.clear()
	if view == null or view.host.camera == null: return
	if selection_box.has_area():
		draw_rect(selection_box,Color(.55,.76,.65,.15))
		draw_rect(selection_box,OWN,false,1.5,true)
	if drag_arrow.size() == 2:
		var tip := drag_arrow[1]
		var back := (drag_arrow[0]-tip).normalized()
		draw_dashed_line(drag_arrow[0],tip,GOLD,2,6,true)
		draw_colored_polygon(PackedVector2Array([tip,tip+back.rotated(0.42)*12,tip+back.rotated(-0.42)*12]),GOLD)
	var bounds := map_input.get_rect()
	var overview := map_input.visible
	if overview:
		if frame==null:frame=Ui.card("normal",0,0);frame.shade=.4
		draw_style_box(frame,bounds.grow(8))
		var at: Vector3=view.host.camera_target
		var focus:=map_position({"x":at.x,"z":at.z},bounds)
		draw_arc(focus,7.5,0,TAU,20,Color("#eceddd"),1.2,true)
		for i in [1,2]:
			var p := bounds.position + bounds.size * (float(i)/3)
			draw_line(Vector2(p.x,bounds.position.y),Vector2(p.x,bounds.end.y),Color("#414f49"))
			draw_line(Vector2(bounds.position.x,p.y),Vector2(bounds.end.x,p.y),Color("#414f49"))
	var camera: Camera3D = view.host.camera
	for unit in view.battle.squads:
		if float(unit.hp) <= 0 or unit.get("retreated",false) or unit.get("reserve",false): continue
		var friendly := int(unit.team) == 0
		var chosen: bool = friendly and view.is_selected(unit)
		var tint := OWN if friendly else FOE
		var mark := map_position(unit, bounds)
		if overview:
			if chosen: draw_arc(mark,5,0,TAU,16,GOLD,1.4,true)
			if friendly: draw_circle(mark,2.8,tint)
			else: draw_colored_polygon(PackedVector2Array([mark+Vector2(0,-4),mark+Vector2(3.5,3),mark+Vector2(-3.5,3)]),tint)
		var id := "%d:%d" % [int(unit.team),int(unit.source)]
		if not view.markers.has(id): continue
		var base: Vector3 = view.markers[id].global_position
		if chosen and unit.get("manualOrder",false) and unit.get("target") is Dictionary:
			var goal: Dictionary = unit.target
			if overview: draw_line(mark,map_position(goal,bounds),GOLD,1.3,true)
			var end := Vector3(goal.x,view.ground(goal.x,goal.z)+0.4,goal.z)
			if not camera.is_position_behind(base) and not camera.is_position_behind(end):
				var dest := camera.unproject_position(end)
				draw_dashed_line(camera.unproject_position(base),dest,GOLD,2.0,7.0,true)
				draw_arc(dest,5.5,0,TAU,20,GOLD,2.0,true)
				if unit.has("fixedFacing"):
					var forward := Vector3(sin(float(unit.fixedFacing)),0,cos(float(unit.fixedFacing)))
					draw_line(dest,camera.unproject_position(end+forward*3),GOLD,2.0,true)
		if camera.is_position_behind(base): continue
		var screen := camera.unproject_position(base + Vector3.UP*2.8)
		var rect := Rect2((screen-Vector2(14,34)).round(),Vector2(28,28))
		if not get_viewport_rect().intersects(rect) or (overview and rect.intersects(bounds.grow(7))): continue
		hits.append({"rect":rect,"unit":unit})
		draw_line(rect.get_center(),screen,tint,1.5,true)
		# The mark of a squad is a coin in the colour of its realm.
		var middle:=rect.get_center()
		draw_circle(middle+Vector2(0,2),17.0,Color(0,0,0,.35),true,-1.0,true)
		draw_circle(middle,14.5,INK,true,-1.0,true);draw_circle(middle,13.4,Color(tint,.55),true,-1.0,true)
		draw_texture_rect(Ui.Gilt.kit("ring_lit" if chosen else "ring"),Rect2(middle-Vector2.ONE*19.0,Vector2.ONE*38.0),false)
		draw_texture_rect(insignia(unit.kind),Rect2(rect.position+Vector2(4,2),Vector2(20,20)),false)
		var morale := clampf(float(unit.get("morale",82))/100,0,1)
		var bar := Rect2(rect.position+Vector2(2,34),Vector2(24,4))
		draw_rect(bar.grow(1.2),Color("2b1504"))
		draw_rect(bar,Color("#464743"))
		bar.size.x *= morale
		draw_rect(bar,Color("#f08568") if morale < 0.4 else GOLD if morale < 0.65 else OWN)
		if unit.get("routing",false):
			draw_line(rect.position+Vector2(4,21),rect.position+Vector2(24,4),FOE,2.6,true)
