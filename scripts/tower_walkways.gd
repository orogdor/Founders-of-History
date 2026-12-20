extends RefCounted

const Fort=preload("res://scripts/fortress_frontage.gd")
const Profile=Fort.Profile
const Joints=preload("res://scripts/curtain_joints.gd")
const Layout=preload("res://scripts/tower_layout.gd")
const Storeys=preload("res://scripts/tower_storeys.gd")
var spans:Dictionary={}
var patrol_spans:Array[Dictionary]=[]
var transfers:Dictionary={}
var tower_decks:Dictionary={}
var piers:Dictionary={}
var solid_walls:Dictionary={}
var rendered_walls:Dictionary={}

func insert(grid:Dictionary,box:Rect2,item:Dictionary)->void:
	for x in range(floori(box.position.x/12.),floori(box.end.x/12.)+1):
		for z in range(floori(box.position.y/12.),floori(box.end.y/12.)+1):
			var cell:=Vector2i(x,z)
			if not grid.has(cell):grid[cell]=[]
			grid[cell].append(item)

func bucket(p:Vector2)->Vector2i:return Vector2i((p/12.).floor())

func rebuild(buildings:Array,models:Dictionary,age:int,ground:=Callable())->void:
	spans.clear();transfers.clear();tower_decks.clear();piers.clear()
	patrol_spans.clear()
	solid_walls.clear();rendered_walls.clear()
	var towers:Array=[]
	var links:Dictionary={}
	for i:int in models:
		var b:Dictionary=buildings[i]
		var model:Node3D=models[i]
		# Detail resync may keep the same node when a neighbour is demolished.
		for child in model.get_children():
			if child.has_meta("standalone_tower"):
				child.show()
				child.remove_meta("standalone_tower")
			elif child.has_meta("rampart_part") or child.name=="TowerStoreys":child.free()
		if model.has_meta("tower_storeys"):model.remove_meta("tower_storeys")
		if b.has("seaFooting"):shore_foundation(model,b,age)
		if b.type in Profile.TOWERS:
			towers.append(i)
			links[i]=[]
	var cuts:=Joints.solve(buildings,models,age)
	for i:int in models:
		var b:Dictionary=buildings[i]
		if b.type not in Profile.WALLS+Profile.GATES:continue
		var height:float=models[i].position.y+Profile.floor_height(b,age)
		var half:=Profile.span(b)*.5
		var intervals:Array=cuts[i] if cuts.has(i) else [{"range":Vector2(-half,half),"start":Vector3(-half,0,height),"end":Vector3(half,0,height)}]
		for run:Dictionary in intervals:
			var interval:Vector2=run.range
			var a:=Profile.world_point(Vector2(run.start.x,0),b)
			var end:=Profile.world_point(Vector2(run.end.x,0),b)
			if b.type in Profile.WALLS:
				rendered_walls[Vector2(b.x,b.z)]=true
				var half_depth:=Profile.depth(b)+.20
				var margin:=half_depth*(1.+maxf(absf(run.start.y),absf(run.end.y)))+.25
				insert(solid_walls,Rect2(a,Vector2.ZERO).expand(end).grow(margin),{"wall":b,"run":run,"depth":half_depth})
			if not Fort.walkable(b) or interval.y-interval.x<.6:continue
			var deck:={"a":a,"b":end,"height":height,"wall":b,"run":run}
			connect_levels(models[i],deck,age)
			insert(spans,Rect2(a,Vector2.ZERO).expand(end).grow(2.),deck)
			patrol_spans.append(deck)
			if b.get("wallStair",false) and b.type in Profile.WALLS:
				var flight:=Fort.stair(b)
				var local_top:=Profile.local_point(flight.top,b)
				if local_top.x<=interval.y and -local_top.x>=interval.x:
					street_steps(models[i],b,flight,Joints.height(run,local_top),age,ground)
			for j:int in towers:
				var tower:Dictionary=buildings[j]
				var link:=Layout.contact(tower,b,interval,height-models[j].position.y)
				if not link.is_empty():links[j].append(link)
	for j:int in towers:
		var tower:Dictionary=buildings[j]
		var model:Node3D=models[j]
		var world:=Vector2(tower.x,tower.z)
		var base:=model.position.y
		var deck:=base+Profile.floor_height(tower,age)
		var room:=Rect2(world,Vector2.ZERO).grow(7.)
		if not links[j].is_empty():
			var plan:=Layout.plan(tower,links[j],age)
			model.set_meta("tower_storeys",true)
			for child in model.get_children():
				if child is MeshInstance3D and child.name!="CoastalFoundation" and child.visible:
					child.set_meta("standalone_tower",true)
					child.hide()
			Storeys.build(model,plan)
			Storeys.bridge(model,plan)
			insert(tower_decks,room,{"tower":tower,"height":base,"room":plan})
			register_storeys(model,tower,plan,base)
		elif tower.type=="watchtower" and tower.has("seaFooting"):
			insert(tower_decks,room,{"tower":tower,"height":base,"radius":Profile.tower_radius(tower)})
			insert(tower_decks,room,{"tower":tower,"height":deck,"radius":Profile.timber_tower_layout(Profile.small_tower(tower)).rim.x})
		elif tower.type=="stonetower":
			var front:=Vector2.DOWN.rotated(-Profile.angle(tower))
			var foot:=world+front*(Fort.doorway_depth(tower)+.60)
			var top:=world+front*Profile.tower_radius(tower)*.36
			insert(tower_decks,room,{"at":world,"tower":tower,"height":deck})
			add_transfer(model,foot,base,top,deck,"torni","to the street")

