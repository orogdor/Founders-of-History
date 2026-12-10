extends SceneTree

const Guide=preload("res://scripts/build_placement_guide.gd")
const Nav=preload("res://scripts/local_navigation.gd")
var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures+=1
		push_error(what)

func wear(nav: LocalNavigation,x: int,z: int) -> void:
	nav.heat[str(nav.index(x,z))]=11.0

func _initialize() -> void:
	var building: Dictionary={"type":"warehouse","x":0.0,"z":0.0,"buildingRotationV228":PI/2.0}
	var face:=Guide.doorway(building,PI/2.0)
	check(absf(face.door.x-6.15)<.01 and absf(face.door.y)<.01 and face.front.is_equal_approx(Vector2.RIGHT),"rotated door points to the warehouse's actual public front")
	var custom:=Guide.doorway({"type":"house","x":0.0,"z":0.0,"accessEntry":{"x":-4.,"z":2.}},0.)
	check(custom.door.is_equal_approx(Vector2(-4,2)) and custom.front.x<-.8,"authored parcel gate wins over default orientation")
	var tower:=Guide.doorway({"type":"watchtower","x":5.0,"z":2.0,"woodFortTierV1757":Nav.FortProfile.TIMBER_SMALL,"buildingRotationV228":PI},PI)
	check(tower.door.y<1.0 and absf(tower.door.x-5.0)<.01,"attached tower guide identifies the public stair threshold")

	var nav:=Nav.new(-24,-24,49,49,func(x:int,z:int): return x!=10 or z>=3)
	wear(nav,13,0)
	var mask:=nav.mask.duplicate()
	var trail_revision:=nav.revision
	var path: Dictionary=Guide.connect_street(nav,building,face.door,face.front,[])
	check(path.approachable and not path.path.is_empty() and path.path[-1]==Vector2(13,0),"reachable road is selected across the side opening")
	var bent:=false
	for point: Vector2 in path.path:
		check(nav.is_open(point.x,point.y),"guide uses the real open nav cells")
		if point.x==10 and point.y>=3:bent=true
	check(bent,"guide detours rather than drawing a line through the wall")
	check(nav.mask==mask and nav.heat_last.is_empty() and nav.revision==trail_revision,"hovering never updates live navigation or traffic")

	var closed:=Nav.new(-24,-24,49,49,func(x:int,_z:int):return x!=10)
	wear(closed,13,0)
	var blocked:=Guide.connect_street(closed,building,face.door,face.front,[])
	check(blocked.approachable and blocked.path.is_empty(),"white-space access is not mislabelled as a connection to a disconnected street")

	var occupied:=Nav.new(-24,-24,49,49,func(_x:int,_z:int):return true)
	wear(occupied,0,0)
	check(Guide.connect_street(occupied,building,face.door,face.front,[]).path.is_empty(),"road inside the proposed footprint is not a valid connection")
	wear(occupied,14,0)
	var field: Dictionary={"type":"field","x":11.0,"z":0.0,"width":2.0,"depth":43.0}
	check(Guide.connect_street(occupied,building,face.door,face.front,[field]).path.is_empty(),"a field does not count as a public frontage corridor")
	var beyond:=Nav.new(-24,-24,49,49,func(_x:int,_z:int):return true)
	wear(beyond,23,0)
	check(Guide.connect_street(beyond,building,face.door,face.front,[]).path.is_empty(),"preview has a clear bounded range")
	var unreachable:=Nav.new(-24,-24,49,49,func(x:int,z:int):return not (x==6 and z==0))
	check(not Guide.connect_street(unreachable,building,face.door,face.front,[]).approachable,"an entrance blocked by real terrain is distinguished from no nearby street")
	var diagonal:=Nav.new(-12,-12,25,25,func(x:int,z:int):return Vector2i(x,z) in [Vector2i(0,0),Vector2i(1,1)])
	wear(diagonal,1,1)
	var gate:Dictionary={"type":"bridge","x":0.0,"z":0.0}
	check(Guide.connect_street(diagonal,gate,Vector2.ZERO,Vector2.DOWN,[]).path.is_empty(),"walks cannot cut diagonally between two solid corners")
	var rotated: Dictionary={"type":"warehouse","x":0.0,"z":0.0,"buildingRotationV228":PI/4.0}
	var rotated_face:=Guide.doorway(rotated,PI/4.0)
	wear(occupied,9,9)
	var rotated_route:=Guide.connect_street(occupied,rotated,rotated_face.door,rotated_face.front,[])
	var footprint: Dictionary=Nav.clearance(rotated)
	check(rotated_route.approachable and not rotated_route.path.is_empty(),"conservatively rotated clearance still finds a real public doorstep waypoint")
	for point: Vector2 in rotated_route.path:
		check(absf(point.x)>float(footprint.rx) or absf(point.y)>float(footprint.rz),"route never crosses the proposed rotated building")
	var hill:=func(x: float,z: float):return x*.041+z*.035
	var art:=Guide.guide_mesh(face.door,face.front,path.path,hill,PackedVector2Array(),false)
	check(art.get_surface_count()==1 and art.surface_get_array_len(0)>60,"arrow, path and landing ring are batched")
	for vertex: Vector3 in art.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		check(vertex.y>float(hill.call(vertex.x,vertex.z)),"all markers follow the terrain above the surface")
	print("BUILD_PLACEMENT_GUIDE failures=",failures)
	quit(failures)
