extends RefCounted
## The player's hand on the waterfront: quays and breakwaters are dragged along the
## water, shown as a ghost with the ships that will lie there, and handed to the builders.
const Rules=preload("res://scripts/waterfront.gd")
const Channel=preload("res://scripts/harbor_channel.gd")
const Contexts=preload("res://scripts/district_context.gd")
const Economy=preload("res://scripts/economy_rules.gd")
const Feedback=preload("res://scripts/build_feedback.gd")
const Builder=preload("res://scripts/builder_sim.gd")
const Labor=preload("res://scripts/labor_allocation.gd")
const Nav=preload("res://scripts/local_navigation.gd")
const HP:=350
var host:Node
var charts:={}
var chart_key:=[]
var checked:={}

func _init(owner_:Node)->void:
	host=owner_

func type()->String:
	var list:OptionButton=host.build_select
	return str(list.get_item_metadata(list.selected)) if list.item_count>0 else ""

func drawing()->bool:
	return type() in Rules.LINES and host.wall_drawing_active()

## Height of the shore and the open sea, also over the neighbouring water tiles.
func soundings(ctx:Dictionary)->Array:
	var key:=[int(ctx.c),int(ctx.r),int(host.game.get("terrainRevision",0))]
	if key!=chart_key:
		chart_key=key
		charts.clear()
	return sounded(host,ctx,charts)

static func sounded(host,ctx:Dictionary,charts:Dictionary)->Array:
	var at:=Vector2i(int(ctx.c),int(ctx.r))
	var surface:=func(x,z):return Channel.surface(host,ctx,Vector2(x,z),charts)
	var ocean:=func(x,z):
		var offset:=Channel.cell_offset(Vector2(x,z))
		var cell:=at+offset
		if not Rect2i(0,0,Rules.Channel.Grid.COLS,Rules.Channel.Grid.ROWS).has_point(cell):return false
		if offset!=Vector2i.ZERO and host.grid[cell.y*Channel.Grid.COLS+cell.x].land:return false
		if not charts.has(cell):charts[cell]=host.detail_visual_for(cell.x,cell.y)
		if charts[cell].size()!=289:return false
		return Channel.Terrain.visual_sample(charts[cell],x-offset.x*225.,z-offset.y*195.).w<0.
	var cliffs:Variant=host.get("cliff_ground")
	var rock:=func(x,z):return cliffs!=null and cliffs.blocks(Channel.Grid.center(at.x,at.y)+Vector2(x,z)/Vector2(4.5,3.9))
	return [surface,ocean,rock]

func plan(kind:String,stroke:Array)->Dictionary:
	var ctx:Dictionary=host.current_build_context()
	var chart:=soundings(ctx)
	return Rules.plan(kind,stroke,chart[0],chart[1],ctx.economy.buildings,chart[2])

func cost(kind:String,count:int)->Dictionary:
	var bill:Dictionary=Feedback.cost_for(kind).duplicate()
	for key in bill:bill[key]=float(bill[key])*count
	return bill

func preview(stroke:Array)->void:
	var kind:=type()
	host.clear_wall_preview()
	var made:=plan(kind,stroke)
	var error:=str(made.get("error",""))
	var sections:Array=made.get("segments",[])
	if error.is_empty():error=str(place(kind,made,true).get("error",""))
	host.building_preview_error=error
	host.wall_preview_segments=sections.size()
	var berths:=[]
	if kind=="quay" and not sections.is_empty():berths=future_berths(sections)
	host.wall_preview=ghost(kind,sections,berths,not error.is_empty(),stroke)
	host.detail_root.add_child(host.wall_preview)
	if not error.is_empty():
		host.update_status(host.tr(error),false)
		return
	var text:String=host.tr("%d sections · %s")%[sections.size(),Feedback.cost_line(cost(kind,sections.size()))]
	if kind=="quay":text+=" · "+(host.tr("ships alongside: %d")%berths.size() if not berths.is_empty() else host.tr("too short for a ship yet"))
	host.update_status(text+" · "+host.tr("Esc finishes"),false)

