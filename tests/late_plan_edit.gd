extends SceneTree
## godot --headless -s tests/late_plan_edit.gd
const Edit=preload("res://scripts/house_plan_edit.gd")
const Plan=Edit.Plan
var bad:=0

func check(ok:bool,what:String)->void:
	if not ok:
		bad+=1
		push_error(what)

func house(id:String)->Dictionary:
	return {"id":id,"proportionsV1":{},"rooms":[],"openings":[],"items":[],"wallRuns":[],"inner":[],"fences":[],"wallFinishes":[]}

func run()->void:
	var previous:=0.
	for era in 7:
		var limit:=Edit.room_limit(era)
		check(limit>previous,"No increase in room limit at age "+str(era));previous=limit
		if era<3:
			check(limit==[8.5,10.5,12.3][era],"Changed an early era")
			continue
		var plan:=house("house@"+str(era))
		var original:=plan.duplicate(true)
		var unit:=Plan.units_per_m(plan)
		var sheet:=Edit.sheet_for(plan,era)
		var center:=sheet.get_center()
		# Preserve the old lower pixel limits, including lean-tos and tiny
		# garden plots. Only the available sheet and upper metre caps change.
		for minimum:Array in [["rect",35.],["yard",65.],["plot",65.]]:
			var tool:String=minimum[0]
			var threshold:float=minimum[1]
			check(Edit.candidate(plan,tool,center,center+Vector2(threshold-.5,120),era,sheet).is_empty(),"Accepted undersized "+tool)
			check(not Edit.candidate(plan,tool,center,center+Vector2(threshold,120),era,sheet).is_empty(),"Rejected minimum "+tool)
		check(Edit.candidate(plan,"round",center,center+Vector2.RIGHT*24.5,era,sheet).is_empty(),"Round below minimum")
		var full:=Edit.add_shape(plan,"plot",sheet.position+Vector2.ONE*30,sheet.end-Vector2.ONE*30,era,sheet)
		check(full.has("design") and full.design.plot.size()==4 and full.design.plot[0].x<0,"Full sheet lot clipped")
		if full.has("design"):
			var restored:Dictionary=JSON.parse_string(JSON.stringify(full.design))
			check(Edit.sheet_for(restored,era).encloses(sheet),"Saved plot clipped")
		var start:=center-Vector2(limit*.5,2.)*unit
		var end:=center+Vector2(limit*.5+1.,2.)*unit
		var preview:=Edit.candidate(plan,"rect",start,end,era,sheet)
		var result:=Edit.add_shape(plan,"rect",start,end,era,sheet)
		check(result.has("design") and result.design.rooms[0]==preview,"Preview differs from built shape")
		check(absf((Plan.point(preview.b).x-start.x)/unit-limit)<.001,"Fitted width at "+str(era))
		var circle:=Edit.candidate(plan,"round",center,end+Vector2(300,0),era,sheet)
		check(absf(circle.r*2./unit-limit)<.001,"Circle width at "+str(era))
		var snap:=Edit.snap(plan,"line",start,false,sheet)
		check(snap.distance_to(start)<1.,"Snapped to old sheet")
		check(plan==original,"Preview edited a plan")
		var run:=plan
		var corners:=[start,start+Vector2.RIGHT*(limit-.2)*unit,end-Vector2.RIGHT*1.2*unit,start+Vector2.DOWN*4.*unit,start]
		for i in 4:
			var segment:=Edit.add_shape(run,"line",corners[i],corners[i+1],era,sheet)
			check(segment.has("design"),"Could not close room with valid span")
			if not segment.has("design"):break
			run=segment.design
		check(run.rooms.size()==1,"No free room")
		var saved:Dictionary=JSON.parse_string(JSON.stringify(run))
		check(absf(Plan.units_per_m(saved)-unit)<.0001,"Lost scale in save")
		check(Edit.sheet_for(saved,era).has_point(start),"Lost the west wall after loading")
		var narrow:=Edit.add_shape(plan,"rect",center,center+Vector2(3.9,8.0)*unit,era)
		check(narrow.has("design"),"No narrow room")
	# Expanded factory plans and early historical plots keep their original coordinates.
	var works:=house("engineworks@5")
	works.rooms=[{"type":"rect","a":{"x":-1150.,"y":-900.},"b":{"x":1850.,"y":950.}}]
	var works_sheet:=Edit.sheet_for(works,5)
	check(works_sheet.has_point(Vector2(-1150,-900)) and works_sheet.has_point(Vector2(1850,950)),"Long factory clipped")
	var item:=Edit.place_item(works,"engineStand",Vector2(-1040.,-610.),false)
	check(item.has("design") and item.design.items[0].point.x<0,"Fixture clipped to the old sheet")
	if item.has("design"):
		var moved:=Edit.move_item(item.design,0,Vector2(1670,830),false)
		check(moved.has("design") and moved.design.items[0].point.x>960,"Cannot move beyond original canvas")
	check(Plan.grid(Vector2(-99,611),false)==Vector2(30,580),"Original grid changed")
	print("LATE_PLAN_EDIT ",bad," errors")
	quit(0 if bad==0 else 1)

func _initialize()->void:run.call_deferred()
