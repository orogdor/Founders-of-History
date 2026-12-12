extends RefCounted
## Matching colour and displacement maps, authored in tools/envelope.
## Walls use metric UVs. Roof UVs run along a slope, not across the whole lot.
const ROOT := "res://assets/domestic/shell/"
const WALLS := {"mudbrick":"adobe","millBrick":"kiln","portBrick":"kiln","lappedPine":"clapboard"}
const COVERS := {"shingle":"shakes","norseShingle":"split","slate":"slate","roofplank":"boarding",
	"plank":"boarding","metalTrim":"standing","tile":"channel","earth":"rammed"}
const DEPTH := {"adobe":.025,"kiln":.016,"clapboard":.021,"shakes":.031,"split":.028,
	"slate":.018,"boarding":.014,"standing":.028,"channel":.051,"rammed":.013}
const HUES := ["fffdf3","edd2b5","d6d4ca","e6dcbf","ede4db","e8d1c4","dfddd8","f6f2d5"]
const SLATES := ["d6def3","f0e2e5","d5e0dc","d7d2c8","efe2f2","dcdce7","d6ebe2","decfe1"]
static var cache := {}

static func pigment(pattern:String,variation:int) -> StandardMaterial3D:
	var i := posmod(variation,HUES.size())
	var key := pattern+str(i)
	if cache.has(key):return cache[key]
	var finish := StandardMaterial3D.new()
	finish.resource_name="Envelope_"+pattern
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.albedo_color=Color(SLATES[i] if pattern=="slate" else HUES[i])
	finish.albedo_texture=load(ROOT+pattern+".png")
	finish.heightmap_texture=load(ROOT+pattern+"_height.png")
	finish.heightmap_enabled=true
	finish.heightmap_scale=float(DEPTH[pattern])*50.
	finish.heightmap_deep_parallax=false
	finish.set_meta("painted_depth",DEPTH[pattern])
	finish.set_meta("painted_roof",pattern in COVERS.values())
	finish.uv1_offset=Vector3(.171*i,0.,0.)
	finish.roughness=.91
	if pattern=="standing":
		finish.roughness=.72
		finish.set_meta("envelope_metal",true)
		finish.metallic=.26
	cache[key]=finish
	return finish