func register_storeys(model:Node3D,tower:Dictionary,p:Dictionary,base:float)->void:
	var middle:float=base+p.mid
	var top:float=base+p.top
	var half:float=p.half
	var back:float=p.rear
	var dx:float=p.dx
	var entry:=Profile.world_point(Vector2(0,p.r+.60),tower)
	var left:=Layout.stair_point(p,tower,-dx,back)
	var right:=Layout.stair_point(p,tower,dx,back)
	var low:=Layout.stair_point(p,tower,-half,back)
	var high:=Layout.stair_point(p,tower,half,back)
	var corner:=Layout.stair_point(p,tower,-dx,.13)
	var vestibule:=Profile.world_point(Vector2(0,p.r-.61),tower)
	var turn:=PackedVector3Array([Storeys.vector(vestibule,base+.045),Storeys.vector(Vector2(tower.x,tower.z),base+.045),Storeys.vector(corner,base+.045),
		Storeys.vector(left,base+.045),Storeys.vector(low,base+.045),Storeys.vector(high,middle+.045)])
	add_transfer(model,entry,base,right,middle,"torni","to the street",turn)
	# If the player walks through the ground-floor door manually, the foot
	# of the staircase is usable too. Descending still leads to the street.
	add_transfer(model,left,base,right,middle,"torni","",turn.slice(4))
	add_transfer(model,left,middle,right,top,"upstairs","downstairs",PackedVector3Array([
		Storeys.vector(low,middle+.045),Storeys.vector(high,top+.045)]))
	for door:Dictionary in p.doors:
		var sill:=Profile.world_point(door.center,tower)
		var lip:=Profile.world_point(door.link.contact,tower)
		var inside:=Profile.world_point(door.inside,tower)
		var level:float=base+door.height
		var path:=PackedVector3Array([Storeys.vector(sill,level+.045)])
		if sill.distance_to(lip)>.02:path.append(Storeys.vector(lip,level+.045))
		add_transfer(model,inside,middle,door.link.target,level,"vallile","torni",path)

func blocks_tower(point:Vector2,y:float)->bool:
	for item:Dictionary in tower_decks.get(bucket(point),[]):
		if item.has("room") and Storeys.blocks(item.room,Profile.local_point(point,item.tower),y-item.height):return true
	return false

func connect_levels(model:Node3D,deck:Dictionary,age:int)->void:
	# Earlier spans are already indexed. Each joint is visited only once.
	for p:Vector2 in [deck.a,deck.b]:
		for near:Dictionary in spans.get(bucket(p),[]):
			if near.wall.get("team")!=deck.wall.get("team"):continue
			var rise:=absf(deck.height-near.height)
			if not Profile.level_steps(deck.wall,near.wall,rise):continue
			var q:Vector2=near.a if p.distance_to(near.a)<p.distance_to(near.b) else near.b
			if p.distance_to(q)>1.2:continue
			var lower:Dictionary=deck if deck.height<near.height else near
			var upper:Dictionary=near if deck.height<near.height else deck
			var edge:Vector2=p if deck.height<near.height else q
			var lip:Vector2=q if deck.height<near.height else p
			var start:=edge.move_toward((lower.a+lower.b)*.5,rise*1.35+.75)
			var finish:=lip.move_toward((upper.a+upper.b)*.5,1.5)
			var crest:=Vector3(lip.x,upper.height+.045,lip.y)
			make_steps(model,Vector3(start.x,lower.height+.045,start.y),crest,Vector3(finish.x,upper.height+.045,finish.y),age)
			add_transfer(model,start,lower.height,finish,upper.height,"vallile","vallile",PackedVector3Array([crest]))

