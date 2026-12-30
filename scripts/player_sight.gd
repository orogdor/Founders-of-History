extends RefCounted
## Detail maps use drawn ground and authored boundaries, not physics colliders.
## Sample terrain, and consider only buildings along the shot. Calling the
## walker's full navigation query for every metre also rejects open water.
const Districts=preload("res://scripts/district_context.gd")
const Campaign=preload("res://scripts/campaign_state.gd")
const Fort=preload("res://scripts/fortification_profile.gd")
const Collision=preload("res://scripts/house_collision.gd")
const Navigation=preload("res://scripts/local_navigation.gd")
const Period=preload("res://scripts/house_period_styles.gd")
const TILE=Vector2(225.,195.)
const STEP:=.43

## Match DetailNeighbors.add_known_nature. An explored preview is not
## visibility of a foreign town. The occupied tile is the actual scene.
static func hidden_town(state:Dictionary,site:Variant,here:bool)->bool:
	return not here and site!=null and int(site.team)!=0 and not Campaign.visible_now(state,0,site)

static func direction(walker)->Vector3:
	var h:=float(walker.yaw)
	var v:=float(walker.pitch)
	return Vector3(-sin(h)*cos(v),sin(v),-cos(h)*cos(v))

static func eye(walker)->Vector3:
	return walker.pos+Vector3.UP*1.49

## A vertical capsule, wide enough to allow a sweep with a hand weapon.
## Distance is to the near surface. Melee still needs a clear line.
static func aim(from:Vector3,ray:Vector3,entry:Dictionary,ranged:bool)->Dictionary:
	var mid:Vector3=entry.position
	var delta:=mid-from
	var along:=delta.dot(ray)
	if along<=0.:return {}
	var radius:=float(entry.radius)
	var span:=float(entry.span)
	var aim_at:=from+ray*along
	var core:=Vector3(mid.x,clampf(aim_at.y,mid.y-span,mid.y+span),mid.z)
	var projected:float=(core-from).dot(ray)
	var miss:float=core.distance_to(from+ray*projected)
	var sweep:=.035 if ranged else minf(.66,projected*.35)
	if miss>radius+sweep or projected<=0.:return {}
	var contact:=sqrt(maxf(0.,radius*radius-miss*miss))
	var impact:=core if miss>radius else from+ray*maxf(0.,projected-contact)
	return {"position":impact,"distance":maxf(.01,from.distance_to(core)-radius),
		"rank":maxf(.01,projected-contact)+miss*(.8 if ranged else 1.65)}


var plans:Dictionary={}

func reaches(from:Vector3,to:Vector3,walker)->bool:
	var host=walker.host
	var root=host.detail_root
	if not is_instance_valid(root):return false
	var start:=Vector2(from.x,from.z)
	var end:=Vector2(to.x,to.z)
	var tile:Vector2i=walker.current_tile()
	var previous:=start
	var crossing:=Vector2i(99,99)
	var offset:=Vector2.ZERO
	var nature
	var roads:Node=root.get_node_or_null("DetailRoads")
	var rocks:Node=root.get_node_or_null("ResourceGrounds")
	if "mythic_world" in host and camp_blocks(host.mythic_world,from,to):return false
	var n:=maxi(2,ceili(start.distance_to(end)/STEP))
	for i in range(1,n):
		var pos:=from.lerp(to,float(i)/float(n))
		var at:=Vector2(pos.x,pos.z)
		var d:=Vector2i(((at+TILE*.5)/TILE).floor())
		if d!=crossing:
			crossing=d
			offset=Vector2(d)*TILE
			nature=root
			if d!=Vector2i.ZERO:
				var around:Node=root.get_node_or_null("NeighborTiles")
				var other:Node=around.tile_at(tile+d) if around!=null else null
				if other==null:return false
				nature=other.get_node_or_null("Nature")
			var site:Variant=Districts.at_city(host.game.get("cities",[]),tile+d)
			if site!=null and not hidden_town(host.game,site,d==Vector2i.ZERO):
				if built_cover(host,site,from,to,offset,nature):return false
		var point:=at-offset
		var relative:=pos.y-float(host.detail_rendered_height(at.x,at.y))
		if relative<=.06:return false
		if relative<10. and nature!=null and nature.has_method("trunk_blocks") and nature.trunk_blocks(previous-offset,point):return false
		if d==Vector2i.ZERO:
			if relative<3. and rocks!=null and rocks.solid(previous,at):return false
			if relative<2. and roads!=null and roads.blocks_port_wall(at):return false
		previous=at
	return true

