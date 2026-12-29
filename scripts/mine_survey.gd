extends RefCounted

## A read-only view over the same nine detail tiles used by building placement.
## No new worlds, resource rolls or map reveals when the player opens a card.
const Sites=preload("res://scripts/mineral_sites.gd")
const Districts=preload("res://scripts/district_context.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const TILE:=Vector2(225.,195.)
const OWN:=Color("65efb4")
const WILD:=Color("ffd34a")
const FOREIGN:=Color("ff5645")
const INK:=Color("101c25")
var kind:=""
var center:=Vector2i(-1,-1)
var marks:Array[Dictionary]=[]
var remaining:=0.

static func active_kind(host)->String:
	if not host.detail_mode or not host.build_placement_mode or host.battle_view!=null or not host.can_build_on_detail():return ""
	if host.build_select.selected<0:return ""
	var id:=str(host.build_select.get_item_metadata(host.build_select.selected))
	return id if Sites.TYPES.has(id) else ""

static func available(world:Dictionary,buildings:Array,id:String)->Dictionary:
	if not world.has("resources"):return {}
	var site:Variant=Sites.mineral_site(world,id)
	if site==null or Sites.placement(world,id,site,buildings).has("error"):return {}
	return site

static func color(team:int)->Color:
	return WILD if team<0 else OWN if team==0 else FOREIGN

func update(host,dt:float)->bool:
	var id:=active_kind(host)
	var tile:Vector2i=host.selected if host.detail_inspection else host.player
	remaining-=dt
	if id==kind and (id.is_empty() or (tile==center and remaining>0.)):return false
	remaining=.35
	kind=id
	center=tile
	marks.clear()
	if kind.is_empty():return true
	var neighbors:Node=host.detail_root.get_node_or_null("NeighborTiles") if is_instance_valid(host.detail_root) else null
	var areas:Dictionary=host.territory_allocation.get("national",{})
	for row in range(-1,2):
		for col in range(-1,2):
			var delta:=Vector2i(col,row)
			var at:=center+delta
			var key:=Districts.key(at)
			if at.x<0 or at.y<0 or at.x>=Grid.COLS or at.y>=Grid.ROWS:continue
			if not host.reveal_all and not host.game.explored[0].has(key):continue
			var city:Variant=Districts.at_city(host.game.cities,at)
			var owner:=int(areas.get(key,{}).get("team",-1))
			var world:Dictionary={}
			var buildings:Array=[]
			if city!=null:
				world=city.world
				buildings=city.economy.buildings
				owner=int(city.team)
			elif host.game.get("tileWorlds",{}).has(key):
				world=host.game.tileWorlds[key]
			else:
				var adjacent:Node=neighbors.tile_at(at) if is_instance_valid(neighbors) else null
				var nature:Node=adjacent.get_node_or_null("Nature") if is_instance_valid(adjacent) else null
				if is_instance_valid(nature):world=nature.world_data
				else:world=host.detail_world_previews.get(host.preview_key(at.x,at.y),{})
			var site:=available(world,buildings,id)
			if site.is_empty():continue
			var p:=Vector2(float(site.x),float(site.z))+Vector2(delta)*TILE
			marks.append({"point":p,"height":host.detail_rendered_height(p.x,p.y),"ink":color(owner),"tile":at})
	return true

static func pixels(extent:Vector2)->float:
	return minf(extent.x,extent.y)*.5/(TILE.length()*1.60)

func pick(extent:Vector2,at:Vector2)->Dictionary:
	var nearest:={}
	var distance:=10.
	for mark in marks:
		var dot:Vector2=extent*.5+mark.point*pixels(extent)
		var d:=at.distance_to(dot)
		if d<distance:
			distance=d
			nearest=mark
	return nearest

func draw_map(canvas:Control,target:Vector3)->void:
	var mid:=canvas.size*.5
	var radius:=minf(mid.x,mid.y)
	var scale:=pixels(canvas.size)
	canvas.draw_circle(mid,radius,INK)
	var step:=TILE*scale
	for row in range(-1,2):
		for col in range(-1,2):
			var box:=Rect2(mid+Vector2(col,row)*step-step*.5,step)
			canvas.draw_rect(box,Color("345457") if row==0 and col==0 else Color("20363e"))
			canvas.draw_rect(box,Color("9d8959"),false,1.)
	for mark in marks:
		var dot:Vector2=mid+mark.point*scale
		canvas.draw_circle(dot,4.6,INK)
		canvas.draw_circle(dot,3.4,mark.ink)
	canvas.draw_arc(mid+Vector2(target.x,target.z)*scale,5.,0.,TAU,20,Color.WHITE,1.4,true)

func draw_field(canvas:Control,host,icons:Dictionary)->void:
	if kind.is_empty():return
	var mid:=canvas.size*.5
	var extent:=Vector2(maxf(40.,mid.x-86.),maxf(32.,mid.y-minf(215.,canvas.size.y*.245)))
	var camera:Camera3D=host.camera
	var focus:Vector3=host.camera_target
	var icon:Texture2D=icons.get(Sites.TYPES[kind])
	var used:Array[Rect2]=[]
	for mark in marks:
		var p:Vector2=mark.point
		var point:=Vector3(p.x,mark.height+1.,p.y)
		var d:=p.distance_to(Vector2(focus.x,focus.z))
		var v:=camera.unproject_position(point)-mid
		var behind:=camera.is_position_behind(point)
		if behind:v=-v
		if behind and v.is_zero_approx():v=Vector2.DOWN
		var factor:=maxf(absf(v.x)/extent.x,absf(v.y)/extent.y)
		var on_map:=not behind and factor<=1.
		var at:=mid+v if on_map else mid+v/maxf(.001,factor)
		var dir:=v.normalized() if not on_map else Vector2.DOWN
		if on_map:at.y-=25.
		# Offset nearly collinear labels along the edge without changing bearing.
		var tangent:=Vector2.DOWN if absf(dir.x)>.7 else Vector2.RIGHT
		for i in 17:
			var test:=at+tangent*ceilf(i*.5)*(88. if tangent.x!=0. else 40.)*(1 if i%2 else -1)
			if not Rect2(mid-extent-Vector2(12.,36.),2.*extent+Vector2(24.,72.)).has_point(test):continue
			var box:=Rect2(test-Vector2(43.,18.),Vector2(86.,36.))
			if used.any(func(old):return old.intersects(box)):continue
			used.append(box)
			at=test
			break
		var ink:Color=mark.ink
		# Keep the ore and number in fixed columns. Attach the pointer
		# to the rectangle boundary, even for diagonal bearings.
		var border:=minf(39./maxf(.001,absf(dir.x)),12./maxf(.001,absf(dir.y)))
		var tip:=at+dir*(border+1.)
		var side:=dir.orthogonal()*6.
		var arrow:=PackedVector2Array([tip+dir*11.,tip+side,tip-side])
		canvas.draw_colored_polygon(arrow,ink)
		canvas.draw_polyline(PackedVector2Array([arrow[0],arrow[1],arrow[2],arrow[0]]),INK,1.3,true)
		var bar:=Rect2(at-Vector2(39.,12.),Vector2(78.,24.))
		canvas.draw_rect(bar,INK)
		canvas.draw_rect(bar,ink.darkened(.25),false,1.)
		canvas.draw_string(ThemeDB.fallback_font,at+Vector2(-13.,5.),canvas.tr("%d m")%roundi(d),HORIZONTAL_ALIGNMENT_CENTER,50,14,ink)
		var badge:=at-Vector2(26.,0.)
		if icon:canvas.draw_texture_rect(icon,Rect2(badge-Vector2.ONE*9.,Vector2.ONE*18.),false)
		else:canvas.draw_circle(badge,4.,ink)