func shore_foundation(model:Node3D,b:Dictionary,age:int)->void:
	const Art=preload("res://scripts/fortification_models.gd")
	var mesh:=Art.MeshBuilder.new()
	var tower:bool=b.type in Profile.TOWERS
	var timber:bool=b.type in ["palisade","watchtower"]
	var depth:=Profile.tower_radius(b) if tower else Profile.depth(b)
	var width:=depth*2. if tower else Profile.span(b)
	var height:=model.position.y+2.35
	if timber:
		var n:=maxi(2,ceili(width/1.5))
		for sign_z:float in [-1.,1.]:
			var z:=sign_z*(depth-.23)
			mesh.box(Art.WOOD,Vector3(0,-.21,z),Vector3(width,.32,.28))
			for j in n+1:
				var x:=lerpf(-width*.5+.2,width*.5-.2,float(j)/n)
				mesh.bar(Art.WOOD,Vector3(x,-height,z),Vector3(x,0,z),.19,8)
		mesh.box(Art.WOOD,Vector3(0,-.08,0),Vector3(width,.16,depth*2.))
	else:
		mesh.box(Art.STONE,Vector3(0,-height*.5,0),Vector3(width,height,depth*2.))
		mesh.box(Art.CAP,Vector3(0,-.12,0),Vector3(width+.18,.24,depth*2.+.18))
	if tower and b.has("landEntry"):
		var center:=Vector2(b.x,b.z)
		var entry:=Vector2(b.landEntry.x,b.landEntry.z)
		var door:=Profile.world_point(Vector2(0,depth+.45),b)
		var y:=model.position.y
		var end_y:=float(b.pierY)
		insert(piers,Rect2(center,Vector2.ZERO).expand(door).grow(1.),{"a":center,"b":door,"start":y,"end":y,"length":center.distance_to(door)})
		insert(piers,Rect2(door,Vector2.ZERO).expand(entry).grow(1.),{"a":door,"b":entry,"start":y,"end":end_y,"length":door.distance_to(entry)})
		var start:=Vector3(0.,0.,depth+.45)
		var end:=model.transform.affine_inverse()*Vector3(entry.x,end_y,entry.y)
		var direction:=Vector2(end.x-start.x,end.z-start.z)
		var count:=maxi(1,ceili(direction.length()/.34))
		mesh.box(Art.WOOD,Vector3(0,-.08,depth+.22),Vector3(1.95,.16,1.45))
		for i in count:
			var at:=start.lerp(end,(i+.5)/count)
			mesh.box(Art.WOOD,at-Vector3.UP*.075,Vector3(direction.length()/count-.01,.15,1.8),-direction.angle())
		for hand:float in [-.79,.79]:
			var shift:=direction.normalized().orthogonal()*hand
			var offset:=Vector3(shift.x,-.17,shift.y)
			mesh.bar(Art.WOOD,start+offset,end+offset,.12)
			for i in range(0,count,5):
				var at:=start.lerp(end,float(i)/count)+offset
				mesh.bar(Art.WOOD,Vector3(at.x,-height,at.z),at+Vector3.UP*.46,.105)
	var base:=MeshInstance3D.new()
	base.mesh=mesh.finish(Art.palette(age,0))
	base.set_meta("rampart_part",true)
	base.name="CoastalFoundation"
	model.add_child(base)

