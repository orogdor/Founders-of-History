extends RefCounted
const Bronze = preload("res://scripts/bronze_river_bridge.gd")
const Iron = preload("res://scripts/iron_river_bridge.gd")

static func set_period(crossing: Node3D, age: int) -> void:
	var period := age if age in [1,2] else 0
	if crossing.get_meta("crossing_visual_period",0) == period:
		return
	var span: Node3D
	if period > 0:
		span = crossing.get_node_or_null("BronzeTimberBridge" if period == 1 else "IronArchBridge")
		if span == null:
			var stretch := crossing.transform.basis.get_scale().abs()
			var length_m := stretch.x * 2.55
			if period == 1:
				span = Bronze.create_span(length_m,minf(stretch.z,4.8),0.82,2)
			else:
				span = Iron.create_span(length_m,minf(stretch.z,5.4),1.25,2)
			span.scale = Vector3.ONE / stretch
			crossing.add_child(span)
	for child: Node in crossing.get_children():
		if child is Node3D:
			if child.name in ["BronzeTimberBridge","IronArchBridge"]:
				child.visible = child == span
			else:
				child.visible = period == 0
	crossing.set_meta("crossing_visual_period",period)


# Height of the walkable surface in the coordinate system of its detail tile.
# Stored bridge transforms contain sloping bank-to-bank X and a vertical Y.
# Do not use the inverse at y=0: on a sloped span that can move an XZ point.
static func deck_height(crossing:Node3D,at:Vector2) -> Variant:
	var pose:=crossing.transform
	var span:=Vector2(pose.basis.x.x,pose.basis.x.z)
	var wide:=Vector2(pose.basis.z.x,pose.basis.z.z)
	var det:=span.cross(wide)
	if absf(det)<.001:return null
	var delta:=at-Vector2(pose.origin.x,pose.origin.z)
	var x:=delta.cross(wide)/det;var z:=span.cross(delta)/det
	var period:=int(crossing.get_meta("crossing_visual_period",0))
	var phase:=minf(absf(x)/1.275,1.)
	if absf(x)>1.30:return null
	var lift:=0.
	if period==0:
		if absf(z)>.47:return null
		# The imported plank deck is flat in the middle with short ramps.
		lift=(3.10-.55*minf(x*x,.57))*pose.basis.y.length()
		if absf(x)>.75:lift=lerpf(2.79,.41,clampf((absf(x)-.75)/.50,0.,1.))*pose.basis.y.length()
	else:
		var width_m:=minf(wide.length(),4.8 if period==1 else 5.4)
		if absf(z)*wide.length()>width_m*.47:return null
		var unit:=clampf(width_m/(4.3 if period==1 else 4.8),.22,1.5)
		lift=(.16 if period==1 else .20)*unit+(.82 if period==1 else 1.25)*(1.-phase*phase)
	return pose.origin.y+pose.basis.x.y*x+lift
