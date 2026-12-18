extends RefCounted

const Grid=preload("res://scripts/campaign_grid.gd")
const NAMES:=["Sandy beach","Shingle beach","Muddy inlet","Reedy shore","Limestone cliff","Dune shore","Rocky shore","Coastal meadow","Boulder shore"]

const GROUND_TEXTURE = preload("res://assets/painted/nature/coastal_ground.webp")
static var water_cells:ImageTexture

static func update_water_cells(grid:Array,latitudes:=PackedFloat32Array(),temperatures:=PackedFloat32Array())->void:
	var pixels:=PackedByteArray()
	# Keep the binary shore mask in R. G stores the depth of the shelf
	# for both oceans. B is permanent frost, shared by both land shaders.
	pixels.resize(grid.size()*4)
	for i in grid.size():
		if not latitudes.is_empty():
			pixels[i*4+2]=roundi(smoothstep(.76,.91,latitudes[i])*255.)
		# Zero keeps the original climate of legacy campaigns. New games
		# share a filtered thermal field across land, sea and river shaders.
		if i<temperatures.size():pixels[i*4+3]=1+roundi(clampf(temperatures[i],0.,1.)*254.)
		if grid[i].land: continue
		pixels[i*4]=255
		pixels[i*4+1]=roundi(clampf(-float(grid[i].get("h",0.))*.04,0.,1.)*255.)
	var image:=Image.create_from_data(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGBA8,pixels)
	if water_cells==null:
		water_cells=ImageTexture.create_from_image(image)
	else:
		water_cells.set_image(image)

static func phase(seed_value:int)->float:
	return posmod(seed_value,997)*0.037

# This continuous geological band is also evaluated by the terrain shaders.
static func band(p:Vector2,seed_value:int)->float:
	var s:=phase(seed_value)
	var field:=p.x*0.009+p.y*0.005+2.15*sin(p.y*0.014+s)+1.25*sin(p.x*0.013-p.y*0.009+s*0.31)+s
	return field+.94*sin(field*.61+s*1.29)+.25*sin(field*1.17+s*.83)

static func kind(p:Vector2,seed_value:int)->int:
	return posmod(floori(band(p,seed_value)+0.5),NAMES.size())

static func local_at(tile:Vector2i,point:Vector2)->Vector2:
	return Grid.center(tile.x,tile.y)+point/Vector2(4.5,3.9)

static func shoreline(cell:Vector2i,cells:Array)->Variant:
	if cell.x<0 or cell.y<0 or cell.x>=Grid.COLS or cell.y>=Grid.ROWS or cells.size()!=Grid.COLS*Grid.ROWS:return null
	var here:Dictionary=cells[cell.y*Grid.COLS+cell.x]
	for delta:Vector2i in Grid.DIRECTIONS:
		var other:=cell+delta
		if other.x<0 or other.y<0 or other.x>=Grid.COLS or other.y>=Grid.ROWS:continue
		var neighbour:Dictionary=cells[other.y*Grid.COLS+other.x]
		if bool(here.land)!=bool(neighbour.land):
			var t:=clampf(inverse_lerp(float(here.h),float(neighbour.h),0.72),0.05,0.95) if here.h!=neighbour.h else 0.5
			return Grid.center(cell.x,cell.y)+Vector2(delta)*Grid.TILE*t
	return null

static func section(kind_id:int,h:float,p:Vector2)->float:
	var lip:=smoothstep(1.0,5.6,h)*(1.0-smoothstep(7.0,20.0,h))
	match kind_id:
		4:return 13.0*lip
		6:return 6.7*lip
		5:return (2.4+1.4*sin(p.x*0.078+p.y*0.047))*smoothstep(2.0,6.0,h)*(1.0-smoothstep(8.0,16.0,h))
		2,3,7:return -0.50*(h-0.72)*(1.0-smoothstep(3.0,9.0,h))
	return 0.0

static func rock_weight(p:Vector2,seed_value:int)->float:
	var value:=band(p,seed_value)
	var distance:=minf(absf(fposmod(value-4.0+4.5,9.)-4.5),absf(fposmod(value-6.0+4.5,9.)-4.5))
	return 1.0-smoothstep(.31,.69,distance)

static func relief(p:Vector2,h:float,seed_value:int)->float:
	if h<=0.72 or h>=20.0:return 0.0
	var field:=band(p,seed_value)
	var lower:=floori(field)
	return lerpf(section(posmod(lower,9),h,p),section(posmod(lower+1,9),h,p),smoothstep(0.31,0.69,field-lower))
