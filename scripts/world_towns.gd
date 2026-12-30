extends Node
## Towns on the campaign map keep the exact plan of their detail map: the same
## buildings, yards, fields, walls and worn streets. Zooming out enlarges that one
## plan about the town, so it stays readable; zooming in returns it to its true size
## before the detail map opens.

const Grid=preload("res://scripts/campaign_grid.gd")
const Layout=preload("res://scripts/world_city_layout.gd")
const Terrain=preload("res://scripts/world_terrain.gd")
const Plan=preload("res://scripts/world_town_plan.gd")
const LightLook=preload("res://scripts/landscape_lighting.gd")
const LAYERS:=20
const TRUE_ZOOM:=6.0
const BANDS:=[8.5,12.0,20.0,110.0]
const BAND_STARTS:=[TRUE_ZOOM,8.5,12.0,20.0]
const BUILDING_REACH:=7.4

var host: Node
var places: Dictionary={}
var plans: Texture2DArray
var layer_owner: Array=[]
var queue: Array=[]
var painting:=-1
var painted: Image
var painting_key:=""
var buckets: Dictionary={}
var uniforms_dirty:=true
var plan_clock:=0.0
var darkness:=-1.0

static func ease_zoom(from: float,to: float,zoom: float) -> float:
	var t:=clampf((zoom-from)/(to-from),0.0,1.0)
	return t*t*(3.0-2.0*t)

## How large the whole plan is drawn at this zoom, and how far its buildings grow.
static func stretch(place: Dictionary,zoom: float) -> Dictionary:
	var near:=ease_zoom(TRUE_ZOOM-2.0,11.5,zoom);var far:=ease_zoom(34.0,110.0,zoom)
	var amount:=lerpf(1.0,float(place.reach),near)*(1.0+float(place.far)*far)
	return {"scale":amount,"shift":Vector2(place.shift)*near,"grow":near,"limit":BUILDING_REACH*(1.0+0.5*far)/amount}

static func town_radius(buildings: Array,age: int) -> float:
	var radius:=0.12
	for item:Dictionary in Layout.layout(buildings,age).list:
		radius=maxf(radius,(Vector2(item.x,item.z).length()+float(item.size)*.5)*.04)
	return radius

## Radius of the inhabited middle. One far pasture must not keep a whole town small.
static func core_radius(buildings: Array,age: int) -> float:
	var reaches: Array=[]
	for item:Dictionary in Layout.layout(buildings,age).list:
		if item.building.type!="field":reaches.append((Vector2(item.x,item.z).length()+float(item.size)*.5)*.04)
	if reaches.is_empty():return .3
	reaches.sort()
	return maxf(.16,reaches[floori((reaches.size()-1)*.72)])

func _ready() -> void:
	layer_owner.resize(LAYERS);layer_owner.fill("")

func clear() -> void:
	places.clear();queue.clear();buckets.clear();layer_owner.fill("");uniforms_dirty=true;view=-1.0

func forget(key: String) -> void:
	if not places.has(key):return
	if painting_key==key:painting_key=""
	places.erase(key);buckets.clear();queue.erase(key)
	var layer:=layer_owner.find(key)
	if layer>=0:layer_owner[layer]=""
	uniforms_dirty=true

## `kind` is city, district or village. `source` supplies the worn streets.
func remember(key: String,icon: Node3D,town: Node3D,buildings: Array,source: Dictionary,age: int,kind: String,tile: Vector2i) -> void:
	var earlier:Dictionary=places.get(key,{})
	forget(key)
	var count:=0
	for building in buildings:
		if building.type not in Layout.FortProfile.WALLS:count+=1
	var radius:=town_radius(buildings,age)
	var core:=core_radius(buildings,age)
	var wanted:=clampf(1.62+.012*count,1.7,2.25) if kind=="city" else 1.15 if kind=="village" else .80
	var place:={"key":key,"icon":icon,"town":town,"buildings":buildings,"source":source,"age":age,"kind":kind,"tile":tile,
		"radius":radius,"core":core,"reach":clampf(wanted/core,1.0,5.6),"far":.85 if kind=="city" else .12,"shift":Vector2.ZERO,
		"center":Grid.center(tile.x,tile.y),"scale":-1.0,"grow":0.0,"posed_shift":Vector2.ZERO}
	settle_on_land(place,earlier)
	fit_dry_ground(place)
	places[key]=place;buckets.clear()
	pose(place,host.zoom)
	uniforms_dirty=true

