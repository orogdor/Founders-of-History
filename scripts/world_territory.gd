class_name WorldTerritory
extends RefCounted
## Realms on the campaign map: one texel per tile holds the owner's colour. The
## ground shader (world_terrain.gdshader) draws the border and its fading tint.

const Grid=preload("res://scripts/campaign_grid.gd")
const Setup=preload("res://scripts/match_setup.gd")

static func smooth(x: float) -> float:
	var t:=clampf(x,0,1)
	return t*t*(3.0-2.0*t)

## Alpha is 1 for an owned tile. Coastal water takes the owner of the shore beside
## it, so that a border never runs along a realm's own beach.
static func image(owned: Dictionary,explored: Dictionary,reveal_all: bool,cells: Array) -> Image:
	var picture:=Image.create(Grid.COLS,Grid.ROWS,false,Image.FORMAT_RGBA8)
	picture.fill(Color(0,0,0,0))
	var shore: Dictionary={}
	for key in owned:
		if not reveal_all and not explored.has(key):continue
		var pair:=str(key).split(":");var at:=Vector2i(int(pair[0]),int(pair[1]))
		var color:=Color(Setup.tint(int(owned[key].team)),1.0)
		picture.set_pixelv(at,color)
		for dr in range(-1,2):
			for dc in range(-1,2):
				var next:=at+Vector2i(dc,dr)
				if next.x<0 or next.y<0 or next.x>=Grid.COLS or next.y>=Grid.ROWS:continue
				if not cells[next.y*Grid.COLS+next.x].land and not owned.has("%d:%d"%[next.x,next.y]):shore[next]=color
	for at:Vector2i in shore:picture.set_pixelv(at,shore[at])
	return picture
