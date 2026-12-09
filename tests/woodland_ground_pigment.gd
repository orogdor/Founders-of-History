extends SceneTree
# The dry forest floor follows the very same stand potential used for trees.
# Mesh and Terrain3D must keep ground colour data without overwriting cliff data.
const Terrain=preload("res://scripts/detail_terrain.gd")
const Scatter=preload("res://scripts/forest_scatter.gd")
const Surface=preload("res://scripts/terrain_surface.gd")
const G=preload("res://scripts/campaign_grid.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:
		printerr("FAIL: ",label);failures+=1
func _initialize()->void:
	var at:=Vector2i(86,140)
	var field:=Terrain.stand_field(at.x,at.y,12345)
	var east:=Terrain.stand_field(at.x+1,at.y,12345)
	var south:=Terrain.stand_field(at.x,at.y+1,12345)
	var seam:=0.;var source_delta:=0.;var corner:=G.center(at.x,at.y)-Vector2(25.,25.)
	for j in 17:
		seam=maxf(seam,absf(field[j*17+16]-east[j*17]))
		seam=maxf(seam,absf(field[16*17+j]-south[j]))
		for i in 17:
			source_delta=maxf(source_delta,absf(field[j*17+i]-Scatter.stand_at(corner+Vector2(i,j)*(50./16.),12345)))
	var h:=[];h.resize(81);h.fill(6.)
	var v:=PackedVector4Array();v.resize(289);v.fill(Vector4(3.2,.17,6.,3.2))
	var face:=PackedFloat32Array();face.resize(289);face.fill(.36)
	var arrays:=Terrain.build_mesh(h,Vector2.ZERO,v,face,field).surface_get_arrays(0)
	var pos:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var cols:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var packed_delta:=0.;var face_delta:=0.;var lo:=1.;var hi:=0.
	for k in pos.size():
		var p:=Vector2(pos[k].x,pos[k].z)
		var sample:=(p/Vector2(225.,195.)+Vector2(.5,.5))*16.
		var cell:=Vector2i(sample.round())
		if (Vector2(cell)-sample).length()>.0001:continue
		packed_delta=maxf(packed_delta,absf(cols[k].r-field[cell.y*17+cell.x]))
		face_delta=maxf(face_delta,absf(cols[k].a-.36))
		lo=minf(lo,cols[k].r);hi=maxf(hi,cols[k].r)
	var job:={"campaign":false,"bounds":Vector2(114.,99.),"spacing":1.,"tints":{Vector2i.ZERO:Color(.2,.3,.2,1.)},
		"meshes":[{"arrays":arrays,"offset":Vector2.ZERO}]}
	var maps:=Surface.rasterize(job)
	var origin:Vector2=maps.origin
	var center:Color=maps.attributes.get_pixel(-int(origin.x),-int(origin.y))
	check(seam<.000001 and source_delta<.000001,"Stand samples must use absolute common coordinates")
	check(packed_delta<.004 and face_delta<.004 and hi-lo>.29,"ArrayMesh canopy and existing face channels")
	check(absf(center.a-field[8*17+8])<.005 and absf(center.b-.36)<.005 and absf(center.r-3.2)<.01,"Terrain3D canopy, cliff and height channels")
	print("WOODLAND_GROUND_PIGMENT shared_edge=",seam," source=",source_delta," mesh_delta=",packed_delta," raster_center=",center.a," min=",lo," max=",hi," failures=",failures)
	quit(1 if failures else 0)
