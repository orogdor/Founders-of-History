extends RefCounted
## Insignia are derived from the sanitized kit, never a new material cost
## or combat statistic. Standard artwork reuses the skinned garment. A
## user-designed shell lives on the same garment and follows its rig.
const HelmetFront=preload("res://scripts/helmet_front.gd")
const ArmourForge=preload("res://scripts/armour_forge.gd")
const CREST_PAINT=preload("res://scripts/crest_paint.gdshader")
const DEVICES:=["","sun","wing","knot"]
const CRESTS:=["","sun","wing","ridge"]
const CACHE_LIMIT:=96
static var shapes: Dictionary={}
static var palettes: Dictionary={}

static func prepare(pieces: Dictionary,items: Dictionary,kit: Dictionary,age: int,team: Color) -> void:
	var badge:=str(kit.get("armour_mark",""))
	var crest:=str(kit.get("crest",""))
	var layered:=false
	var cape:=pieces.has("stone_fur_cape")
	for id: String in pieces:
		if items[id].slot in ["armor","cuirass"]:layered=true
	# A long greatcoat also covers the shirt: tuck it in so no corner shows.
	if pieces.has("ind_greatcoat"):layered=true
	for id: String in pieces:
		var slot:=str(items[id].slot)
		var fabric: Dictionary=pieces[id].f
		if layered and (slot in ["shirt","torso"] or id=="mil_camo_jacket"):
			fabric.armour_fit=7.
			continue
		if slot=="feet" and kit.has("legs"):
			fabric.leg_style=kit.legs
			fabric.leg_age=age
			fabric.leg_dye=preload("res://scripts/wardrobe_issue.gd").EDGE_COLOUR.get(kit.get("edging",""),"#"+team.to_html(false))
			continue
		if slot=="head":
			var front:=str(kit.get("helmet_front",""))
			var profile:=HelmetFront.clean(id,front,kit.get("forge_helmet",{}))
			if not profile.is_empty():
				fabric.forge_helmet=profile
				if not front in HelmetFront.options(id):front="open"
			if front in HelmetFront.options(id):
				fabric.helmet_front=front
				fabric.helmet_pattern=id
			fabric.armour_site=6 if id=="mil_great_helm" else (7 if id in ["stone_fur_hood","mil_mail_coif"] else 5)
			if id=="mod_cap":fabric.armour_site=9
			if not crest.is_empty() and profile.is_empty():fabric.crest=crest
			if fabric.armour_site==5:
				# Lift the front edge clear of the eyes. UV and bind remain local.
				fabric.armour_fit=.043 if id in ["mil_shako","mil_kepi","mil_kettle_hat","mil_felt_hat"] else .029
		elif slot in ["outer","torso","armor","cuirass"]:
			if badge.is_empty() and slot not in ["armor","cuirass"]:continue
			# Capes, mail and the jerkin can all be visible across the same
			# chest. Their shared bind-space coordinates keep the art aligned.
			fabric.armour_site=2 if slot in ["armor","cuirass"] else 1
			if age>=5:fabric.armour_site=3 if age==5 else 4
			if cape:fabric.armour_site=8
			if slot=="cuirass":fabric.armour_fit=2. if id=="mil_leather_cuirass" else 1.
			if not badge.is_empty():fabric.armour_mark=badge
		elif id in ["mil_team_sash","mil_crossbelts"]:
			fabric.armour_fit=4.
			if id=="mil_team_sash":
				fabric.armour_fit=3.
				if pieces.has("mil_plate_cuirass") or pieces.has("mil_bronze_cuirass") or pieces.has("mil_leather_cuirass"):
					fabric.armour_fit=5.
				elif pieces.has("mil_mail_hauberk") or pieces.has("mil_mail_shirt"):
					fabric.armour_fit=6.
			continue
		else:continue
		fabric.armour_age=age
		fabric.armour_dye=fabric.t1 if kit.has("edging") else "#"+team.to_html(false)
	ArmourForge.prepare(pieces,kit,age,team)

## Some catalogue masks place the carrier behind its jacket and leave
## holes in the shirt below a raised cuirass. Keep the existing undershirt
## surface intact for these fitted pairs. No extra draw per model.
static func layer_order(id: String,worn: Array) -> Array:
	if id=="mil_plate_carrier_male":return []
	if id in ["mil_team_tunic_male","mil_gambeson_male","mil_team_doublet_male"]:
		for plate: String in ["mil_bronze_cuirass_male","mil_plate_cuirass_male","mil_leather_cuirass_male"]:
			if worn.has(plate):
				var layers:=worn.duplicate()
				layers.erase(plate)
				return layers
	return worn

## The bake tests face centres, not the entire triangle. The last row
## of removed skin faces can consequently leave a saw-tooth gap at the
## sleeve. Keep a little overlap under military sleeves; no per-frame work.
## Keys use the same packed millimetres as Tailor.tri_key.
static func overlap_cuffs(ids: Array,hidden: Dictionary) -> void:
	var military:=false
	for id: String in ids:
		if id.begins_with("mil_"):
			military=true
			break
	if not military:return
	var extent:=0
	for key: int in hidden:
		extent=maxi(extent,absi((key & 8191)-4096))
	if extent<460:return
	var end:=682 if extent>=700 else 418
	for key: int in hidden.keys():
		if absi((key & 8191)-4096)>end:hidden.erase(key)

