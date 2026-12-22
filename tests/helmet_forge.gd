extends SceneTree
## Runs without a window. With a rendering server this also decodes the real
## distant index buffer and checks that it references the same skinned surface.
const Front=preload("res://scripts/helmet_front.gd")
const Forge=preload("res://scripts/helmet_forge.gd")
const GREAT:="mil_great_helm"
const RIVETED:="mil_iron_riveted_helm"
var checks:=0
var failures:=0
var models:=0
var lod_count:=0
var peak_faces:=0
var peak_lod:=0

func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=24:printerr("FAIL: ",what)

func contact(mesh:Mesh,x:float,y:float)->bool:
	var v:=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=v[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=v[Mesh.ARRAY_INDEX]
	for i in range(0,ids.size(),3):
		var a:=pts[ids[i]];var b:=pts[ids[i+1]];var c:=pts[ids[i+2]]
		if maxf(maxf(a.z,b.z),c.z)<.06:continue
		if minf(minf(a.y,b.y),c.y)>y or maxf(maxf(a.y,b.y),c.y)<y:continue
		var point:Variant=Geometry3D.ray_intersects_triangle(Vector3(x,y,.4),Vector3.FORWARD,a,b,c)
		if point!=null and point.z>.06:return true
	return false

func validate(mesh:ArrayMesh,tag:String,full:bool)->void:
	models+=1
	var data:=mesh.surface_get_arrays(0)
	var pts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var ids:PackedInt32Array=data[Mesh.ARRAY_INDEX]
	var joint:PackedInt32Array=data[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
	var lod:=int(mesh.get_meta("helmet_far_faces"))
	peak_faces=maxi(peak_faces,ids.size()/3);peak_lod=maxi(peak_lod,lod)
	check(mesh.get_surface_count()==1 and mesh.get_aabb().has_volume(),tag+" one fitted surface")
	check(ids.size()/3<6550 and lod<ids.size()/3 and lod>60 and lod<740,tag+" detailed and distant budgets")
	check(pts.size()==n.size() and pts.size()<65535,tag+" normals and short indices")
	var intact:=true
	for i in range(0,pts.size(),1 if full else 47):
		if not pts[i].is_finite() or not n[i].is_finite() or absf(n[i].length()-1.)>.003 or joint[4*i]!=7 or weights[4*i]<.999:
			intact=false
			break
	check(intact,tag+" finite normals and Head weights")
	if not full:return
	var healthy:=true
	for i in range(0,ids.size(),3):
		var a:=pts[ids[i]];var b:=pts[ids[i+1]];var c:=pts[ids[i+2]]
		if (b-a).cross(c-a).length_squared()<1e-18:
			healthy=false;break
	check(healthy,tag+" no collapsed faces")
	var raw:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
	if raw.is_empty():return
	check(raw.get("lods",[]).size()==1,tag+" actual reduced surface")
	if raw.get("lods",[]).is_empty():return
	var bytes:PackedByteArray=raw.lods[0].index_data
	var expected:=lod*3*2
	check(bytes.size()==expected,tag+" renderer receives the recorded distant triangles")
	healthy=true
	for i in range(0,bytes.size(),2):
		var at:=bytes.decode_u16(i)
		if at>=pts.size() or joint[at*4]!=7:
			healthy=false;break
	check(healthy,tag+" far silhouette bound to the same head")
	lod_count+=1

func fingerprint(detail:Dictionary,form:="hex")->int:
	var m:=Front.build(GREAT,form,7,detail)
	var a:=m.surface_get_arrays(0)
	return hash([a[Mesh.ARRAY_VERTEX],a[Mesh.ARRAY_COLOR]])


func local_hash(mesh:Mesh,sides_only:bool)->int:
	var pts:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var selection:=PackedVector3Array()
	for p in pts:
		if (absf(p.x)>.15 if sides_only else (p.y>1.972 and absf(p.x)<.14)):selection.append(p)
	return hash(selection)

func new_detail_checks()->void:
	var blank:={"crown":"dome"}
	check(not Front.clean("mil_bronze_helmet","aegis",{"nape":"mail"}).has("nape"),"Bronze cuts cannot use the mail curtain")
	check(Front.clean(RIVETED,"arched",{"nape":"mail"}).nape=="mail","Riveted iron accepts mail")
	check(Front.clean(GREAT,"arched",{"brow":"lost","wear":"2","nape":false,"crest_dye":"team","trim_tone":"platinum","side_angle":50}).is_empty(),"Reject invalid and hidden detail selectors")
	check(Front.clean(GREAT,"arched",{"sides":"none","ornament":"antlers","angle":22,"side_size":90}).is_empty(),"Clear legacy single-slot horns")
	check(Front.clean(GREAT,"arched",{"sides":"none","ornament":"plume","size":43,"side_shift":15})=={"ornament":"plume","size":43},"Clear sides without losing crest")
	check(Front.clean(GREAT,"arched",{"sides":"horns","side_shift":-3,"side_angle":333,"side_size":.51})=={"sides":"horns","side_shift":0,"side_angle":100,"side_size":1},"Clamp independent side controls")
	var legacy:={"ornament":"horns","size":92,"angle":28,"ornament_shift":73}
	var explicit:={"sides":"horns","side_size":92,"side_angle":28,"side_shift":73}
	check(fingerprint(legacy)==fingerprint(explicit),"Legacy ornaments retain their old pose")
	var paired:={"ornament":"plume","sides":"horns","size":98,"angle":57,"side_size":65,"side_angle":27,"side_shift":45}
	var both:=Front.build(GREAT,"hex",7,paired)
	for key:String in ["side_size","side_angle","side_shift","size","angle","ornament_shift"]:
		var altered:=paired.duplicate()
		altered[key]=9
		var other:=Front.build(GREAT,"hex",7,altered)
		var is_side:=key.begins_with("side_")
		check(local_hash(both,is_side)!=local_hash(other,is_side),key+" moves the selected attachment")
		check(local_hash(both,not is_side)==local_hash(other,not is_side),key+" leaves the other attachment in place")
	for field:String in ["brow","nape"]:
		var unique:={}
		var values: Array=Front.BROW_LABELS.keys() if field=="brow" else Front.nape_options(GREAT)
		for value:String in values:
			var raw:=blank.duplicate()
			raw[field]=value
			var h:=fingerprint(raw)
			check(not unique.has(h),field+" has distinct silhouette or relief for "+value)
			unique[h]=value
	var palette:={"ornament":"tail","sides":"ram","ornament_finish":"metal","crest_dye":"brick","brow":"rope","wear":0,"trim_tone":"metal"}
	var edited:=palette.duplicate();edited.crest_dye="ochre";edited.wear=100;edited.trim_tone="brass"
	check(Front.build(GREAT,"bellows",7,palette)==Front.build(GREAT,"bellows",7,edited),"Paint edits do not rebuild geometry")
	var first:=Front.paint({"mat":"steel","forge_helmet":palette})
	var next:=Front.paint({"mat":"steel","forge_helmet":edited})
	for uniform_name:String in ["fibres","wear","edging"]:
		check(first.get_shader_parameter(uniform_name)!=next.get_shader_parameter(uniform_name),"Independent paint "+uniform_name)
	check(first.get_shader_parameter("facing")==next.get_shader_parameter("facing"),"Edge, crest and wear never upgrade the base material")
	for heading:String in ["attic","fluted","sugarloaf","lobster"]:
		var cut:="mil_bronze_helmet" if heading=="attic" else RIVETED if heading=="fluted" else GREAT if heading=="sugarloaf" else "mil_morion"
		var front:="aegis" if heading=="attic" else "arched" if heading=="fluted" else "bellows" if heading=="sugarloaf" else "cheeks"
		var detail:={"crown":heading,"ornament":"tail","sides":"fins","crest_dye":"brick","side_size":32,"angle":65,"brow":"raven","nape":"lames"}
		var mesh:=Front.build(cut,front,7,detail)
		validate(mesh,heading+" fully decorated",true)
		check(Front.clean(cut,front,JSON.parse_string(JSON.stringify(detail)))==detail,heading+" stable JSON")
	# Dense combinations exercise all parts of the single-draw budget.
	for brow:String in Front.BROW_LABELS:
		var detail:={"crown":"segmented","ornament":"brush","sides":"ram","grille":"dots","size":100,"nape":"scales","brow":brow}
		validate(Front.build(GREAT,"bellows",7,detail),"Dense "+brow,true)

func _initialize()->void:
	# This checks the workshop and cuts of the later ages; the new ones are in heritage_attire.gd.
	load("res://scripts/attire.gd").enabled=false
	new_detail_checks()
	var invalid:={"crown":"platinum","height":INF,"width":NAN,"neck":"2","unknown":99,"ornament":"dragon","side_layout":"left","size":98,"opening":88}
	check(Front.clean(GREAT,"open",invalid).is_empty(),"Reject bad data and inactive controls")
	check(Front.clean("stone_fur_hood","open",{"sides":"ram"}).is_empty(),"No metal on a cloth hood")
	check(Front.clean("mil_bronze_helmet","open",{"crown":"barrel"}).is_empty(),"No steel-only shape on a bronze helmet")
	check(Front.clean(GREAT,"slit",{"spacing":20}).is_empty(),"No spacing on a single opening")
	check(Front.clean(RIVETED,"nasal",{"grille":"dots"}).is_empty(),"No decorative grille without a long mask")
	check(Front.clean(GREAT,"hex",{"width":-250,"height":135,"tilt":46.9})=={"width":0,"height":100,"tilt":47},"Clamp numeric inputs")
	check(Front.build("stone_fur_hood","paired",7)==null,"No incompatible prop")
	var tainted:=Front.clean(GREAT,"paired",{"ornament":"horns","sides":"ram","angle":0})
	check(not tainted.has("sides"),"No duplicate mythic attachment")
	var full:={"crown":"bascinet","ornament":"plume","sides":"horns","size":73,"angle":28,"ornament_finish":"gilt","opening":25,"v_opening":38,"rounding":55}
	var safe:=Front.clean(GREAT,"hex",full)
	check(Front.clean(GREAT,"hex",JSON.parse_string(JSON.stringify(safe)))==safe,"Stable JSON round trip")
	var head:=Front.build(GREAT,"hex",7,safe)
	check(head==Front.build(GREAT,"hex",7,safe),"Repeated wearer shares mesh")
	var recoloured:=safe.duplicate();recoloured.polish=27;recoloured.metal_tone="warm"
	check(head==Front.build(GREAT,"hex",7,recoloured),"Tint and shine reuse geometry")
	check(Front.paint({"mat":"steel","forge_helmet":safe})!=Front.paint({"mat":"steel","forge_helmet":recoloured}),"Polish and tint update visible material")
	check(Front.paint({"mat":"steel","helmet_pattern":RIVETED})==Front.paint({"mat":"iron"}),"Iron Age design never renders as steel")
	for key:String in ["height","width","sweep","neck","opening","v_opening","eye_level","spacing","tilt","rounding","size","angle","ornament_shift"]:
		var left:=full.duplicate();var right:=full.duplicate()
		left[key]=0;right[key]=100
		check(fingerprint(left)!=fingerprint(right),key+" moves actual vertices")
	check(fingerprint({"bevor":0})!=fingerprint({"bevor":100}),"Chin length alters the fitted mask")
	check(fingerprint({"nose_drop":0},"nasal")!=fingerprint({"nose_drop":100},"nasal"),"Nasal length alters the fitted mask")
	check(Front.clean(GREAT,"open",{"nose_drop":24,"bevor":82}).is_empty(),"No dormant face sliders on an open style")
	var bare:=Front.build(GREAT,"paired",7,{"grille":"plain"})
	for grille:String in ["bars","dots","diamond"]:
		var custom:=Front.build(GREAT,"paired",7,{"grille":grille})
		check(contact(bare,.038,1.632) and not contact(custom,.038,1.632),grille+" real grille aperture")
	var slit:=Front.build(GREAT,"slit",7,{"opening":40})
	check(not contact(slit,0.,1.6965),"Single slit has no bridge")
	var pair:=Front.build(GREAT,"paired",7,{"opening":40})
	check(contact(pair,0.,1.6965),"Paired openings retain the bridge")
	check(contact(Front.build(GREAT,"paired",7,{"opening":0}),.065,1.697) and not contact(Front.build(GREAT,"paired",7,{"opening":100}),.065,1.697),"Wider opening exposes a wider real sightline")
	check(contact(Front.build(GREAT,"paired",7,{"v_opening":0}),.040,1.707) and not contact(Front.build(GREAT,"paired",7,{"v_opening":100}),.040,1.707),"Taller opening exposes a taller real sightline")
	for crown:String in Front.CROWN_LABELS:
		for edge:int in [0,100]:
			var f:=Forge.new()
			var anchor:=0.
			var shifted:=true
			for val:int in [0,25,50,75,100]:
				f.configure(crown,"open",{"ornament":"plume","ornament_shift":val,"sweep":edge})
				var next:=f.ornament_origin().z
				if val>0 and next<anchor+.0004:shifted=false
				anchor=next
			check(shifted,crown+" crest stays supported and travels smoothly along the crown")
	for cut:String in Front.FORMS:
		var count:=0
		for crown:String in Front.crowns(cut):
			for form:String in Front.options(cut):
				var tag:=cut+"/"+crown+"/"+form
				var detail:={"crown":crown}
				var m:=Front.build(cut,form,7,detail)
				check(m.get_meta("helmet_crown")==crown and m.get_meta("helmet_form")==form,tag+" pieces are independent")
				validate(m,tag,count==0)
				var anchors:=Front.handles(cut,form,detail)
				check(anchors.has("opening")==bool(form in Front.EYES),tag+" eye guides match actual cut")
				if form in Front.EYES:
					check(not contact(m,.036,1.6965) and not contact(m,-.036,1.6965),tag+" both eye lines are clear")
				count+=1
	for form:String in Front.EYES:
		var cut:="mil_bronze_helmet" if form=="corinthian" else GREAT
		for edge:int in [0,100]:
			for tilt:int in [0,100]:
				var custom:={"width":0,"opening":0,"rounding":100,"spacing":100,"v_opening":0,"eye_level":edge,"tilt":tilt}
				var shell:=Front.build(cut,form,7,custom)
				check(not contact(shell,.035,1.6965) and not contact(shell,-.035,1.6965),form+" eye line survives extreme tilt and height "+str(edge)+"/"+str(tilt))
	for side:String in Front.MYTHIC:
		for layout:String in Front.SIDE_LABELS:
			var opts:={"crown":"dome","sides":side,"side_layout":layout,"ornament":"plume","size":83}
			var built:=Front.build(GREAT,"hex",7,opts)
			validate(built,side+"/"+layout,true)
			var box:=built.get_aabb()
			check((box.position.x<-.145)==(layout!="left") and (box.end.x>.145)==(layout!="right"),side+" on requested side: "+layout)
	for crest:String in ["ridge","plume","brush","transverse"]:
		for at:int in [0,100]:
			var args:={"height":at,"width":at,"sweep":at,"opening":at,"v_opening":at,"eye_level":at,"tilt":at,"spacing":at,"rounding":at,"neck":at,"crown":"segmented","ornament":crest,"sides":"antlers","grille":"dots","size":at,"angle":at,"ornament_shift":at}
			validate(Front.build(GREAT,"beak",7,args),crest+str(at),true)
	check(Front.meshes.size()<=Front.CACHE_LIMIT,"Slider scrubbing does not retain every frame")
	print("HELMET_FORGE checks=",checks," models=",models," rendering_lods=",lod_count," peak=",peak_faces,"/",peak_lod," failures=",failures)
	quit(0 if failures==0 else 1)
