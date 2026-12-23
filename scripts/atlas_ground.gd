extends RefCounted
## The painted ground of the campaign map: which swatch each tile wears.
## Swatches and relief are made by tools/world_ground_bake.c. Presentation only.

const Grid:=preload("res://scripts/campaign_grid.gd")
const SWATCHES:=preload("res://assets/world/ground/swatches.webp")
const RELIEF:=preload("res://assets/world/ground/relief.webp")
enum {MEADOW,STEPPE,DESERT,MESA,TUNDRA,FOREST,ROCK,SNOW}
const WEAR:={
	"grassland":{MEADOW:1.0},"lush_river":{MEADOW:1.0},"steppe":{STEPPE:.60,MEADOW:.40},
	"desert":{DESERT:1.0},"mesa":{MESA:1.0},"tundra":{TUNDRA:1.0},"taiga":{FOREST:.72,TUNDRA:.28},
	"forest":{FOREST:1.0},"jungle":{FOREST:1.0},"snow":{SNOW:1.0},
	"mountain":{ROCK:.55,MEADOW:.45},"snow_mountain":{ROCK:.60,TUNDRA:.40}}

static func bind(ground: ShaderMaterial,host: Node) -> void:
	var pictures:=weights(host)
	ground.set_shader_parameter("land_swatches",SWATCHES)
	ground.set_shader_parameter("land_relief",RELIEF)
	ground.set_shader_parameter("land_wear_a",ImageTexture.create_from_image(pictures[0]))
	ground.set_shader_parameter("land_wear_b",ImageTexture.create_from_image(pictures[1]))

static func wear(host: Node,index: int) -> Dictionary:
	return WEAR.get(str(host.visual_biome(index)).trim_prefix("coastal_"),WEAR.grassland)

static func weights(host: Node) -> Array[Image]:
	var pictures:Array[Image]=[Image.create(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGBA8),Image.create(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGBA8)]
	for r in Grid.ROWS:
		for c in Grid.COLS:
			var sum:=PackedFloat32Array();sum.resize(8);var total:=0.0
			# A water tile takes the ground of its shores, so nothing foreign shows at the edge.
			for dr in ([0] if host.grid[r*Grid.COLS+c].land else [-1,0,1]):
				for dc in ([0] if host.grid[r*Grid.COLS+c].land else [-1,0,1]):
					if r+dr<0 or c+dc<0 or r+dr>=Grid.ROWS or c+dc>=Grid.COLS:continue
					var index:int=(r+dr)*Grid.COLS+c+dc
					if not host.grid[index].land:continue
					var mix:=wear(host,index)
					for k:int in mix:sum[k]+=mix[k];total+=mix[k]
			if total<=0.0:sum[MEADOW]=1.0;total=1.0
			for k in 2:pictures[k].set_pixel(c,r,Color(sum[k*4]/total,sum[k*4+1]/total,sum[k*4+2]/total,sum[k*4+3]/total))
	return pictures
