extends RefCounted
## Short-lived private finds. These are never public stock, a lease, or
## a resource node. The same record survives a change of scene or a reload.
const Kit=preload("res://scripts/player_kit.gd")
const Joinery=preload("res://scripts/harbor_kit.gd")
const LIMIT:=20
const LIFETIME:=900.
const REACH:=2.3
const TILE_SIZE:=Vector2(225.,195.)
const TRANSITION:=6.
var holder:Node3D
var stamp:=""

static func t(value:String)->String:
	return TranslationServer.translate(value,"player_hero")

static func point(drop:Dictionary)->Vector3:
	return Vector3(float(drop.x),float(drop.y),float(drop.z))

static func _offset(delta:Vector2i)->Vector3:
	return Vector3(delta.x*TILE_SIZE.x,0.,delta.y*TILE_SIZE.y)

# The walkable area extends past the nominal tile edge before a transition.
# Include sacks just beyond that area if the hero can reach them from it.
static func _visible(delta:Vector2i,at:Vector3)->bool:
	if delta==Vector2i.ZERO:return true
	if absi(delta.x)>1 or absi(delta.y)>1:return false
	return absf(at.x)<=TILE_SIZE.x*.5+TRANSITION+REACH and absf(at.z)<=TILE_SIZE.y*.5+TRANSITION+REACH

static func clean(p:Dictionary,now:float)->void:
	if not p.get("finds") is Array:
		p.finds=[]
		return
	if p.finds.size()>LIMIT:p.finds.resize(LIMIT)
	for i in range(p.finds.size()-1,-1,-1):
		var row:Variant=p.finds[i]
		if not row is Dictionary or not row.has_all(["id","count","wear","until","c","r","x","y","z"]) or not valid(row,now):
			p.finds.remove_at(i)

static func valid(row:Dictionary,now:float)->bool:
	var d:=Kit.item(str(row.id))
	if d.is_empty() or d.keepsake or int(row.count)<1 or int(row.count)>int(d.stack):return false
	if int(row.wear)<0 or int(row.wear)>100:return false
	return float(row.until)>now and point(row).is_finite()

static func leave(p:Dictionary,id:String,amount:int,wear:int,now:float)->bool:
	var loc:Dictionary=p.get("location",{})
	if not loc.has_all(["c","r","x","y","z"]):return false
	clean(p,now)
	if p.finds.size()>=LIMIT:return false
	var row:={"id":id,"count":amount,"wear":wear,"until":now+LIFETIME,
		"c":int(loc.c),"r":int(loc.r),"x":float(loc.x),"y":float(loc.y),"z":float(loc.z)}
	if not valid(row,now):return false
	p.finds.append(row)
	return true

static func overflow(id:String,count:int,p:Dictionary,now:float)->bool:
	return leave(p,id,count,100,now)

static func drop(p:Dictionary,uid:int,now:float)->String:
	var st:=Kit.stack(p,uid)
	if st.is_empty() or Kit.item(st.id).keepsake or Kit.is_equipped(p,uid):
		return Kit.drop(p,uid)
	if not leave(p,st.id,1,int(st.wear),now):
		return t("Too many items on the ground. Pick some up first.")
	var before:=int(st.count)
	var result:=Kit.drop(p,uid)
	if int(st.count)==before:
		p.finds.pop_back()
		return result
	return t("Left %s on the ground.")%Kit.title(st.id)+" "+t("You can pick it up here for 15 minutes.")

static func closest(p:Dictionary,tile:Vector2i,foot:Vector3,now:float,local:bool)->Dictionary:
	clean(p,now)
	var best:Dictionary={}
	var length:=REACH*REACH if local else INF
	var pickup:Dictionary={}
	var pickup_distance:=REACH*REACH
	for row:Dictionary in p.finds:
		var delta:=Vector2i(int(row.c),int(row.r))-tile
		var at:=point(row)+_offset(delta)
		var visible:=_visible(delta,at)
		if local and not visible:continue
		var d:=at.distance_squared_to(foot)
		if d<=length:
			length=d
			best=row
		# An overweight item must not hide a second item in the same sack.
		# Fall back to the nearest blocked item for a useful space warning.
		if visible and d<=pickup_distance and Kit.can_add(p,str(row.id),int(row.count)):
			pickup_distance=d
			pickup=row
	return pickup if not pickup.is_empty() else best

static func recover(p:Dictionary,tile:Vector2i,foot:Vector3,now:float)->String:
	var selected:=closest(p,tile,foot,now,true)
	if selected.is_empty():return ""
	var id:=str(selected.id)
	var count:=int(selected.count)
	if not Kit.add(p,id,count):
		return t("Make room for %s first.")%Kit.title(id)
	if int(Kit.item(id).stack)==1:p.bag.back().wear=int(selected.wear)
	p.finds.erase(selected)
	return t("Picked up %s ×%d.")%[Kit.title(id),count]

func clear()->void:
	if is_instance_valid(holder):
		holder.hide()
		holder.queue_free()
	holder=null
	stamp=""

## A single batched sack mesh per occupied tile. Rebuild only when the set
## changes. Multiple items dropped at the same spot share a single sack.
func sync(root:Node3D,p:Dictionary,tile:Vector2i)->void:
	var places:PackedVector3Array=[]
	for row:Dictionary in p.get("finds",[]):
		var delta:=Vector2i(int(row.c),int(row.r))-tile
		var at:=point(row)+_offset(delta)
		if not _visible(delta,at):continue
		var merged:=false
		for other:Vector3 in places:
			if other.distance_squared_to(at)<.36:
				merged=true
				break
		if not merged:places.append(at)
	if places.is_empty():
		if is_instance_valid(holder):clear()
		return
	var current:=str([root.get_instance_id(),places])
	if current==stamp and is_instance_valid(holder):return
	clear()
	stamp=current
	holder=Node3D.new()
	holder.name="AdventurerSatchels"
	root.add_child(holder)
	var kit:=Joinery.new(int(p.age),377)
	for at in places:
		kit.sack(at-Vector3.UP*.04,.22)
		kit.m.pole(at+Vector3.UP*.44,at+Vector3.UP*.48,.105,.087,"paint",Color("a12e21"),12)
		kit.m.pole(at+Vector3.UP*.48,at+Vector3.UP*.5,.087,.078,"paint",Color("f7c264"),12)
	kit.install(holder,"TrailBag")
