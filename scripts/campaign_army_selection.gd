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
		var group:Dictionary=host.game.armies[i]
		if int(group.team)!=0 or group.get("embarked")!=null:continue
		var point:Vector3=host.army_markers[i].position+Vector3.UP*.28
		if host.camera.is_position_behind(point):continue
		var pixel:Vector2=host.camera.unproject_position(point)
		if area:
			if rect.has_point(pixel):found.append(i)
		elif pixel.distance_to(at)<nearest:
			nearest=pixel.distance_to(at);found.assign([i])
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
	host.update_status("Valitud vägesid · %d" % ids.size())
	return true

func mark(icon:Node3D,selected:bool)->void:
	var ring:MeshInstance3D=icon.get_node_or_null("SelectionRing")
	if selected and ring==null:
		if ring_mesh==null:
			ring_mesh=TorusMesh.new();ring_mesh.inner_radius=.48;ring_mesh.outer_radius=.54;ring_mesh.rings=24;ring_mesh.ring_segments=5
			var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("aedfbd");ring_mesh.material=mat
		ring=MeshInstance3D.new();ring.name="SelectionRing";ring.mesh=ring_mesh;ring.position.y=.065;icon.add_child(ring)
	if ring!=null:ring.visible=selected
