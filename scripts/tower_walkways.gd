extends RefCounted

const Fort=preload("res://scripts/fortress_frontage.gd")
const Profile=Fort.Profile
var spans:Dictionary={}
var patrol_spans:Array[Dictionary]=[]
var transfers:Dictionary={}
var stone_decks:Dictionary={}
var solid_walls:Dictionary={}
var rendered_walls:Dictionary={}

func insert(grid:Dictionary,box:Rect2,item:Dictionary)->void:
	for x in range(floori(box.position.x/12.),floori(box.end.x/12.)+1):
		for z in range(floori(box.position.y/12.),floori(box.end.y/12.)+1):
			var cell:=Vector2i(x,z)
			if not grid.has(cell):grid[cell]=[]
			grid[cell].append(item)

func bucket(p:Vector2)->Vector2i:return Vector2i((p/12.).floor())

func rebuild(buildings:Array,models:Dictionary,age:int)->void:
	spans.clear();transfers.clear();stone_decks.clear()
	patrol_spans.clear()
	solid_walls.clear();rendered_walls.clear()
	var towers:Array=[]
	for i:int in models:
		var b:Dictionary=buildings[i]
		if b.type in Profile.TOWERS:
			towers.append(i)
			if b.type=="stonetower":
				var world:=Vector2(b.x,b.z)
				var y:float=models[i].position.y
				var deck:float=y+Profile.floor_height(b,age)
				var front:=Vector2.DOWN.rotated(-Profile.angle(b))
				var foot:=world+front*(Fort.doorway_depth(b)+.60)
				var top:=world+front*Profile.tower_radius(b)*.36
				insert(stone_decks,Rect2(world,Vector2.ZERO).grow(6.),{"at":world,"tower":b,"height":deck})
				add_transfer(models[i],foot,y,top,deck,"torni","to the street")
	for i:int in models:
		var b:Dictionary=buildings[i]
		if b.type not in Profile.WALLS+Profile.GATES:continue
		var intervals:=Fort.Walls.visible_spans(b,buildings) if b.type in Profile.WALLS else [Vector2(-Profile.span(b)*.5,Profile.span(b)*.5)]
		if b.type in Profile.WALLS:
			rendered_walls[Vector2(b.x,b.z)]=true
			for interval:Vector2 in intervals:
				var a:=Profile.world_point(Vector2(interval.x,0),b)
				var end:=Profile.world_point(Vector2(interval.y,0),b)
				var half_depth:=Profile.depth(b)+.20
				insert(solid_walls,Rect2(a,Vector2.ZERO).expand(end).grow(half_depth+.25),{"wall":b,"range":interval,"depth":half_depth})
		if not Fort.walkable(b):continue
		var height:float=models[i].position.y+Profile.floor_height(b,age)
		for interval:Vector2 in intervals:
			if interval.y-interval.x<.6:continue
			var a:=Profile.world_point(Vector2(interval.x,0),b)
			var end:=Profile.world_point(Vector2(interval.y,0),b)
			var deck:={"a":a,"b":end,"height":height,"wall":b}
			insert(spans,Rect2(a,Vector2.ZERO).expand(end).grow(2.),deck)
			patrol_spans.append(deck)
			for j:int in towers:
				var tower:Dictionary=buildings[j]
				if not Fort.linked(tower,b):continue
				var center:=Vector2(tower.x,tower.z)
				var contact:=Fort.landing(tower,b,interval)
				if Profile.local_point(contact,tower).abs().length()>Profile.tower_radius(tower)*1.5+.7:continue
				var direction:=center.direction_to(contact)
				var radius:=Profile.tower_radius(tower)
				var start:=center+direction*radius*.58
				var target:=contact.move_toward((a+end)*.5,2.1)
				var tower_y:float=models[j].position.y+Profile.floor_height(tower,age)
				var lip:=start.lerp(target,.42)
				var crest:=Vector3(lip.x,maxf(tower_y,height)+.80,lip.y)
				var first:=Vector3(start.x,tower_y+.045,start.y)
				var last:=Vector3(target.x,height+.045,target.y)
				make_steps(models[j],first,crest,last,age)
				add_transfer(models[j],start,tower_y,target,height,"vallile","torni",PackedVector3Array([crest]))

func add_transfer(model:Node3D,a:Vector2,ay:float,b:Vector2,by:float,outward:String,inward:String,middle:=PackedVector3Array())->void:
	var start:=Vector3(a.x,ay+.045,a.y)
	var finish:=Vector3(b.x,by+.045,b.y)
	for reverse in [false,true]:
		var entry:=finish if reverse else start
		var exit_point:=start if reverse else finish
		var key:=Vector2(entry.x,entry.z)
		var route:=middle.duplicate()
		if reverse:route.reverse()
		route.append(exit_point)
		insert(transfers,Rect2(key,Vector2.ZERO).grow(1.35),{"at":entry,"route":route,"end":exit_point,"model":model,"label":inward if reverse else outward})

func nearby(pos:Vector3)->Dictionary:
	var best:Dictionary={}
	var distance:=1.35
	for entry:Dictionary in transfers.get(bucket(Vector2(pos.x,pos.z)),[]):
		var d:=pos.distance_to(entry.at)
		if d<distance and absf(pos.y-entry.at.y)<.38:
			best=entry;distance=d
	return best

func blocks_ground(p:Vector2)->bool:
	for span:Dictionary in solid_walls.get(bucket(p),[]):
		var at:=Profile.local_point(p,span.wall)
		if absf(at.y)<span.depth and at.x>span.range.x-.18 and at.x<span.range.y+.18:return true
	return false

func support(p:Vector2,y:float)->Variant:
	var best:Variant=null
	for span:Dictionary in spans.get(bucket(p),[]):
		if absf(y-span.height)>1.05:continue
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,span.a,span.b))>.78:continue
		if best==null or absf(y-span.height)<absf(y-float(best)):best=span.height
	for deck:Dictionary in stone_decks.get(bucket(p),[]):
		if absf(y-deck.height)<.4 and Profile.local_point(p,deck.tower).abs().length()<Profile.tower_radius(deck.tower)*.88:return deck.height
	return best

# Batch the short wooden flights into one mesh per junction. The crest
# clears the parapet and the endpoints are on the two actual deck surfaces.
func make_steps(model:Node3D,start:Vector3,crest:Vector3,end:Vector3,age:int)->void:
	var art=preload("res://scripts/fortification_models.gd")
	var mesh:=preload("res://scripts/fortification_models.gd").MeshBuilder.new()
	var inverse:=model.transform.affine_inverse()
	for flight:Array in [[start,crest],[crest,end]]:
		var a:Vector3=inverse*flight[0]
		var b:Vector3=inverse*flight[1]
		var run:=Vector2(b.x-a.x,b.z-a.z)
		var count:=maxi(1,ceili(maxf(absf(b.y-a.y)/.24,run.length()/.36)))
		var yaw:=-run.angle()
		for n in count:
			var at:=a.lerp(b,(n+.5)/count)
			at.y-=.13
			mesh.box(art.WOOD,at,Vector3(run.length()/count+.025,.20,1.0),yaw)
		for hand:float in [-.48,.48]:
			var normal:=run.normalized().orthogonal()*hand
			var shift:=Vector3(normal.x,-.19,normal.y)
			mesh.bar(art.WOOD,a+shift,b+shift,.085)
	var stairs:=MeshInstance3D.new()
	stairs.name="VallikaiguTrepp"
	stairs.mesh=mesh.finish(art.palette(age,0))
	model.add_child(stairs)