func dry(point: Vector2) -> bool:
	if Terrain.mesh_elevation(host.world_mesh_samples,point.x,point.y)<=Terrain.OCEAN_Y+.012:return false
	var c:=floori((point.x-Grid.ORIGIN_X)/50.0);var r:=floori((point.y-Grid.ORIGIN_Z)/50.0)
	return host.world_vegetation==null or not host.world_vegetation.near_river(point,c,r,0.4)

## The enlarged plan may not put streets into the sea: move it inland, or enlarge it less.
func settle_on_land(place: Dictionary,earlier: Dictionary={}) -> void:
	var spots: Array[Vector2]=[]
	for item:Dictionary in Layout.layout(place.buildings,place.age).list:
		var type:=str(item.building.type)
		if type in ["dock","harbor","fisher","shipyard"]+Layout.Waterfront.TYPES or type in Layout.FortProfile.WALLS and spots.size()>24:continue
		spots.append(Vector2(item.x,item.z))
	if spots.is_empty():return
	# A sample is enough, and a new house must not cost a visible pause.
	if spots.size()>18:
		var every:=spots.size()/18.0;var some: Array[Vector2]=[]
		for i in 18:some.append(spots[floori(i*every)])
		spots=some
	var wet_now:=0
	for spot in spots:wet_now+=int(not dry(place.center+spot))
	var allowed:=wet_now
	var reach:=float(place.reach)
	# A growing town keeps its place on the map while that place still suits it.
	if not earlier.is_empty() and earlier.tile==place.tile:
		var kept:=minf(reach,float(earlier.reach)*1.02);var wet:=0
		for spot in spots:wet+=int(not dry(place.center+earlier.shift+spot*kept))
		if wet<=allowed and kept>reach*.55:place.reach=kept;place.shift=earlier.shift;return
	for attempt in 8:
		var best:=100000;var best_shift:=Vector2.ZERO
		for ring in 4:
			for turn in (1 if ring==0 else 8):
				var shift:=Vector2.from_angle(turn*TAU/8.0)*ring*9.0
				var wet:=0
				for spot in spots:
					if not dry(place.center+shift+spot*reach):
						wet+=1
						if wet>=best:break
				if wet<best:best=wet;best_shift=shift
				if best<=allowed:break
			if best<=allowed:break
		if best<=allowed or attempt==7:
			place.reach=reach;place.shift=best_shift;return
		reach=lerpf(1.0,reach,.87)

## Only a shore building may stand over the water when the plan is enlarged.
# Keep the entire footprint visible. Limit the zoom transform as a group
# instead of hiding individual houses when they would move into the sea.
func fit_dry_ground(place: Dictionary) -> void:
	var land:=PackedVector2Array()
	for item:Dictionary in Layout.layout(place.buildings,place.age).list:
		if item.building.type in ["dock","harbor","fisher","shipyard"]+Layout.Waterfront.TYPES:continue
		var spot:=Vector2(item.x,item.z)
		if dry(place.center+spot):land.append(spot)
	var reach:=float(place.reach)
	var shift:Vector2=place.shift
	# On a peninsula the sample used by settle_on_land can miss an outlying
	# house. Try a short inland displacement before reducing the whole plan.
	if not fits(place.center+shift,reach,land) and reach>1.:
		var found:=false
		for distance in [4.,9.,15.]:
			for direction in 8:
				var candidate:=shift+Vector2.from_angle(direction*PI*.25)*float(distance)
				if candidate.length()>23. or not fits(place.center+candidate,reach,land):continue
				if not fits(place.center+candidate*.5,lerpf(1.,reach,.5),land):continue
				shift=candidate
				place.shift=shift
				found=true
				break
			if found:break
	for step in range(1,9):
		var fraction:=step/8.
		if not fits(place.center+shift*fraction,lerpf(1.,reach,fraction),land):
			place.reach=lerpf(1.,reach,(step-1)/8.)
			place.shift=shift*((step-1)/8.)
			place.far=0.
			return
	for step in range(1,9):
		if not fits(place.center+shift,reach*(1.+float(place.far)*step/8.),land):
			place.far*=float(step-1)/8.
			break

func fits(center:Vector2,scale:float,land:PackedVector2Array)->bool:
	for spot in land:
		if not dry(center+spot*scale):return false
	return true

func pose(place: Dictionary,zoom: float) -> void:
	var form:=stretch(place,zoom)
	place.scale=form.scale;place.posed_shift=form.shift;place.grow=form.grow
	if is_instance_valid(place.town):
		Layout.pose(place.town,form.scale,form.shift,form.grow,form.limit,place.icon.position,host.world_marker_height)
	uniforms_dirty=true