## Berths of the whole waterfront once the drawn quay stands.
func future_berths(sections:Array)->Array:
	var ctx:Dictionary=host.current_build_context()
	var all:=[]
	for b:Dictionary in ctx.economy.buildings:
		if b.get("type","") not in ["quay","dock"] or not Rules.alive(b):continue
		var copy:=b.duplicate()
		if b.has("edge"):copy.edge=b.edge.duplicate()
		copy.ready=true
		all.append(copy)
	for s:Dictionary in sections:all.append(s.merged({"ready":true,"hp":1}))
	Rules.mark_berths(all,era(ctx))
	return all.filter(func(b):return b.get("berth",false))

func era(ctx:Dictionary)->int:
	return clampi(int(host.game.ages[int(ctx.team)]),0,6)

func ghost(kind:String,sections:Array,berths:Array,wrong:bool,stroke:Array)->Node3D:
	var root:=Node3D.new()
	root.name="WaterfrontPreview"
	var fill:=StandardMaterial3D.new()
	fill.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	fill.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	fill.cull_mode=BaseMaterial3D.CULL_DISABLED
	fill.albedo_color=Color(.85,.2,.16,.42) if wrong else Color(.45,.83,.5,.40)
	var pen:=fill.duplicate() as StandardMaterial3D
	pen.albedo_color=Color(1.,.55,.45,.95) if wrong else Color(.85,1.,.82,.95)
	pen.no_depth_test=true
	var mesh:=ImmediateMesh.new()
	if not sections.is_empty():
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,fill)
		for s:Dictionary in sections:
			for strip:Array in profile(kind):
				var a:=Rules.at(s,0.,strip[0]);var b:=Rules.at(s,1.,strip[0]);var c:=Rules.at(s,1.,strip[2]);var d:=Rules.at(s,0.,strip[2])
				var y0:float=Rules.BASE+strip[1];var y1:float=Rules.BASE+strip[3]
				for p:Vector3 in [Vector3(a.x,y0,a.y),Vector3(b.x,y0,b.y),Vector3(c.x,y1,c.y),Vector3(a.x,y0,a.y),Vector3(c.x,y1,c.y),Vector3(d.x,y1,d.y)]:mesh.surface_add_vertex(p)
		mesh.surface_end()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES,pen)
	var any:=false
	for s:Dictionary in sections:
		var deep:=Rules.half_depth(s) if kind=="quay" else Vector2(1.,1.)
		var ring:=Rules.outline(s,deep.x,deep.y)
		var y:=Rules.BASE+(.56 if kind=="quay" else Rules.CREST+.06)
		for i in 4:
			mesh.surface_add_vertex(Vector3(ring[i].x,y,ring[i].y));mesh.surface_add_vertex(Vector3(ring[(i+1)%4].x,y,ring[(i+1)%4].y))
		any=true
	var long:=float(Rules.SHIP_LENGTH[era(host.current_build_context())])
	for b:Dictionary in berths:
		var hull:=PackedVector2Array()
		for q:Vector2 in [Vector2(-.5,.0),Vector2(-.36,.13),Vector2(.0,.165),Vector2(.32,.13),Vector2(.5,.0),Vector2(.32,-.13),Vector2(.0,-.165),Vector2(-.36,-.13)]:
			var local:=Vector2(q.x*long,-Rules.FRONT-long*.174-.1+q.y*long)
			hull.append(Rules.centre(b)+local.rotated(-float(b.shoreAngle)))
		for i in hull.size():
			var p:=hull[i];var q:=hull[(i+1)%hull.size()]
			mesh.surface_add_vertex(Vector3(p.x,.3,p.y));mesh.surface_add_vertex(Vector3(q.x,.3,q.y))
		any=true
	if not any:
		var line:=Rules.points_of(stroke)
		for i in line.size():
			var p:=line[i];var q:=line[mini(i+1,line.size()-1)]
			if i==line.size()-1 and i>0:break
			if line.size()==1:q=p+Vector2(1.5,0.);p-=Vector2(1.5,0.)
			mesh.surface_add_vertex(Vector3(p.x,maxf(.1,host.detail_rendered_height(p.x,p.y))+.3,p.y));mesh.surface_add_vertex(Vector3(q.x,maxf(.1,host.detail_rendered_height(q.x,q.y))+.3,q.y))
	mesh.surface_end()
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return root

