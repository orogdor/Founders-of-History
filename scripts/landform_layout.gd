extends RefCounted
## Locations and sizes in campaign atlas units. Both views query the owning tile.
const Grid=preload("res://scripts/campaign_grid.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Rivers=preload("res://scripts/world_rivers.gd")
const DETAIL_XZ:=Vector2(4.5,3.9)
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
			var key:=Vector2i(x,z)
			if not sources.has(key):
				if eviction_keys.size()==1536:
					sources.erase(eviction_keys[eviction_slot]);eviction_keys[eviction_slot]=key
					eviction_slot=(eviction_slot+1)%eviction_keys.size()
				else:eviction_keys.append(key)
				sources[key]=generate(host,x,z)
			for item:Dictionary in sources[key]:
				if Grid.cell_at(item.at.x,item.at.y)==Vector2i(c,r):result.append(item)
	return result

func generate(host:Node,c:int,r:int) -> Array:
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
	if cell.get("riverTo") is Dictionary and cell.get("river",false) and roll<0.52:
		var points:=Rivers.sample(host.grid,host.world_height_samples,cell,host.world_river_graph,12)
		var made_fall:=false
		for i in range(1,points.size()-1,2):
			var a:=Vector2(points[i].x,points[i].z)
			var b:=Vector2(points[i+1].x,points[i+1].z)
			var flow:=b-a
			var drop:=Terrain.mesh_elevation(host.world_mesh_samples,a.x,a.y)-Terrain.mesh_elevation(host.world_mesh_samples,b.x,b.y)
			if flow.length_squared()<0.01:continue
			var normal:=flow.normalized().orthogonal()
			if drop>0.045 and not made_fall and not cell.get("ford",false) and not cell.get("bridge",false):
				part(rows,"cascade",a,Vector3(float(points[i].width)*1.75,drop/0.04,flow.length()),atan2(flow.x,flow.y),i)
				for bank_side:float in [-1,1]:
					var shoulder:=a+normal*bank_side*float(points[i].width)*.91
					part(rows,"rock",shoulder,Vector3(1.6,1.3,1.9),yaw+bank_side,i)
				made_fall=true
			elif cell.h<28:
				var p:=a+normal*(float(points[i].width)+0.4)*(1.0 if roll<0.25 else -1.0)
				part(rows,"reeds",p,Vector3(3.0,2.1,2.1),yaw+i,i)
	elif (cell.mountain or cell.h>34) and roll<0.19:
		# Two winding escarpments frame a cleft; the long axis spans up to three cells.
		for i in range(-4,5):
			var bend:=sin(i*0.72+yaw)
			var noise:=Geography.noise(c+i*7,r+i*3,seed_value)
			var p:=center+axis*(i*9.5+3.0*noise)+across*(bend*5.2+noise*2.7)
			var high:=1.0-absf(i)/6.0
			part(rows,"outcrop",p,Vector3(3.4+high*3.1+noise*1.6,2.1+high*(3.3+3.1*noise),4.3+noise*4.5),yaw+0.43*bend,i+c)
			if roll<0.075:
				part(rows,"outcrop",p+across*(13.0+2.0*bend),Vector3(4.7,3.3+high*3,6.6),yaw+0.4-bend*0.22,i+r)
			part(rows,"rock",p-across*(5.2+high),Vector3(2.2,1.3,1.9),yaw+i,i+r)
	elif cell.h>2.5 and cell.h<18 and float(host.moisture[index])>0.56 and roll<0.098:
		var offsets:=[Vector2(-30,4),Vector2(-9,-2),Vector2(12,5),Vector2(30,12),Vector2(4,17)]
		for i in offsets.size():
			var noise:=Geography.noise(c+i*13,r+i*17,seed_value)
			var off:Vector2=offsets[i]
			var p:=center+axis*(off.x+4*noise)+across*(off.y+5*sin(yaw+i*1.3))
			var y:=Terrain.mesh_elevation(host.world_mesh_samples,p.x,p.y)
			var rim:=Terrain.mesh_elevation(host.world_mesh_samples,p.x+3,p.y+3)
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
		for i in 5:
			var p:=center+axis*(i-2)*3.7+across*sin(i+yaw)*2.2
			part(rows,"rock",p,Vector3(2.1+i*0.3,1+i*0.22,2.3),yaw+i,i)
	return rows