func zoomed(zoom: float) -> void:
	apply_view(ease_zoom(5.0,13.0,zoom))
	for place:Dictionary in places.values():
		var form:=stretch(place,zoom)
		if absf(form.scale/float(place.scale)-1.0)<.022 and absf(form.grow-float(place.grow))<.03:
			if form.grow in [0.0,1.0] and form.scale!=place.scale and place.key not in queue:queue.append(place.key)
			continue
		if place.key not in queue:queue.append(place.key)

func _process(delta: float) -> void:
	if host==null or host.game.is_empty() or host.detail_mode:return
	if not queue.is_empty():
		var target:=Vector2(host.camera_target.x,host.camera_target.z)
		queue.sort_custom(func(a,b):return away(a,target)<away(b,target))
		var started:=Time.get_ticks_usec()
		while not queue.is_empty() and Time.get_ticks_usec()-started<5000:
			var key:String=queue.pop_front()
			if places.has(key):pose(places[key],host.zoom)
	finish_plan()
	var dark:=snappedf(1.0-LightLook.daylight(sin((host.daylight_hour()-6.0)*PI/12.0)),.02)
	if not is_equal_approx(dark,darkness):darkness=dark;uniforms_dirty=true
	plan_clock+=delta
	if painting<0 and plan_clock>.1:
		plan_clock=0.0;start_plan()
	if uniforms_dirty:apply_uniforms()

var view:=-1.0
func apply_view(amount: float) -> void:
	if is_equal_approx(view,amount) or not is_instance_valid(host.terrain) or host.terrain.mesh==null:return
	view=amount
	for i in mini(3,host.terrain.mesh.get_surface_count()):
		var surface:=host.terrain.get_surface_override_material(i) as ShaderMaterial
		if surface!=null:preload("res://scripts/atlas_ground.gd").update_layer(surface,"atlas_view",amount)
	if host.terrain.get_child_count()>0:
		var water:=host.terrain.get_child(0).material_override as ShaderMaterial
		if water!=null:water.set_shader_parameter("atlas_view",amount)

## The terrain or its rivers were rebuilt with fresh materials.
func refresh_ground() -> void:
	buckets.clear()
	for place:Dictionary in places.values():
		fit_dry_ground(place)
		pose(place,host.zoom)
	view=-1.0;uniforms_dirty=true
	if host.camera!=null:apply_view(ease_zoom(5.0,13.0,host.zoom))

func away(key: String,target: Vector2) -> float:
	if not places.has(key):return INF
	var at:Vector3=places[key].icon.position
	return Vector2(at.x,at.z).distance_squared_to(target)

func start_plan() -> void:
	var target:=Vector2(host.camera_target.x,host.camera_target.z)
	var keys:=places.keys()
	if keys.size()>1:keys.sort_custom(func(a,b):return away(a,target)<away(b,target))
	keys.resize(mini(keys.size(),LAYERS))
	for key:String in keys:
		if key in layer_owner:continue
		var layer:=layer_owner.find("")
		if layer<0:
			for i in LAYERS:
				if layer_owner[i] not in keys:layer=i;break
		if layer<0:return
		layer_owner[layer]="";uniforms_dirty=true
		var place:Dictionary=places[key]
		var bounds:=Rect2i()
		if place.source.get("world",{}).has("heat"):bounds=host.city_navigation_bounds(place.source)
		var strokes:=Plan.describe(place.buildings,place.source.get("world",{}),bounds,int(place.age),str(place.kind),float(host.elapsed))
		painting_key=key;painted=null
		painting=WorkerThreadPool.add_task(func():painted=Plan.paint(strokes),false,"town plan")
		return

## The painter writes its result into this node, so the node may not go before it is done.
func _exit_tree() -> void:
	if painting<0:return
	WorkerThreadPool.wait_for_task_completion(painting);painting=-1;painted=null

func finish_plan() -> void:
	if painting<0 or not WorkerThreadPool.is_task_completed(painting):return
	WorkerThreadPool.wait_for_task_completion(painting);painting=-1
	if painted==null or not places.has(painting_key) or painting_key in layer_owner:return
	var layer:=layer_owner.find("")
	if layer<0:return
	if plans==null:
		var blank:=Plan.blank();var images: Array[Image]=[]
		for i in LAYERS:images.append(blank)
		plans=Texture2DArray.new();plans.create_from_images(images)
	plans.update_layer(painted,layer)
	layer_owner[layer]=painting_key;painted=null;uniforms_dirty=true