## Unlike walker collision this must not reject the target's own body.
static func camp_blocks(world,from:Vector3,to:Vector3)->bool:
	return not camp_contact(world,from,to,true).is_empty()

# A wall takes its own hit, never the damage meant for somebody behind it.
static func camp_contact(world,from:Vector3,to:Vector3,any_hit:=false)->Dictionary:
	if not is_instance_valid(world) or not "detail_tiles" in world:return {}
	var best:={}
	var dist:=INF
	for record:Dictionary in world.detail_tiles:
		var parent:Node3D=record.node.get_ref()
		if not alive(parent):continue
		for key:String in record.items:
			if not key.begins_with("lair:"):continue
			var model:Node3D=record.items[key]
			if not alive(model):continue
			var kind:=str(model.get_meta("camp_kind",str(model.name).trim_prefix("Lair_")))
			if kind not in ["orc","goblin"]:continue
			for house:Node3D in model.get_children():
				var role:String=world.FolkCamp.role_of(house)
				if not world.FolkCamp.DURABILITY.has(role) or house.has_meta("ruined") or not house.visible:continue
				var box:AABB=world.FolkCamp.bounds(house,kind,role)
				var local:Variant=box.intersects_segment(house.to_local(from),house.to_local(to))
				if local==null:continue
				if any_hit:return {"blocked":true}
				var hit:=house.to_global(local)
				var d:=hit.distance_to(from)
				if d>=dist:continue
				dist=d
				best={"position":hit,"distance":d,"site":int(key.get_slice(":",1)),
					"house":house,"role":role,"plot":str(house.get_meta("plot_id","plot:%d"%house.get_index()))}
	return best

static func alive(model:Node3D)->bool:
	return is_instance_valid(model) and model.is_inside_tree() and model.is_visible_in_tree() and not model.is_queued_for_deletion()

## The walker's authored collision segments already have door gaps. Bake the
## same transforms once per design, instead of serialising each house at
## every metre of an arrow's flight. This cache belongs to one active view.
func plan(root:Node,b:Dictionary,age:int)->Array:
	var design:Dictionary=b.get("houseDesignV354",{})
	var key:=hash([age,b.type,b.get("woodFortTierV1757"),b.get("houseUpgradeLevelV218"),b.get("shellScale"),b.get("shoreAngle"),b.get("buildingRotationV228"),b.get("wallAngleV175"),design])
	if plans.has(key):return plans[key]
	if plans.size()>=256:plans.clear()
	var edges:=[]
	plans[key]=edges
	var id:String=root.building_design_id(b.type,age,design,int(b.get("woodFortTierV1757",1)))
	if not Collision.FITS.data.has(id):return edges
	var fit:Dictionary=Collision.FITS.data[id]
	var shape:=Vector2(float(fit.scale[0]),float(fit.scale[2]))
	var shift:=Vector2(float(fit.offset[0]),float(fit.offset[2]))
	var scale:=Vector2.ONE
	if b.type=="house" and int(b.get("houseUpgradeLevelV218",0))>=1 and not design.has("lotOrigin"):scale=Vector2(1.12,1.10)
	if id=="house" and b.get("shellScale") is Array and b.shellScale.size()==3:
		scale=Vector2(absf(float(b.shellScale[0])),absf(float(b.shellScale[2])))
	var yaw:=float(b.get("buildingRotationV228",b.get("wallAngleV175",b.get("shoreAngle",0.))))
	if b.has("shoreAngle"):yaw+=Period.coast_yaw(design if design.get("id","")==id else Period.get_plan(id))
	for wall:Array in Collision.resolved_walls(id,design):
		var a:=((Vector2(wall[0],wall[1])*shape+shift)*scale).rotated(-yaw)
		var z:=((Vector2(wall[2],wall[3])*shape+shift)*scale).rotated(-yaw)
		var radius:=float(wall[4])*minf(shape.x,shape.y)+.07
		edges.append([a,z,radius*radius])
	return edges

