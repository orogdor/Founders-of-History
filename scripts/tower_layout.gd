extends RefCounted
## Local tower coordinates: +Z is the public door. A doorway belongs to an
## exposed curtain endpoint. This plan has no mesh or renderer dependencies.
const Front=preload("res://scripts/fortress_frontage.gd")
const Profile=Front.Profile
const HEADROOM=2.18

static func contact(tower:Dictionary,wall:Dictionary,interval:Vector2,level:float)->Dictionary:
	if interval.y-interval.x<.6 or not Front.linked(tower,wall):return {}
	var point:=Front.landing(tower,wall,interval)
	var local:=Profile.local_point(point,tower)
	if maxf(absf(local.x),absf(local.y))>Profile.tower_radius(tower)+.58:return {}
	var target:=Profile.world_point(Vector2((interval.x+interval.y)*.5,0),wall)
	return {"contact":local,"target":point.move_toward(target,1.15),"y":level,
		"wall_type":wall.type,"finish":posmod(int(wall.get("fortificationFinish",0)),3)}

static func for_battle(tower:Dictionary,buildings:Array,age:int)->Dictionary:
	if tower.type not in Profile.TOWERS or not Profile.uses_model(tower):return {}
	var links:Array=[]
	for i in buildings.size():
		var wall:Dictionary=buildings[i]
		if wall.type not in Profile.WALLS or not Front.standing(wall) or not Profile.uses_model(wall):continue
		if not Front.linked(tower,wall):continue
		var level:=Profile.floor_height(wall,age)+float(wall.get("baseY",0))-float(tower.get("baseY",0))
		for span:Vector2 in Front.Walls.visible_spans(wall,buildings):
			var link:=contact(tower,wall,span,level)
			if not link.is_empty():
				link.index=i
				links.append(link)
	return {} if links.is_empty() else plan(tower,links,age)

static func plan(tower:Dictionary,links:Array,age:int)->Dictionary:
	var r:=Profile.tower_radius(tower)
	var wood:bool=tower.type=="watchtower"
	var cut:=0. if wood or r<3. else r*.31
	var ring:=PackedVector2Array()
	for i in 4:
		ring.append(Vector2(-r+cut,r).rotated(-PI*.5*i))
		if cut>0.:ring.append(Vector2(r-cut,r).rotated(-PI*.5*i))
	var walls:Array=[]
	for i in ring.size():
		var a:=ring[i]
		var b:=ring[(i+1)%ring.size()]
		var t:=a.direction_to(b)
		walls.append({"origin":(a+b)*.5,"t":t,"n":t.orthogonal()*-1.,"width":a.distance_to(b),"openings":[]})
	var doors:Array=[]
	var middle:=INF
	var top:=Profile.floor_height(tower,age)
	for link:Dictionary in links:
		var p:Vector2=link.contact
		var distance:=INF
		var face:Dictionary={}
		var offset:=0.
		for w:Dictionary in walls:
			var margin:=minf(.86,w.width*.5)
			var dx:=clampf((p-w.origin).dot(w.t),margin-w.width*.5,w.width*.5-margin)
			var d:=p.distance_squared_to(w.origin+w.t*dx)
			if d<distance:
				distance=d
				face=w
				offset=dx
		var center:Vector2=face.origin+face.t*offset
		var h:float=link.y
		var door:={"center":center,"n":face.n,"height":h,"x":offset,"half":minf(.71,face.width*.39),"link":link}
		# Two pieces of a curved wall may report the same contact.
		if doors.any(func(other):return other.center.distance_to(center)<1.32):continue
		face.openings.append(door)
		doors.append(door)
		middle=minf(middle,h)
		top=maxf(top,h+HEADROOM)
	middle=maxf(1.8,middle)
	top=maxf(top,middle+HEADROOM)
	walls[0].openings.append({"center":Vector2(0,r),"height":0.,"half":.69 if r>=2. else .52,"n":Vector2.DOWN,"x":0.})
	var half:=minf(r*.58,r-.95)
	var width:=minf(1.09,r*.385)
	var rear:=-r*.545
	for door:Dictionary in doors:
		var run:=minf(r*.55,.85+absf(door.height-middle)*1.24)
		door.inside=door.center-door.n*run
	# Keep the stairwell clear of the passage to the curtain. At a
	# corner, switch to a free flank if a wall enters from behind.
	var rotation:=0.
	var clearance:=-INF
	for angle:float in [0.,PI*.5,-PI*.5]:
		var space:=INF
		for door:Dictionary in doors:
			var a:Vector2=door.center.rotated(-angle)
			var b:Vector2=door.inside.rotated(-angle)
			for i in 6:
				var point:=a.lerp(b,i*.2)
				var delta:=point-Vector2(clampf(point.x,-half,half),rear)
				space=minf(space,delta.length())
		if space>clearance:
			rotation=angle
			clearance=space
		if space>width*.5+.52:break
	# Only infer an unassigned finish. A player's explicit selection wins.
	var votes:=[0,0,0]
	var reinforced:=false
	for door:Dictionary in doors:
		var link:Dictionary=door.link
		if (link.get("wall_type")=="palisade")==wood:votes[link.get("finish",0)]+=1
		if link.get("wall_type")=="reinforced_wall":reinforced=true
	var finish:=posmod(int(tower.get("fortificationFinish",votes.find(votes.max()))),3)
	var plan_data:={"reinforced":reinforced,"rotation":rotation,"dx":half+minf(.42,r-half-.53),"walls":walls,"doors":doors,"r":r,"wood":wood,"mid":middle,"top":top,"cut":cut,
		"half":half,"rear":rear,"width":width,"era":Profile.era(tower,age),"finish":finish}
	return plan_data

static func stair_point(p:Dictionary,tower:Dictionary,x:float,z:float)->Vector2:
	return Profile.world_point(Vector2(x,z).rotated(p.rotation),tower)

static func waypoint(index:int,spot:Vector2,height:float)->Dictionary:
	return {"index":index,"x":spot.x,"z":spot.y,"height":height,"towerPassage":true}

# Only numeric coordinates go into the saved battle. Descend once at the
# start of a patrol. Changing curtains en route stays on the middle floor.
static func patrol(p:Dictionary,tower:Dictionary,index:int)->Dictionary:
	var stairs:Array=[]
	for at:Array in [[p.dx,.13,p.top],[p.dx,p.rear,p.top],[p.half,p.rear,p.top],
		[-p.half,p.rear,p.mid],[-p.dx,p.rear,p.mid],[-p.dx,.13,p.mid]]:
		stairs.append(waypoint(index,stair_point(p,tower,at[0],at[1]),at[2]))
	stairs.append(waypoint(index,Vector2(tower.x,tower.z),p.mid))
	var doors:={}
	for d:Dictionary in p.doors:
		var path:=[waypoint(index,Profile.world_point(d.inside,tower),p.mid),
			waypoint(index,Profile.world_point(d.center,tower),d.height)]
		if d.center.distance_to(d.link.contact)>.02:
			path.append(waypoint(index,Profile.world_point(d.link.contact,tower),d.height))
		doors[str(d.link.index)]=path
	return {"stairs":stairs,"doors":doors}
