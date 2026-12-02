extends SceneTree
const Vegetation=preload("res://scripts/world_vegetation.gd")
const Grid=preload("res://scripts/campaign_grid.gd")
const Geography=preload("res://scripts/world_geography.gd")
const Nav=preload("res://scripts/local_navigation.gd")
class Host extends Node:
	var game:Dictionary={"cities":[],"landmarks":[]}
	var city_runtimes:Dictionary={}
var checks:=0
var failures:=0
func check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures+=1;push_error(message)
func _initialize()->void:run.call_deferred()
func run()->void:
	# Exact offending generated pool from seed 20261202, tile 37:131, pool i=1.
	# The UI seed text is hashed by campaign setup to this actual world seed.
	var c:=37;var r:=131;var seed_value:=2374511589;var i:=1
	var yaw:=Geography.noise(c-91,r+63,seed_value)*TAU;var axis:=Vector2(sin(yaw),cos(yaw));var across:=axis.orthogonal()
	var noise:=Geography.noise(c+i*13,r+i*17,seed_value)
	var at:=Grid.center(c,r)+axis*(-9.+4.*noise)+across*(-2.+5.*sin(yaw+i*1.3))
	var pool:Dictionary={"kind":"pool","at":at,"size":Vector3(8.3*(.8+.46*noise),1.,14.2),"yaw":yaw+sin(i+yaw)*.53,"variant":posmod(i+c,3)}
	check(at.distance_to(Vector2(1229.3365,6020.4556))<.002,"Regression fixture matches the actual offending seed/tile pool")
	var polygon:=Vegetation.pool_footprint(pool);var origin:=Grid.center(c,r)
	check(Vegetation.pool_overlaps(polygon,origin+Vector2(9.9885,-5.7801)/Vector2(4.5,3.9),0.),"The apparently shadowed road point is inside the real decorative water footprint")
	var host:=Host.new();var vegetation:=Vegetation.new();vegetation.host=host
	check(not vegetation.occupied_pool(pool),"Unoccupied natural decorative pools remain visible")
	var city:Dictionary={"id":9,"c":c,"r":r,"team":1,"economy":{"buildings":[{"type":"hall","x":0.,"z":0.,"ready":true,"hp":350.}]}}
	host.game.cities=[city]
	check(vegetation.occupied_pool(pool),"Full pool-bank overlap with the actual hall footprint suppresses the misplaced overlay")
	city.economy.buildings=[]
	var nav:=Nav.new(-109,-94,219,189,func(_x,_z):return true);nav.bind_world({})
	host.city_runtimes={"9":{"nav":nav}}
	nav.heat[str(nav.index(10,-6))]=12.;nav.heat_last[str(nav.index(10,-6))]=0.
	check(vegetation.occupied_pool(pool),"Established local streets suppress only the decorative pool covering their corridor")
	var distant:=pool.duplicate();distant.at=Vector2(pool.at)+Vector2(80,0)
	check(not vegetation.occupied_pool(distant),"A separate pool in the surrounding countryside is preserved")
	nav.heat.clear()
	check(not vegetation.occupied_pool(pool),"An unbuilt empty plot does not globally remove wetlands")
	city.economy.buildings=[{"type":"field","x":20.,"z":-10.,"width":40.,"depth":32.,"ready":true,"hp":100.}]
	check(vegetation.occupied_pool(pool),"Cultivated field dimensions participate in pool overlap checks")
	vegetation.free();host.free()
	print("DECORATIVE_POOL_CLEARANCE ",checks," checks, ",failures," failures");quit(1 if failures else 0)
