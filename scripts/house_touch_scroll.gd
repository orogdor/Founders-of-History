extends ScrollContainer

var touch_index := -1
var touch_start := Vector2.ZERO
var start_scroll := Vector2i.ZERO
var dragging := false

func _input(event: InputEvent) -> void:
 if not is_visible_in_tree():
  touch_index = -1
  return
 if event is InputEventScreenTouch:
  if event.pressed and touch_index == -1 and get_global_rect().has_point(event.position):
   for control: Node in find_children("ForgeValue_*","HSlider",true,false):
    if control.is_visible_in_tree() and control.get_global_rect().has_point(event.position):return
   touch_index = event.index
   touch_start = event.position
   start_scroll = Vector2i(scroll_horizontal, scroll_vertical)
   dragging = false
  elif not event.pressed and event.index == touch_index:
   if dragging:
    propagate_notification(NOTIFICATION_SCROLL_END)
    get_viewport().set_input_as_handled()
   touch_index = -1
 elif event is InputEventScreenDrag and event.index == touch_index:
  var distance: Vector2 = event.position - touch_start
  var can_pan_y := vertical_scroll_mode != SCROLL_MODE_DISABLED and get_v_scroll_bar().max_value > size.y
  if distance.length_squared() > 64.0 and (can_pan_y or absf(distance.x) > absf(distance.y)):
   if not dragging:propagate_notification(NOTIFICATION_SCROLL_BEGIN)
   dragging = true
  if dragging:
   scroll_horizontal = start_scroll.x - roundi(distance.x)
   if can_pan_y:
    scroll_vertical = start_scroll.y - roundi(distance.y)
   get_viewport().set_input_as_handled()
