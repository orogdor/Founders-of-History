extends SceneTree
const Parcels=preload("res://scripts/urban_building_parcels.gd")
var failures:=0
func _initialize()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=86415
	var neighbors:Array=[]
	for i in 420:
		var shape:String=["house","hall","lumber","well","hunter","farm"][i%6]
		neighbors.append({"type":shape,"x":rng.randf_range(-440.,440.),"z":rng.randf_range(-380.,380.),"hp":100,"buildingRotationV228":rng.randf_range(-PI,PI)})
	neighbors.append({"type":"hall","x":-112.49,"z":-97.49,"hp":100,"buildingRotationV228":.47})
	neighbors.append({"type":"hunter","x":1100.,"z":950.,"hp":100,"shellScale":[160.,1.,160.]})
	var queries:Array=[]
	for i in 420:
		queries.append({"type":"house","x":rng.randf_range(-455.,455.),"z":rng.randf_range(-390.,390.),"buildingRotationV228":rng.randf_range(-PI,PI)})
	# At grid corners, at the negative edge of a district and at a huge footprint
	# which cannot be indexed without a defensive bound.
	for p in [Vector2(-112.51,-97.51),Vector2(-67.50,-48.75),Vector2(112.50,97.50),Vector2(1100.,950.),Vector2(-1800.,-1800.)]:
		queries.append({"type":"house","x":p.x,"z":p.y})
	queries.append({"type":"hall","x":10.,"z":15.,"shellScale":[190.,1.,190.]})
	var expected:Array[bool]=[]
	var started:=Time.get_ticks_usec()
	var records:=Parcels.index(neighbors,0)
	for q:Dictionary in queries:expected.append(Parcels.available(q,0,records))
	var flat_us:=Time.get_ticks_usec()-started
	started=Time.get_ticks_usec()
	var zones:=Parcels.spatial_index(neighbors,0)
	for i in queries.size():
		if Parcels.available_in_zones(queries[i],0,zones)!=expected[i]:
			failures+=1
			push_error("Plot collision changed near a zone boundary: %s"%str(queries[i]))
	print("PROCEDURAL_PARCEL_ZONES ",queries.size()," failures=",failures," flat_us=",flat_us," zone_us=",Time.get_ticks_usec()-started)
	quit(0 if failures==0 else 1)
