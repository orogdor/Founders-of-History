extends RefCounted
const Boats=preload("res://scripts/period_ship_visuals.gd")
const Terrain=preload("res://scripts/detail_terrain.gd")
const Works=preload("res://scripts/quay_works.gd")
var stamp:=""
var frame:Node3D

func update(view:Node3D,city:Dictionary,age:int)->void:
	var queue:Array=city.get("training",[])
	var job:Dictionary=queue[0] if not queue.is_empty() else {}
	var yard:Dictionary=job.get("harbor",{})
	var next:=""
	var stage:=0
	if job.get("ship",false) and yard.has("x") and int(yard.c)==int(city.c) and int(yard.r)==int(city.r):
		stage=clampi(floori(3.*float(job.progress)/maxf(1.,float(job.total))),0,2)
		next="%s/%s/%s/%s/%s/%s" % [job.kind,yard.x,yard.z,stage,age,city.team]
	if stamp==next:return
	stamp=next
	if is_instance_valid(frame):frame.queue_free();frame=null
	if next.is_empty():return
	var origin:=Vector2(yard.x,yard.z)
	var length:=float({"fishing_boat":5.5,"dispatch":7.2,"warship":10.2,"ram_galley":11.4}.get(job.kind,9.2))
	# A dry slip straddles the high water mark. Shipyards may be up to 52 m
	# inland and the tidal shelf need not be deep enough to float a hull.
	var berth:=Vector2.INF
	var outward:=Vector2.ZERO
	var elevation:=0.
	var visual:PackedVector4Array=view.visual_heights if "visual_heights" in view else PackedVector4Array()
	for radius in range(9,58):
		for i in 32:
			var direction:=Vector2.RIGHT.rotated(TAU*float(i)/32.)
			var at:=origin+direction*float(radius)
			if absf(at.x)>112. or absf(at.y)>97.:continue
			if view.display_height(at.x,at.y)>=0.:continue
			if visual.size()==289 and Terrain.visual_sample(visual,at.x,at.y).w>=0.:continue
			var centre:=at-direction*minf(1.5,maxf(0.,radius-11.))
			var highest:=0.
			var clear:=true
			for z in [-.52,0.,.52]:
				for x in [-2.7,0.,2.7]:
					var corner:Vector2=centre+direction*length*float(z)+direction.orthogonal()*float(x)
					if absf(corner.x)>112. or absf(corner.y)>97.:
						clear=false
						break
					highest=maxf(highest,view.display_height(corner.x,corner.y))
			if not clear or highest>1.3:continue
			for b:Dictionary in city.get("economy",{}).get("buildings",[]):
				if b.get("virtual",false) or b.type=="harbor":continue
				if Vector2(b.x,b.z).distance_to(centre)<length*.5+4.:
					clear=false
					break
			if not clear:continue
			berth=centre;outward=direction;elevation=highest
			break
		if berth!=Vector2.INF:break
	if berth==Vector2.INF:return
	frame=Node3D.new();frame.name="ShipOnStocks";view.add_child(frame)
	frame.position=Vector3(berth.x,elevation+.46,berth.y);frame.rotation.y=atan2(outward.x,outward.y)
	var rack:=Works.new()
	var supports:=Node3D.new()
	supports.name="Slipway"
	frame.add_child(supports)
	for side in [-1,1]:
		var rail:=float(side)*length*.16
		rack.plank(Works.OAK,rail,-.23,0,.24,.21,length*1.03)
		for j in 4:
			var pos:=length*(j-1.5)*.291
			var xy:Vector2=berth+outward*pos-outward.orthogonal()*rail
			var drop:=maxf(.22,frame.position.y-view.display_height(xy.x,xy.y))
			rack.plank(Works.OAK,rail,-drop*.5,pos,.20,drop+.08,.20)
			rack.plank(Works.TIMBER,rail*.77,.20,pos,.14,.95,.18,-side*.52)
		for i in 3:rack.plank(Works.TIMBER,rail+side*(.18+i*.245),-.07,0,.233,.15,length*.96)
	for j in 9:rack.plank(Works.OAK,0,-.094,length*(j-4)*.111,length*.335,.17,.22)
	rack.finish(supports)
	if stage==2 and age in [1,2]:
		var model:=Node3D.new()
		frame.add_child(model)
		var marker=preload("res://scripts/world_marker_models.gd")
		marker.add_ship(model,job.kind,int(city.team),age,true)
		model.position.y=length*.085
		model.scale=Vector3.ONE*length/(float(marker.KEELS[job.kind])*.04)
		marker.animate_ship(model,{},0.)
		return
	if stage==2 and int(job.get("hullEra",0))>=5 and job.kind in ["dispatch","warship","ram_galley"]:
		# Use the rig paid for when the keel was laid. Older queued orders
		# have no hullEra and continue to use their existing generic hull.
		var vessel:=Boats.visual(job.kind,int(city.team),int(job.hullEra),1.)
		vessel.scale=Vector3.ONE*(length/30.)
		vessel.position=Vector3(0.,.76,-1.)*vessel.scale
		frame.add_child(vessel)
		return
	if stage==2:
		var model:=Node3D.new()
		frame.add_child(model)
		model.scale=Vector3.ONE*(length/14.0)
		Boats.hull(model,14.,2.5,1.45,clampi(age,1,6),1)
		return
	var beam:=length*.17
	var timber:=Boats.material(Color("907252"),"period_navalPlank",1)
	Boats.block(frame,Vector3.ZERO,Vector3(.14,.16,length),timber)
	for i in range(-3,4):
		var z:=i*length*.124
		var span:=beam*(1.-.061*i*i)
		for side:float in [-1.,1.]:
			Boats.spar(frame,Vector3(0,.04,z),Vector3(side*span,.64,z),.085,"8f6d46")
	if stage>=1:
		for side:float in [-1.,1.]:
			for i in range(-3,3):
				var a:=Vector3(side*beam*(1.-.061*i*i),.64,i*length*.124)
				var b:=Vector3(side*beam*(1.-.061*(i+1)*(i+1)),.64,(i+1)*length*.124)
				Boats.spar(frame,a,b,.12,"76573d")
		add_strakes(frame,length,beam)

# Fit longitudinal boards over the ribs. Leave one side partly open so the
# keel and the curved ribs remain visible while the ship is being planked.
static func add_strakes(parent:Node3D,length:float,beam:float)->void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint:=StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.roughness=.91
	surface.set_material(paint)
	for side:float in [-1.,1.]:
		for row in (4 if side>0. else 3):
			var color:Color=[Color("774229"),Color("af7142"),Color("884724"),Color("c58547")][row]
			for rib in range(-4,4):
				var corners:=PackedVector3Array()
				for step in [0,1]:
					var i:int=rib+step
					var span:=beam*(1.-.061*i*i)
					for offset in [.015,.98]:
						var u:float=(row+offset)*.25
						corners.append(Vector3(side*(span*u+.025),.005+u*.60+absf(i/4.)**6*.22,i*length*.124))
				for index in [0,2,1,1,2,3]:
					surface.set_color(color)
					surface.add_vertex(corners[index])
	surface.generate_normals()
	var hull:=MeshInstance3D.new()
	hull.name="Planking"
	hull.mesh=surface.commit()
	parent.add_child(hull)
