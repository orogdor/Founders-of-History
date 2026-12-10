extends MeshInstance3D
## Vihm ja lumi detailvaates (ainult välimus).
##
## Sajab sama ilmakella järgi, mis juba juhib pilvisust (main.gd update_daylight): kui pilvi on
## palju, hakkab sadama. Kõrbes ei saja, külmas kliimas (lumi, tundra, taiga, lumised mäed) sajab
## lund. Sademed on üks võrk (kuni 2600 piiska/helvest) kaamera ümber; liigutab neid varjutaja
## (TIME), nii et protsessorit see ei koorma. Sademete tugevus läheb ka globaalseks
## varjutaja parameetriks `founders_rain`, millest vesi teeb vihmaringe.

const COUNT:=2600
const BOX:=Vector3(64.0,34.0,64.0)
const SHADER:=preload("res://scripts/weather_precipitation.gdshader")
const DRY:=["desert","mesa"]
const COLD:=["snow","snow_mountain","tundra","taiga"]

var amount:=0.0          # 0..1, sujuvalt muutuv
var snow:=0.0            # 0 = vihm, 1 = lumi
var material: ShaderMaterial

func _ready() -> void:
	mesh=build_mesh()
	material=ShaderMaterial.new();material.shader=SHADER
	material_override=material
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin=200.0
	visible=false

## Iga piisk on kaks kolmnurka; asukoht (0..1 kastis) ja juhuarv on tipu värvis/UV2-s.
static func build_mesh() -> ArrayMesh:
	var rng:=RandomNumberGenerator.new();rng.seed=73421
	var verts:=PackedVector3Array();var uv:=PackedVector2Array();var uv2:=PackedVector2Array();var colors:=PackedColorArray()
	var index:=PackedInt32Array()
	for i in COUNT:
		var spot:=Vector3(rng.randf(),rng.randf(),rng.randf())
		var r:=rng.randf()
		var base:=verts.size()
		for corner in [Vector2(-1,0),Vector2(1,0),Vector2(1,1),Vector2(-1,1)]:
			verts.append(spot);uv.append(corner);uv2.append(Vector2(r,float(i%7)/7.0))
			colors.append(Color(spot.x,spot.y,spot.z,r))
		index.append_array([base,base+1,base+2,base,base+2,base+3])
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_INDEX]=index
	var out:=ArrayMesh.new();out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	out.custom_aabb=AABB(-BOX,BOX*2.0)
	return out

## Sademete soov ilmast: raw = ilmakella toorväärtus (sama, millest tuleb pilvisus).
static func wanted(raw: float,biome: String) -> float:
	if biome in DRY or biome=="sea":return 0.0
	return smoothstep(.70,.88,raw)

## Uuendab sademeid igal kaadril. dt=0 (paus) peatab ka piisad.
func step(dt: float,raw: float,biome: String,camera: Camera3D,local_view: bool) -> void:
	var target:=wanted(raw,biome) if local_view else 0.0
	if OS.get_environment("FOH_RAIN")!="":target=1.0
	amount=move_toward(amount,target,dt*.12) if dt>0.0 else amount
	if OS.get_environment("FOH_RAIN")!="":amount=1.0
	snow=1.0 if biome in COLD else 0.0
	# maailmakaardil on maa kuiv kohe (sadu ise kahaneb sujuvalt, kui detailvaatesse naastakse)
	RenderingServer.global_shader_parameter_set(&"founders_rain",amount*(1.0-snow) if local_view else 0.0)
	visible=amount>0.01 and camera!=null and local_view
	if not visible:return
	# kast järgib kaamera vaatepunkti (maapinna lähedal), mitte kaamerat ennast kõrgel õhus
	var ahead:=camera.global_position-camera.global_basis.z*clampf(camera.global_position.y*.9,10.0,60.0)
	global_position=Vector3(ahead.x,maxf(ahead.y,0.0),ahead.z)-BOX*.5
	material.set_shader_parameter("box",BOX)
	material.set_shader_parameter("amount",amount)
	material.set_shader_parameter("snow",snow)
	material.set_shader_parameter("origin",global_position)
	if dt>0.0:material.set_shader_parameter("clock",float(material.get_shader_parameter("clock") if material.get_shader_parameter("clock")!=null else 0.0)+dt)
