extends RefCounted
## Locations and sizes in campaign atlas units. Both views query the owning tile.
const Aside=preload("res://scripts/aside.gd")
const Atlas=preload("res://scripts/living_atlas.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const DETAIL_XZ:=Vector2(4.5,3.9)
const VALLEY_SPRING_SIZE:=Vector3(7.5,10.5,6.2)
var sources: Dictionary={}
var stamp: Array=[]
var eviction_keys:Array[Vector2i]=[]
var eviction_slot:=0

func reset() -> void:
	sources.clear();eviction_keys.clear();eviction_slot=0;stamp.clear()

static func part(rows:Array, kind:String, at:Vector2, size:Vector3, yaw:float, variant:int) -> void:
	rows.append({"kind":kind,"at":at,"size":size,"yaw":yaw,"variant":posmod(variant,3)})

# A clearing is also used when generating resource trees. Old saves keep their
# individually tracked trees; decorative forest fill uses this mask in both cases.
static func glades(cells:Array,c:int,r:int,seed_value:int) -> Array:
	var result: Array=[]
	for item:Dictionary in Atlas.features(cells[r*Grid.COLS+c],seed_value):
		result.append(Vector3(item.at.x,item.size.x*.65+.5,item.at.y))
	for z in range(maxi(0,r-1),mini(Grid.ROWS,r+2)):
		for x in range(maxi(0,c-1),mini(Grid.COLS,c+2)):
			var cell:Dictionary=cells[z*Grid.COLS+x]
			if not cell.land or cell.get("mountain",false) or cell.get("river",false) or float(cell.get("h",0.0))<4:continue
			var roll:=Geography.noise(x+527,z-183,seed_value)
			if roll<0.948:continue
			var yaw:=Geography.noise(x-91,z+63,seed_value)*TAU
			var axis:=Vector2(sin(yaw),cos(yaw))
			var origin:=Grid.center(x,z)
			for i in range(-1,2):
				var center:=origin+axis*i*14.0+axis.orthogonal()*sin(yaw+i)*3.0
				if Rect2(Grid.center(c,r)-Vector2.ONE*38,Vector2.ONE*76).has_point(center):
					result.append(Vector3(center.x,9.0+2.6*cos(i+yaw),center.y))
	return result

static func in_glade(at:Vector2,clearings:Array) -> bool:
	for disk:Vector3 in clearings:
		if at.distance_squared_to(Vector2(disk.x,disk.z))<disk.y*disk.y:return true
	return false

func for_tile(host:Node,c:int,r:int) -> Array:
	var revision:=[int(host.game.seed),host.game.get("terrainRevision",0),host.game.get("crossingRevision",0),Grid.COLS,Grid.ROWS]
	if revision!=stamp:
		reset();stamp=revision
	var result:Array=[]
	if not host.grid[r*Grid.COLS+c].land:return result
	for z in range(maxi(0,r-1),mini(Grid.ROWS,r+2)):
		for x in range(maxi(0,c-1),mini(Grid.COLS,c+2)):
			Aside.breathe()
			var key:=Vector2i(x,z)
			if not sources.has(key):
				if eviction_keys.size()==1536:
					sources.erase(eviction_keys[eviction_slot]);eviction_keys[eviction_slot]=key
					eviction_slot=(eviction_slot+1)%eviction_keys.size()
				else:eviction_keys.append(key)
				sources[key]=generate(host,x,z)
			for item:Dictionary in sources[key]:
				if item.get("shore_owner",Grid.cell_at(item.at.x,item.at.y))==Vector2i(c,r):result.append(item)
	return result

func generate(host:Node,c:int,r:int,cliffs_only:=false) -> Array:
	var rows:=local_features(host,c,r,cliffs_only)
	rows.append_array(host.cliff_ground.belts.by_tile.get(Vector2i(c,r),[]))
	if not cliffs_only:add_rockfall(rows,host,Vector2i(c,r),int(host.game.seed))
	return rows

func local_features(host:Node,c:int,r:int,cliffs_only:bool) -> Array:
	var rows:Array=[]
	var index:=r*Grid.COLS+c
	var cell:Dictionary=host.grid[index]
	if not cell.land:return rows
	var seed_value:=int(host.game.seed)
	var center:=Grid.center(c,r)
	var roll:=Geography.noise(c+527,r-183,seed_value)
	var yaw:=Geography.noise(c-91,r+63,seed_value)*TAU
	var axis:=Vector2(sin(yaw),cos(yaw))
	var across:=axis.orthogonal()
	if cell.get("riverTo") is Dictionary and cell.get("river",false) and (roll<0.52 or cell.get("ecotype") in ["falls","canyon","delta"]):
		var points:=Rivers.sample(host.grid,host.world_height_samples,cell,host.world_river_graph,12)
		var made_fall:=false
		for i in range(1,points.size()-1,2):
			var a:=Vector2(points[i].x,points[i].z)
			var b:=Vector2(points[i+1].x,points[i+1].z)
			var flow:=b-a
			var drop:=Terrain.mesh_elevation(host.world_base_mesh_samples,a.x,a.y)-Terrain.mesh_elevation(host.world_base_mesh_samples,b.x,b.y)
			if flow.length_squared()<0.01:continue
			var downstream:=flow.normalized()
			var normal:=downstream.orthogonal()
			if drop>0.045 and not made_fall and not cell.get("ford",false) and not cell.get("bridge",false):
				var width:=float(points[i].width)
				var reach:=clampf(width*1.6,6.2,10.5)
				var size:=Vector3(reach,reach*1.58,reach*.83)
				# A spring falls into the head of the outgoing reach. Keep the
				# side-bank cascades along rivers fed by another upstream tile.
				var spring:bool=not host.world_river_graph.incoming.has(index)
				var front:=downstream
				var origin:=a-front*(size.z*0.34)-normal*(size.x*0.026)
				if not spring:
					var left:=a+normal*(width+2.5)
					var right:=a-normal*(width+2.5)
					var uphill:=normal if Terrain.mesh_elevation(host.world_base_mesh_samples,left.x,left.y)>Terrain.mesh_elevation(host.world_base_mesh_samples,right.x,right.y) else -normal
					origin=a+uphill*width*.90
					front=-uphill
				part(rows,"cascade",origin,size,atan2(front.x,front.y),i)
				rows.back().merge({"stream":a,"water_width":width,"spring":spring})
				made_fall=true
			elif cell.h<28:
				var p:=a+normal*(float(points[i].width)+0.4)*(1.0 if roll<0.25 else -1.0)
				part(rows,"reeds",p,Vector3(3.0,2.1,2.1),yaw+i,i)
	elif add_headland(rows,host,c,r,roll,yaw):
		return rows
	elif cliffs_only:return rows
	elif cell.h>2.5 and cell.h<18 and float(host.moisture[index])>0.56 and roll<0.098:
		var offsets:=[Vector2(-30,4),Vector2(-9,-2),Vector2(12,5),Vector2(30,12),Vector2(4,17)]
		for i in offsets.size():
			var noise:=Geography.noise(c+i*13,r+i*17,seed_value)
			var off:Vector2=offsets[i]
			var p:=center+axis*(off.x+4*noise)+across*(off.y+5*sin(yaw+i*1.3))
			var y:=Terrain.mesh_elevation(host.world_base_mesh_samples,p.x,p.y)
			var rim:=Terrain.mesh_elevation(host.world_base_mesh_samples,p.x+3,p.y+3)
			if y<0.04 or absf(rim-y)>0.04:continue
			var width:float=[4.1,8.3,6.6,3.0,2.7][i]*(.8+.46*noise)
			var length:float=[9.4,14.2,12.6,7.2,4.0][i]
			var angle:=yaw+sin(i+yaw)*.53
			part(rows,"pool",p,Vector3(width,1,length),angle,i+c)
			var edge:=Vector2(cos(angle),-sin(angle))
			for j in 3:
				var q:=p+edge*width*(.72 if j%2==0 else -.78)+axis*(j-1)*length*.49
				part(rows,"reeds",q,Vector3(2.2+noise,1.9,1.2+noise),angle+j,i+j)
	elif roll>=0.948 and cell.h>=4 and not cell.mountain and not cell.get("river",false):
		for i in range(-2,3):
			var p:=center+axis*i*7.0+across*sin(yaw+i*.5)*3.0
			part(rows,"meadow",p,Vector3(3.1,0.8,2.4),yaw+i,i)
	elif roll>0.90 and roll<0.948 and cell.h>3:
		# A glacial cluster has one recognisable erratic and an uneven
		# downslope tail of smaller rocks, not five equidistant boulders.
		# Both zoom levels keep exactly the same silhouettes and positions.
		var grade:=Vector2(Terrain.mesh_elevation(host.world_base_mesh_samples,center.x+8.,center.y)-Terrain.mesh_elevation(host.world_base_mesh_samples,center.x-8.,center.y),Terrain.mesh_elevation(host.world_base_mesh_samples,center.x,center.y+8.)-Terrain.mesh_elevation(host.world_base_mesh_samples,center.x,center.y-8.))
		var tail:Vector2=-grade.normalized() if grade.length_squared()>.036 else axis
		var transverse:=tail.orthogonal()
		var start:=center+transverse*sin(yaw*1.6)*6.-tail*3.1
		for i in 5:
			var side:=transverse*sin(float(i)*2.37+yaw)*minf(float(i)*1.9,6.1)
			var p:=start+tail*(float(i)*3.65)+side
			var h:=Terrain.mesh_elevation(host.world_base_mesh_samples,p.x,p.y)
			if h<=.04:continue
			var big:=3.7 if i==0 else (1.18+Geography.noise(c+i*13,r+i*2,seed_value)*1.32)
			var tall:=big*(.62 if i==0 else .44)
			part(rows,"rock",p,Vector3(big,tall,big*(.72+.21*sin(yaw+float(i)))),yaw+float(i)*1.71,i+c)
	return rows

static func add_rockfall(rows:Array,host:Node,source:Vector2i,seed_value:int) -> void:
	for i in rows.size():
		var bank:Dictionary=rows[i]
		if bank.kind!="outcrop" or minf(bank.crest_a,bank.crest_b)<2.6:continue
		var rng:=RandomNumberGenerator.new()
		rng.seed=hash(Vector3i(source.x,source.y,seed_value))+i*57203
		if rng.randf()>.45:continue
		var tangent:Vector2=(bank.b-bank.a).normalized()
		var outward:Vector2=bank.across
		var foot:Vector2=bank.at+outward*(bank.size.x*1.14)+tangent*rng.randf_range(-2.,2.)
		for j in rng.randi_range(3,6):
			var size:=rng.randf_range(1.05,1.85) if j==0 else rng.randf_range(.27,.93)
			var p:=foot+tangent*rng.randf_range(-3.,3.)+outward*rng.randf_range(.05,2.4)
			var tile:Variant=Grid.cell_at(p.x,p.y)
			if tile==null or host.cliff_ground.belts.clearance(p)<size:continue
			part(rows,"talus",p,Vector3(size,size*rng.randf_range(.38,.76),size*rng.randf_range(.57,1.)),rng.randf()*TAU,rng.randi_range(0,2))
			if bank.setting=="coast":
				rows.back()["setting"]="coast"
				if not host.grid[tile.y*Grid.COLS+tile.x].land:rows.back()["shore_owner"]=source

# Each span stores both crest endpoints. Adjacent owners share the exact same
# cross section, including where a ridge passes into another streamed tile.
static func append_bank(rows:Array,points:Array[Vector2],crests:Array[float],across:Vector2,width:float,salt:int,setting:String) -> void:
	# Keep each instance right-handed. Mirroring a lit MultiMesh flips the
	# turf normals on one gorge wall in the compatibility renderer.
	if across.cross(points[-1]-points[0])<0.:
		points=points.duplicate()
		crests=crests.duplicate()
		points.reverse()
		crests.reverse()
	for j in range(points.size()-1):
		var mid:=points[j].lerp(points[j+1],.5)
		part(rows,"outcrop",mid,Vector3(width,8,1),across.angle(),salt+j)
		rows.back().merge({"a":points[j],"b":points[j+1],"crest_a":crests[j],"crest_b":crests[j+1],"across":across,"setting":setting})

# Both walls follow the same sampled channel, with room for its variable width.
static func add_gorge(rows:Array,channel:Array,salt:int,relief:=8.4) -> void:
	if channel.size()<5:return
	var start:=Vector2(channel[0].x,channel[0].z)
	var end:=Vector2(channel[-1].x,channel[-1].z)
	var normal:=(end-start).normalized().orthogonal()
	if normal.length_squared()<.9:return
	for side:float in [-1,1]:
		var points:Array[Vector2]=[]
		var crests:Array[float]=[]
		for j in range(0,channel.size(),2):
			var sample:Dictionary=channel[j]
			var t:=float(j)/(channel.size()-1)
			var before:Dictionary=channel[maxi(0,j-1)]
			var after:Dictionary=channel[mini(channel.size()-1,j+1)]
			var local_normal:=Vector2(after.x-before.x,after.z-before.z).normalized().orthogonal()
			var bend:=1.1*sin(7.*t+salt+side)
			points.append(Vector2(sample.x,sample.z)+local_normal*side*(sample.width+8.8+bend))
			crests.append(-1.1+smoothstep(.0,.32,t)*smoothstep(.0,.28,1.-t)*relief*(1.0+.22*sin(4*t+side)))
		append_bank(rows,points,crests,-normal*side,3.8,salt+int(side),"gorge")

# Trace the shore at several stations; a sea arch grows out from the middle
# of some headlands. Both the rock and the opening are three-dimensional.
static func add_headland(rows:Array,host:Node,c:int,r:int,roll:float,phase:float) -> bool:
	var center:=Grid.center(c,r)
	var sea_dir:=Vector2.ZERO
	for dir:Vector2i in Grid.DIRECTIONS:
		var tile:=Vector2i(c,r)+dir
		if tile.x>=0 and tile.x<Grid.COLS and tile.y>=0 and tile.y<Grid.ROWS and not host.grid[tile.y*Grid.COLS+tile.x].land:
			sea_dir+=Vector2(dir)
	if sea_dir.length_squared()<.5:return false
	var shore:Variant=preload("res://scripts/coastal_habitats.gd").shoreline(Vector2i(c,r),host.grid)
	if shore==null or preload("res://scripts/coastal_habitats.gd").rock_weight(shore,int(host.game.seed))<.55:return false
	sea_dir=sea_dir.normalized()
	var along:=sea_dir.orthogonal()
	var points:Array[Vector2]=[]
	var crests:Array[float]=[]
	for j in 9:
		var t:=float(j)/8
		var station:=center+along*(t-.5)*68
		var dry:=station-sea_dir*22.
		var wet:=station+sea_dir*55.
		if Terrain.height_at(host.world_height_samples,dry.x,dry.y)<1. or Terrain.height_at(host.world_height_samples,wet.x,wet.y)>1.:return false
		for i in 7:
			var mid:=dry.lerp(wet,.5)
			if Terrain.height_at(host.world_height_samples,mid.x,mid.y)>1.:dry=mid
			else:wet=mid
		points.append(dry-sea_dir*5.5)
		var rock:=preload("res://scripts/coastal_habitats.gd").rock_weight(points.back(),int(host.game.seed))
		crests.append(-1.5+rock*smoothstep(.0,.28,t)*smoothstep(.0,.32,1.-t)*(10.5+2.8*sin(t*5+phase)))
	append_bank(rows,points,crests,sea_dir,5.1,c+r,"coast")
	if roll<.12 and crests[4]>4.0:
		var origin:=points[4]
		part(rows,"sea_arch",origin,Vector3(6,crests[4],12),atan2(sea_dir.x,sea_dir.y),c+r)
		rows.back()["setting"]="coast"
	# A shoreline can lie inside a sea-classified campaign tile. Keep those
	# segments with the source headland so the visible wall stays continuous.
	for item:Dictionary in rows:
		var tile:Variant=Grid.cell_at(item.at.x,item.at.y)
		if tile==null or not host.grid[tile.y*Grid.COLS+tile.x].land:
			item["shore_owner"]=Vector2i(c,r)
	return true