static func open_gate(root:Node,at:Vector2)->bool:
	var base:Node=root.building_root if "building_root" in root and is_instance_valid(root.building_root) else root
	var watch=base.get_node_or_null("GateWatch")
	if watch==null:return false
	for gate:Dictionary in watch.gates:
		if Vector2(gate.at).distance_squared_to(at)<.1 and is_instance_valid(gate.leaves):return float(gate.leaves.share)>.65
	return false

func built_cover(host,site:Dictionary,from:Vector3,to:Vector3,offset:Vector2,nature:Node)->bool:
	var root:Node=host.detail_root
	var age:=Period.campaign_age(host.game,int(site.team))
	var start:=Vector2(from.x,from.z)-offset
	var end:=Vector2(to.x,to.z)-offset
	for b:Dictionary in site.get("economy",{}).get("buildings",[]):
		var type:=str(b.get("type",""))
		if b.get("virtual",false) or float(b.get("hp",0))<=0. or type in ["bridge","field","pasture","road"]:continue
		var center:=Vector2(b.x,b.z)
		var near:=Geometry2D.get_closest_point_to_segment(center,start,end)
		var gap2:=center.distance_squared_to(near)
		if gap2>45.*45. and type not in Fort.WALLS:continue
		var bounds:Variant=Navigation.clearance(b)
		if bounds==null:continue
		var size:=Vector2(bounds.rx,bounds.rz)
		var reach:=maxf(size.x,size.y)*1.6+2.
		if type in Fort.WALLS:reach=maxf(reach,Fort.span(b)*.5+2.)
		if gap2>reach*reach and type!="house":continue
		var feet:=float(host.detail_rendered_height(near.x+offset.x,near.y+offset.y))
		var a:=from-Vector3(center.x+offset.x,feet,center.y+offset.y)
		var z:=to-Vector3(center.x+offset.x,feet,center.y+offset.y)
		if type in Fort.TYPES:
			var yaw:=Fort.angle(b)
			var height:=Fort.blocking_height(b,age)
			var half:=Vector3(size.x,0.,size.y)
			if type in Fort.WALLS:half=Vector3(Fort.span(b)*.5,0.,Fort.depth(b)*.5)
			if type in Fort.GATES:half=Vector3(Fort.span(b)*.5,0.,1.4)
			var block:=AABB(-half,half*2.+Vector3.UP*height)
			var local_a:=a.rotated(Vector3.UP,-yaw)
			var local_z:=z.rotated(Vector3.UP,-yaw)
			var point:Variant=block.intersects_segment(local_a,local_z)
			if point==null:continue
			if type not in Fort.GATES or absf(point.x)>=1.15 or point.y>=2.5 or nature==null or not open_gate(nature,center):return true
			# Oblique shots must also clear the far jamb and lintel.
			var other:Variant=block.intersects_segment(local_z,local_a)
			if other!=null and (absf(other.x)>=1.15 or other.y>=2.5):return true
		elif type=="dock":
			var count:=maxi(1,ceili(start.distance_to(end)/STEP))
			for i in range(1,count):
				if Collision.quay_solid(b,start.lerp(end,float(i)/count),age):return true
		else:
			if minf(a.y,z.y)>6.:continue
			var edges:=plan(root,b,age)
			if edges.is_empty():
				var min_pt:=Vector3(-size.x*.82,0.,-size.y*.82)
				if AABB(min_pt,Vector3(size.x*1.64,6.,size.y*1.64)).intersects_segment(a,z)!=null:return true
				continue
			for edge:Array in edges:
				var pair:=Geometry2D.get_closest_points_between_segments(start-center,end-center,edge[0],edge[1])
				if pair[0].distance_squared_to(pair[1])<float(edge[2]):return true
	return false