static func device(f: Dictionary) -> Vector4:
	# Negative means unadorned stock issue, never a saved crest ID.
	var crest: int=-1 if f.get("rank_and_file",false) else CRESTS.find(f.get("crest",""))
	return Vector4(f.armour_site,DEVICES.find(f.get("armour_mark","")),f.armour_age,crest)

static func pigment(c: Color) -> Vector3:
	return Vector3(c.r,c.g,c.b)

static func paint(f: Dictionary) -> ShaderMaterial:
	var mat:=str(f.mat)
	var finish:=int(f.get("surface",0))
	var age:=int(f.armour_age)
	var key:="%s/%s/%s/%s"%[mat,finish,age,f.armour_dye]
	if palettes.has(key):return palettes[key]
	var dye:=Color(str(f.armour_dye))
	var rim:=Color("f3bc61")
	var facing:=Color("8493a3")
	var sheen:=1.
	if mat=="bronze":
		facing=Color("ae7540");rim=Color("ffcf78")
	elif mat not in ["iron","steel"]:
		facing=Color("77503a");rim=Color("e9cf9f");sheen=.22
	if age>5:
		dye=dye.lerp(Color("6c7051"),.57)
		facing=Color("55573f");rim=Color("c4b998");sheen=.06
	if finish==2:facing=facing.lightened(.18)
	if finish==3:facing=facing.darkened(.46)
	var shader:=ShaderMaterial.new()
	shader.shader=CREST_PAINT
	shader.set_shader_parameter("cloth",pigment(dye))
	shader.set_shader_parameter("edging",pigment(rim))
	shader.set_shader_parameter("facing",pigment(facing))
	shader.set_shader_parameter("sheen",sheen)
	if palettes.size()>=CACHE_LIMIT:palettes.erase(palettes.keys()[0])
	palettes[key]=shader
	return shader

## A child lives and dies with this exact fitted cut. A dye change only
## rebinds its palette, including when a garment is retained by the tailor.
## An unskinned fitting stand gets a static version in the same bind pose.
static func fit(hat: MeshInstance3D,f: Dictionary) -> void:
	HelmetFront.fit(hat,f)
	var old:=hat.get_node_or_null("Crest") as MeshInstance3D
	var style:=str(f.get("crest",""))
	if style.is_empty() or not f.has("armour_site"):
		if old!=null:old.free()
		return
	var bind:=-1
	if hat.skin!=null:
		for i in hat.skin.get_bind_count():
			if str(hat.skin.get_bind_name(i)).to_lower()=="head":
				bind=i;break
		if bind<0:return
	var age:=int(f.armour_age)
	var bounds:=hat.mesh.get_aabb()
	var key:="%d/%s/%d/%d/%d"%[bind,style,age,int(f.armour_site),roundi(bounds.end.y*1000)]
	if not shapes.has(key):
		var relief:=new()
		relief.draw_crest(style,age,int(f.armour_site),bounds.end.y)
		if shapes.size()>=CACHE_LIMIT:shapes.erase(shapes.keys()[0])
		shapes[key]=relief.bake(bind)
	if old==null:
		old=MeshInstance3D.new()
		old.name="Crest"
		if bind>=0:
			old.skin=hat.skin
			old.skeleton=NodePath("../..")
		old.visibility_range_end=hat.visibility_range_end
		old.visibility_range_end_margin=hat.visibility_range_end_margin
		hat.add_child(old)
	old.mesh=shapes[key]
	old.material_override=paint(f)

# Small faceted ornaments. The three channels weight the unit dye, the
# warm edge, and the base facing colour respectively; no per-team meshes.
const DYE:=Color(.90,.02,.0)
const GOLD:=Color(.0,.97,.0)
const PLATE:=Color(.03,.0,.86)
const SHADOW:=Color(.09,.0,.21)
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var pigments:=PackedColorArray()

func tri(a: Vector3,b: Vector3,c: Vector3,ink: Color) -> void:
	var n:=(c-a).cross(b-a).normalized()
	vertices.append(a);vertices.append(b);vertices.append(c)
	normals.append(n);normals.append(n);normals.append(n)
	pigments.append(ink);pigments.append(ink);pigments.append(ink)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,ink: Color) -> void:
	tri(a,b,c,ink);tri(a,c,d,ink)

func bake(bind: int) -> ArrayMesh:
	var a: Array=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_COLOR]=pigments
	if bind>=0:
		var joints:=PackedInt32Array()
		var weights:=PackedFloat32Array()
		joints.resize(4*vertices.size())
		weights.resize(4*vertices.size())
		for i in vertices.size():
			joints[i*4]=bind;weights[i*4]=1.
		a[Mesh.ARRAY_BONES]=joints
		a[Mesh.ARRAY_WEIGHTS]=weights
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return mesh