func apply_uniforms() -> void:
	if not is_instance_valid(host.terrain) or host.terrain.mesh==null:return
	var ground:=host.terrain.get_surface_override_material(0) as ShaderMaterial
	if ground==null:return
	uniforms_dirty=false
	var spots:=PackedVector4Array();spots.resize(LAYERS)
	for i in LAYERS:
		var key:String=layer_owner[i]
		if key.is_empty() or not places.has(key):continue
		var place:Dictionary=places[key]
		var at:Vector2=place.center+place.posed_shift
		spots[i]=Vector4(at.x,at.y,float(place.scale),1.0)
	preload("res://scripts/atlas_ground.gd").update_layer(ground,"town_places",spots)
	preload("res://scripts/atlas_ground.gd").update_layer(ground,"town_lights",maxf(0.0,darkness))
	light_windows()
	if plans!=null:preload("res://scripts/atlas_ground.gd").update_layer(ground,"town_plans",plans)

## After dark a town lights its own streets and the edge of the wood around it.
func light_windows() -> void:
	var power:=smoothstep(.25,.85,darkness)
	for place:Dictionary in places.values():
		var lamp:Variant=place.get("lamp")
		if power<=0.0 or not is_instance_valid(place.icon) or place.kind=="district" and place.buildings.size()<4:
			if is_instance_valid(lamp):lamp.visible=false
			continue
		if not is_instance_valid(lamp):
			lamp=OmniLight3D.new();lamp.name="TownLight";lamp.light_color=Color("ffa04c");lamp.light_specular=.1
			lamp.shadow_enabled=false;lamp.omni_attenuation=.9;place.icon.add_child(lamp);place.lamp=lamp
			lamp.distance_fade_enabled=true;lamp.distance_fade_begin=150.0;lamp.distance_fade_length=40.0
		var wide:=clampf(float(place.core)*float(place.scale),.35,2.4)
		lamp.position=Vector3(place.posed_shift.x*.04,wide*.62,place.posed_shift.y*.04)
		lamp.omni_range=wide*1.9;lamp.light_energy=power*2.6;lamp.visible=true

## Trees under the enlarged plan leave the map only while the plan covers them.
## Returns 0 for a tree that always stands, otherwise 1 + the first zoom band that hides it.
func tree_band(point: Vector2) -> int:
	if buckets.is_empty():
		for place:Dictionary in places.values():
			var spots:=Layout.clearances(place.buildings,Vector2.ZERO,place.age,place.kind=="city")
			place.spots=spots
			var span:=ceili((float(place.radius)*float(place.reach)*(1.0+float(place.far))+1.2)*.5)
			for dr in range(-span,span+1):
				for dc in range(-span,span+1):
					var at:Vector2i=place.tile+Vector2i(dc,dr)
					if not buckets.has(at):buckets[at]=[]
					buckets[at].append(place)
		if buckets.is_empty():return 0
	var tile:=Vector2i(floori((point.x-Grid.ORIGIN_X)/50.0),floori((point.y-Grid.ORIGIN_Z)/50.0))
	var found:=0
	for place:Dictionary in buckets.get(tile,[]):
		for band in BANDS.size():
			if found>0 and band>=found-1:break
			var form:=stretch(place,BANDS[band])
			var local:Vector2=(point-place.center-form.shift)/form.scale
			var covered:=false
			for spot:Dictionary in place.spots:
				var reach:=float(spot.r)
				if absf(local.x-spot.x)<reach and local.distance_squared_to(Vector2(spot.x,spot.z))<reach*reach:covered=true;break
			if covered:found=band+1;break
	return found

static func band_visible(band: int,zoom: float) -> bool:
	return band<=0 or zoom<=BAND_STARTS[band-1]

## Where a banner stands: over the drawn plan, not over the middle of the tile.
func banner_point(key: String,fallback: Vector3) -> Vector3:
	if not places.has(key):return fallback
	var place:Dictionary=places[key]
	return fallback+Vector3(place.posed_shift.x*.04,0,place.posed_shift.y*.04)

func drawn_radius(key: String) -> float:
	return float(places[key].radius)*float(places[key].scale) if places.has(key) else 0.0

func core_drawn(key: String) -> float:
	return float(places[key].core)*float(places[key].scale) if places.has(key) else 0.6

## The town whose drawn streets lie under this point of the map, or -1.
func town_at(point: Vector2,any_realm:=false) -> int:
	for key:String in places:
		var place:Dictionary=places[key]
		if place.kind!="city" or not any_realm and int(place.source.get("team",-1))!=0:continue
		var at:Vector2=place.center+place.posed_shift
		if point.distance_to(at)<=core_drawn(key)*25.0*1.05:return int(place.source.id)
	return -1
