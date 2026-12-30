extends RefCounted

var ids:Dictionary={}
var box:ColorRect
var dragging:=false
var ring_mesh:TorusMesh

func clear()->void:
	ids.clear();dragging=false
	if is_instance_valid(box):box.hide()

func rectangle(host:Node,at:Vector2)->void:
	if box==null:
		box=ColorRect.new();box.mouse_filter=Control.MOUSE_FILTER_IGNORE;box.color=Color(.52,.82,.76,.24);host.add_child(box)
	var rect:=Rect2(host.drag_origin,at-host.drag_origin).abs()
	box.position=rect.position;box.size=rect.size;box.show()

func pick(host:Node,at:Vector2,additive:bool,area:bool)->bool:
	var rect:=Rect2(host.drag_origin,at-host.drag_origin).abs()
	var nearest:=18.0
	var found:Array[int]=[]
	for i:int in host.army_markers:
		if i<0 or i>=host.game.armies.size():continue
		var marker:Node3D=host.army_markers[i]
		if not is_instance_valid(marker) or not marker.is_visible_in_tree():continue
		var group:Dictionary=host.game.armies[i]
		if int(group.team)!=0 or group.get("embarked")!=null:continue
		var point:=marker.global_position
		if host.camera.is_position_behind(point):continue
		var pixel:Vector2=host.camera.unproject_position(point)
		var u:=clampf(host.get_viewport().get_visible_rect().size.y/900.,.72,1.7)*(1.-.16*smoothstep(70.,190.,host.zoom))
		var shield:Vector2=host.camera.unproject_position(point+Vector3.UP*.62*marker.scale.y)-Vector2(0,13.5*u)
		if area:
			if rect.intersects(Rect2(pixel,shield-pixel).abs().grow(2.)):found.append(i)
		else:
			var distance:=Geometry2D.get_closest_point_to_segment(at,pixel,shield).distance_to(at)
			if distance<nearest:
				nearest=distance;found.assign([i])
	if found.is_empty():
		if area and not additive:ids.clear();host.selected_entity="tile";host.update_army_markers()
		return area
	if not additive or host.selected_entity!="army":ids.clear()
	for i in found:
		var id:=int(host.game.armies[i].get("id",0))
		if not area and additive and ids.has(id):ids.erase(id)
		else:ids[id]=true
	host.selected_entity="tile" if ids.is_empty() else "army"
	host.army_command_mode=false;host.settler_command_mode=false;host.ship_command_mode=false
	host.refresh_army_options()
	for i in host.army_select.item_count:
		var group:Dictionary=host.game.armies[int(host.army_select.get_item_metadata(i))]
		if ids.has(int(group.get("id",0))):host.army_select.select(i);break
	host.update_army_markers()
	host.update_status("Selected troops · %d" % ids.size())
	return true

func mark(icon:Node3D,selected:bool)->void:
	var ring:MeshInstance3D=icon.get_node_or_null("SelectionRing")
	if selected and ring==null:
		if ring_mesh==null:
			ring_mesh=TorusMesh.new();ring_mesh.inner_radius=.48;ring_mesh.outer_radius=.54;ring_mesh.rings=24;ring_mesh.ring_segments=5
			var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.no_depth_test=true;mat.albedo_color=Color("ffce66");ring_mesh.material=mat
		ring=MeshInstance3D.new();ring.name="SelectionRing";ring.mesh=ring_mesh;ring.position.y=.065;icon.add_child(ring)
	if ring!=null:ring.visible=selected