func boss(center: Vector3,x: Vector3,y: Vector3,depth: Vector3) -> void:
	for i in 8:
		var u:=float(i)*TAU/8.
		var v:=float(i+1)*TAU/8.
		var a:=x*cos(u)+y*sin(u)
		var b:=x*cos(v)+y*sin(v)
		quad(center+a,center+b,center+b*.72+depth*.4,center+a*.72+depth*.4,GOLD)
		tri(center+a*.72+depth*.4,center+b*.72+depth*.4,center+depth,DYE if i<4 else DYE*.70)

func feather(base: Vector3,tip: Vector3,side: Vector3,relief: Vector3,ink: Color) -> void:
	var mid:=base.lerp(tip,.47)
	var l:=mid+side
	var r:=mid-side
	var crown:=mid+relief
	tri(base,l,crown,ink*.82);tri(base,crown,r,ink*.51)
	tri(l,tip,crown,ink);tri(crown,tip,r,ink*.67)
	tri(l,base,tip,ink*.55);tri(base,r,tip,ink*.32)
	var glint:=crown.lerp(l,.19)+relief*.095
	tri(base,crown,glint,GOLD*.78);tri(glint,crown,tip,GOLD)

func draw_crest(style: String,age: int,site: int,top: float) -> void:
	# A shako bears a cockade; later helmets use a small cloth patch rather
	# than the raising of a ceremonial crest above the cap.
	if age>=5:
		var badge:=Vector3(0,1.81 if age==5 else 1.792,.14 if age==5 else .124)
		if site==9:badge=Vector3(0,1.81,.148)
		var size:=.033 if age==5 else .024
		boss(badge,Vector3.RIGHT*size,Vector3.UP*size,Vector3.BACK*.011)
		if style=="wing":
			for s in [-1.,1.]:
				feather(badge, badge+Vector3(s*.072,.027,-.022),Vector3.UP*.014,Vector3.BACK*.009,GOLD)
		elif style=="ridge":
			feather(badge-Vector3.UP*.035,badge+Vector3.UP*.067,Vector3.RIGHT*.016,Vector3.BACK*.012,GOLD)
		return
	var scale:float=[.56,.90,.74,.72,.69][age]
	if style=="sun":
		var base:=Vector3(0,top-.033,.006)
		for j in range(-4,5):
			var angle:=j*.285
			var axis:=Vector3(sin(angle),cos(angle),-.18)
			var side:=Vector3(cos(angle),-sin(angle),0)
			feather(base,base+axis*scale*(.18 if j%2==0 else .154),side*.029*scale,Vector3.BACK*.019,GOLD if j%2 else DYE)
		boss(base+Vector3(0,.046,.023),Vector3.RIGHT*.034*scale,Vector3.UP*.034*scale,Vector3.BACK*.014)
	elif style=="wing":
		for s in [-1.,1.]:
			var start:=Vector3(s*(.12 if site==6 else .106),1.759,.016)
			for i in 4:
				var tip:=start+Vector3(s*(.054+.017*i),.181-.037*i,-.085-.028*i)*scale
				var side:=Vector3(s*.019,-.015,-.026)*scale
				feather(start,tip,side,Vector3(s*.019,-.002,.013),GOLD if i==0 else DYE)
			boss(start+Vector3(s*.012,0,0),Vector3.BACK*.033,Vector3.UP*.033,Vector3.RIGHT*s*.014)
	else:
		ridge(top,scale,age,site)

func ridge(top: float,size: float,age: int,site: int) -> void:
	# Two swept curves describe the silhouette; a wide lip and alternating
	# dipped panels stay readable even in the frontal view.
	var old: Array=[]
	for i in 13:
		var t:=float(i)/12.
		var a:=t*PI
		var path_z:=.097-.235*t
		if site==7:path_z-=.052*(1.-t)
		var base:=Vector3(0,top-.105+.080*sin(a),path_z)
		var flare:float=[.009,.028,.021,.022,.023][age] if i%2 else 0.
		var cap:=Vector3(0,top-.057+(.167+flare)*sin(a)*size-.042*t,.092-.309*t-flare)
		var lean:float=.012*sin(2.*a)*size
		cap.x+=lean
		if site==7:cap.z-=.054*(1.-t)
		var width:=Vector3.RIGHT*(.024-.011*t)*size
		var p: Array[Vector3]=[base-width*.58,base+width*.58,base.lerp(cap,.24)+width,base.lerp(cap,.92)+width,cap+width*.55,cap-width*.55,base.lerp(cap,.92)-width,base.lerp(cap,.24)-width]
		if i>0:
			var ink:=DYE*(.63+.37*sin(a)) if i%2 else DYE*.62
			for j in 8:
				var next:=(j+1)%8
				var fill:=ink if j in [2,6] else (GOLD*.74 if j in [1,7] and age>0 else (SHADOW if j==0 else ink*.91+GOLD*.09))
				quad(old[j],old[next],p[next],p[j],fill)
		if i==0 or i==12:
			for j in range(1,7):tri(p[0],p[j],p[j+1],DYE if j in [2,3,4,5] else GOLD)
		old=p