## Cross-section of the ghost: [distance, height, distance, height] of every strip.
static func profile(kind:String)->Array:
	if kind=="breakwater":return [[-3.,-.4,-1.,Rules.CREST],[-1.,Rules.CREST,1.,Rules.CREST],[1.,Rules.CREST,3.,-.4]]
	return [[-Rules.FRONT,-.5,-Rules.FRONT,.5],[-Rules.FRONT,.5,Rules.BACK,.5],[Rules.BACK,.5,Rules.BACK+Rules.RAMP,-.1]]

func finish(stroke:Array)->void:
	var kind:=type()
	host.clear_wall_preview()
	var made:=plan(kind,stroke)
	if made.has("error"):host.update_status(host.tr(made.error));return
	var result:=place(kind,made)
	if result.has("error"):host.update_status(host.tr(result.error));return
	host.clear_building_preview()
	host.update_resources_status()
	host.update_status((host.tr("Construction started: %d quay sections. Keep dragging · Esc finishes.") if kind=="quay" else host.tr("Construction started: %d breakwater sections. Keep dragging · Esc finishes."))%int(result.built))

func place(kind:String,made:Dictionary,validate_only:=false)->Dictionary:
	var sections:Array=made.get("segments",[])
	if sections.is_empty() or kind not in Rules.LINES:return {"error":"Drag along the shore."}
	var ctx:Dictionary=host.current_build_context()
	var parent:Dictionary=host.game.cities[host.active_city_index]
	var team:=int(parent.team)
	var rule:String=host.city_build_error(ctx,kind)
	if not rule.is_empty():return {"error":rule}
	var pending:=0
	for b:Dictionary in Contexts.all_buildings(parent):
		if not b.get("ready",false) and float(b.get("hp",0))>0:pending+=1
	if pending+sections.size()>12:return {"error":host.tr("Not enough places in the build queue: %d free.")%maxi(0,12-pending)}
	var bill:=cost(kind,sections.size())
	var stock:Dictionary=parent.economy.realms[team].resources
	var missing:=Feedback.shortage(stock,bill)
	if not missing.is_empty():return {"error":host.tr("Missing: ")+Feedback.format(missing)}
	var nav:LocalNavigation=host.ensure_city_runtime(ctx).nav
	var hall:={}
	for b:Dictionary in ctx.economy.buildings:
		if b.type=="hall" and Rules.alive(b):hall=b;break
	for s:Dictionary in sections:
		var way:Variant=nav.nearest(s.landEntry,4) if hall.is_empty() else nav.nearest_reachable(Nav.door(hall),s.landEntry,6)
		if way==null:return {"error":"Builders cannot reach this part of the shore."}
		s.landEntry=way
	if validate_only:return {"built":sections.size()}
	return {"built":build(host,ctx,parent,kind,made).size()}

## Puts the planned sections into the building queue of the town. Shared with the
## harbours of other towns.
static func build(host_:Node,ctx:Dictionary,parent:Dictionary,kind:String,made:Dictionary)->Array:
	var team:=int(parent.team)
	var unit:Dictionary=Feedback.cost_for(kind)
	var stock:Dictionary=parent.economy.realms[team].resources
	Rules.join_neighbours(made.joins,made.normals)
	var added:=[]
	for s:Dictionary in made.segments:
		Economy.spend_resources(stock,unit)
		var amount:=0.
		for value in unit.values():amount+=float(value)
		var b:Dictionary=s.merged({"team":team,"hp":HP,"ready":false,"progress":0,"parent":0,"timer":0,
			"materialsRemaining":amount,"materialsTotal":amount,"constructionReservation":unit.duplicate()})
		ctx.economy.buildings.append(b)
		Builder.clear_footprint(ctx.world,b)
		added.append(b)
	host_.ensure_city_runtime(ctx).nav.rebuild(ctx.economy.buildings,ctx.world.resources)
	var view:Node=host_.visible_city_detail(ctx)
	if view!=null:
		view.sync_buildings(ctx,clampi(int(host_.game.ages[team]),0,6))
		view.sync_removed_resources(ctx.world.resources,host_.elapsed,ctx.economy.buildings)
	Labor.allocate(host_.game,parent)
	return added