func street_steps(model:Node3D,b:Dictionary,flight:Dictionary,deck:float,age:int,ground:Callable)->void:
	var foot:Vector2=flight.foot
	var top:Vector2=flight.top
	var y:=float(ground.call(foot.x,foot.y)) if ground.is_valid() else model.position.y
	# New curtains have a clear city-facing deck, including the high stockade.
	var lip:=0. if model.has_meta("period_wall") or (b.type=="palisade" and Profile.depth(b)<2.) else 1.24
	var start:=Vector3(foot.x,y+.045,foot.y)
	var turn:=Vector3(flight.turn.x,deck+lip+.045,flight.turn.y)
	var landing:=Vector3(top.x,deck+.045,top.y)
	var over:=turn.lerp(landing,.6)
	over.y=turn.y
	var route:=PackedVector3Array([turn,over])
	make_steps(model,start,turn,landing,age,true,over)
	add_transfer(model,foot,y,top,deck,"vallile","to the street",route)

func add_transfer(model:Node3D,a:Vector2,ay:float,b:Vector2,by:float,outward:String,inward:String,middle:=PackedVector3Array())->void:
	var start:=Vector3(a.x,ay+.045,a.y)
	var finish:=Vector3(b.x,by+.045,b.y)
	for reverse in [false,true]:
		if reverse and inward.is_empty():continue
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
		if absf(at.y)<span.depth and at.x>Joints.station(span.run.start,at.y)-.18 and at.x<Joints.station(span.run.end,at.y)+.18:return true
	return false

func support(p:Vector2,y:float)->Variant:
	var best:Variant=null
	for pier:Dictionary in piers.get(bucket(p),[]):
		var spot:=Geometry2D.get_closest_point_to_segment(p,pier.a,pier.b)
		if p.distance_to(spot)>.82:continue
		var h:=lerpf(pier.start,pier.end,pier.a.distance_to(spot)/pier.length)
		if absf(y-h)<.75:best=h
	for span:Dictionary in spans.get(bucket(p),[]):
		var at:=Profile.local_point(p,span.wall)
		if absf(at.y)>.78:continue
		if at.x<Joints.station(span.run.start,at.y)-.1 or at.x>Joints.station(span.run.end,at.y)+.1:continue
		var h:=Joints.height(span.run,at)
		if absf(y-h)<=1.05 and (best==null or absf(y-h)<absf(y-float(best))):best=h
	for deck:Dictionary in tower_decks.get(bucket(p),[]):
		if deck.has("room"):
			var local_height:Variant=Storeys.floor_at(deck.room,Profile.local_point(p,deck.tower),y-deck.height)
			if local_height!=null:return deck.height+float(local_height)
			continue
		if absf(y-deck.height)>=.4:continue
		var point:=Profile.local_point(p,deck.tower).abs()
		if deck.has("radius"):
			if maxf(point.x,point.y)<deck.radius:return deck.height
		elif point.length()<Profile.tower_radius(deck.tower)*.88:return deck.height
	return best

# Batch the short wooden flights into one mesh per junction. The crest
# clears the parapet and the endpoints are on the two actual deck surfaces.
func make_steps(model:Node3D,start:Vector3,crest:Vector3,end:Vector3,age:int,street:=false,over:=Vector3.ZERO)->void:
	var art=preload("res://scripts/fortification_models.gd")
	var mesh:=preload("res://scripts/fortification_models.gd").MeshBuilder.new()
	var inverse:=model.transform.affine_inverse()
	var flights:=[[start,crest],[crest,over],[over,end]] if street else [[start,crest],[crest,end]]
	if street:
		var turn:=inverse*crest
		mesh.box(art.WOOD,turn-Vector3.UP*.13,Vector3(1.12,.21,1.13))
	for flight:Array in flights:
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
			if street and flight[0]==start:
				for distance:float in [.32,.66,1.]:
					var anchor:=a.lerp(b,distance)+shift
					mesh.bar(art.WOOD,Vector3(anchor.x,a.y-.32,anchor.z),anchor+Vector3.UP*.18,.085)
				var brace:=a.lerp(b,.66)+shift
				mesh.bar(art.WOOD,Vector3(brace.x,a.y-.12,brace.z),b+shift,.075)
				if normal.y>0.:
					mesh.bar(art.WOOD,a+shift+Vector3.UP*1.1,b+shift+Vector3.UP*1.1,.065)
					for distance:float in [0.,.32,.66,1.]:
						var anchor:=a.lerp(b,distance)+shift
						mesh.bar(art.WOOD,anchor,anchor+Vector3.UP*1.14,.065)
	var stairs:=MeshInstance3D.new()
	stairs.set_meta("rampart_part",true)
	stairs.name="VallikaiguTrepp"
	stairs.mesh=mesh.finish(art.palette(age,0))
	model.add_child(stairs)
