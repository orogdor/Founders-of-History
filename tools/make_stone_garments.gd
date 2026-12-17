extends SceneTree
## Builds the Stone Age garments that are cut straight from the male body:
## a short hide jerkin with a fringed hem, hide trousers, a fur mantle and a
## hide belt. Each piece copies the body's own bone weights, so it bends
## exactly like the skin under it. Writes the skinned scenes next to the
## other fitted pieces and prints the body-hiding masks for fitted/male.json.
##   godot --headless --path . --script res://tools/make_stone_garments.gd
const Factory=preload("res://scripts/human_factory.gd")
const Rig=preload("res://scripts/human_rig.gd")
const OUT:="res://assets/people/hc/tailor/fitted/"

var V: PackedVector3Array
var N: PackedVector3Array
var I: PackedInt32Array
var B: PackedInt32Array
var W: PackedFloat32Array

func _initialize() -> void:
	var model: Node3D=Factory.create("man",0,"",1,0,"spearman","standard","standard",{})
	root.add_child(model)
	var sk:=Rig.find_skeleton(model)
	var body: MeshInstance3D=null
	for c in sk.get_children():
		if str(c.name)=="Body":body=c
	var arr:=body.mesh.surface_get_arrays(0)
	V=arr[Mesh.ARRAY_VERTEX];N=arr[Mesh.ARRAY_NORMAL];I=arr[Mesh.ARRAY_INDEX]
	B=arr[Mesh.ARRAY_BONES];W=arr[Mesh.ARRAY_WEIGHTS]
	var masks:={}
	masks.stone_hide_jerkin=make("stone_hide_jerkin",body.skin,
		func(p: Vector3) -> bool:
			var ax:=absf(p.x)
			if p.y>1.475 and ax<.11:return false
			if p.y>1.40 and ax<.075 and p.z>.02:return false
			if ax<.205:return p.y>.905 and p.y<1.50
			return ax<.335 and p.y>1.355,
		.011,{"fringe":.085,"hem_below":.99,"loose":.016,"loose_from":1.12,"loose_to":.93})
	masks.stone_hide_trousers=make("stone_hide_trousers",body.skin,
		func(p: Vector3) -> bool:return p.y>.115 and p.y<1.005 and absf(p.x)<.26,
		.011,{"flare":.006,"loose":.006,"loose_from":.6,"loose_to":.2})
	masks.stone_fur_mantle=make("stone_fur_mantle",body.skin,
		func(p: Vector3) -> bool:
			var ax:=absf(p.x)
			if p.y>1.49 and ax<.085:return false
			if ax<.215:return p.y>(1.315 if p.z<0. else 1.385)
			return ax<.30 and p.y>1.405,
		.048,{"jag":.045,"double":true})
	masks.stone_hide_belt=make("stone_hide_belt",body.skin,
		func(p: Vector3) -> bool:return p.y>1.035 and p.y<1.095 and absf(p.x)<.26,
		.030,{"no_hide":true,"smooth":2})
	var f:=FileAccess.open("res://tools/stone_garments_masks.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(masks,"\t"))
	f.close()
	print("STONE_GARMENTS ",masks.keys())
	quit()

## Copies the body triangles whose three corners pass `keep`, pushed out
## along the skin normal by `offset`, and adds hem details.
func make(id: String,skin: Skin,keep: Callable,offset: float,opts: Dictionary) -> String:
	var chosen:=PackedInt32Array()
	for t in range(0,I.size(),3):
		if keep.call(V[I[t]]) and keep.call(V[I[t+1]]) and keep.call(V[I[t+2]]):chosen.append_array([I[t],I[t+1],I[t+2]])
	# Boundary edges (used by one chosen triangle) and distance to them.
	var uses:={}
	for t in range(0,chosen.size(),3):
		for k in 3:
			var a:=chosen[t+k];var b:=chosen[t+(k+1)%3]
			var e:=Vector2i(mini(a,b),maxi(a,b))
			uses[e]=int(uses.get(e,0))+1
	var boundary:=[]
	var near:={}
	for e: Vector2i in uses:
		if int(uses[e])==1:boundary.append(e);near[e.x]=0.;near[e.y]=0.
	var dist:=edge_distance(chosen,near)
	var map:={}
	var pos:=PackedVector3Array();var nor:=PackedVector3Array();var uv:=PackedVector2Array();var uv2:=PackedVector2Array()
	var col:=PackedColorArray();var bones:=PackedInt32Array();var weights:=PackedFloat32Array();var idx:=PackedInt32Array()
	var add_vertex:=func(src: int,p: Vector3,n: Vector3,d: float) -> int:
		pos.append(p);nor.append(n)
		uv.append(Vector2(atan2(p.x,p.z)*.16 if absf(p.x)<.22 else p.x,p.y))
		uv2.append(Vector2(10.+minf(d,.3),p.x+p.z))
		col.append(Color(0,.5,.5,.5))
		for k in 4:bones.append(B[src*4+k]);weights.append(W[src*4+k])
		return pos.size()-1
	for t in range(0,chosen.size(),3):
		for k in 3:
			var src:=chosen[t+k]
			if not map.has(src):
				var p:=V[src]+N[src]*offset
				var d:=float(dist.get(src,.3))
				# Fur hangs in uneven locks at the lower edge.
				if opts.has("jag") and d<.001 and p.y<1.47:
					p.y-=float(opts.jag)*(.35+.65*absf(sin(float(src)*12.9898)))
				if opts.has("flare") and d<.001 and p.y<.2:p+=N[src]*float(opts.flare)
				map[src]=add_vertex.call(src,p,N[src],d)
			idx.append(map[src])
	smooth(chosen,map,pos,nor,offset,int(opts.get("smooth",4)),float(opts.get("loose",0.)),float(opts.get("loose_from",0.)),float(opts.get("loose_to",0.)))
	# Reverse the winding to face outward, matching the body triangles.
	if opts.get("double",false):
		var inner:={}
		var count:=idx.size()
		for t in range(0,count,3):
			for k in [0,2,1]:
				var outer: int=idx[t+k]
				if not inner.has(outer):
					var src:=-1
					for s in map:
						if map[s]==outer:src=s;break
					var p:=pos[outer]-nor[outer]*(offset*.55)
					inner[outer]=add_vertex.call(src,p,-nor[outer],float(dist.get(src,.3)))
				idx.append(inner[outer])
	if opts.has("fringe"):fringe(boundary,map,pos,nor,uv,uv2,col,bones,weights,idx,float(opts.fringe),float(opts.hem_below))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pos;arrays[Mesh.ARRAY_NORMAL]=nor;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_TEX_UV2]=uv2
	arrays[Mesh.ARRAY_COLOR]=col;arrays[Mesh.ARRAY_BONES]=bones;arrays[Mesh.ARRAY_WEIGHTS]=weights;arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,StandardMaterial3D.new())
	var mi:=MeshInstance3D.new()
	mi.name=id;mi.mesh=mesh;mi.skin=skin
	var holder:=Node3D.new();holder.name=id
	holder.add_child(mi);mi.owner=holder
	var scene:=PackedScene.new();scene.pack(holder)
	ResourceSaver.save(scene,OUT+id+"_male.scn")
	holder.free()
	if opts.get("no_hide",false):return ""
	# Hide the body triangles this piece covers (same keys as Tailor.tri_key).
	var raw:=PackedByteArray()
	for t in range(0,chosen.size(),3):
		var c:=(V[chosen[t]]+V[chosen[t+1]]+V[chosen[t+2]])/3.
		var bytes:=PackedByteArray();bytes.resize(6)
		bytes.encode_s16(0,roundi(c.x*1000.));bytes.encode_s16(2,roundi(c.y*1000.));bytes.encode_s16(4,roundi(c.z*1000.))
		raw.append_array(bytes)
	print(id," triangles=",chosen.size()/3," vertices=",pos.size())
	return Marshalls.raw_to_base64(raw)

func smooth(chosen: PackedInt32Array,map: Dictionary,pos: PackedVector3Array,nor: PackedVector3Array,offset: float,rounds: int,loose: float,loose_from: float,loose_to: float) -> void:
	var links:={}
	for t in range(0,chosen.size(),3):
		for k in 3:
			var a:=chosen[t+k];var b:=chosen[t+(k+1)%3]
			if not links.has(a):links[a]=[]
			if not links.has(b):links[b]=[]
			if not b in links[a]:links[a].append(b)
			if not a in links[b]:links[b].append(a)
	# Looser hide toward the hem: pushed straight out, never sideways.
	if loose>0.:
		for src in links:
			var extra:=loose*smoothstep(loose_from,loose_to,V[src].y)
			pos[map[src]]+=N[src]*extra
	# Hide is stiffer than skin: blur the normals so the muscle relief
	# no longer shows through the shading.
	for r in rounds:
		var next:={}
		for src in links:
			var avg:=nor[map[src]]
			for o in links[src]:avg+=nor[map[o]]
			next[src]=avg.normalized()
		for src in next:nor[map[src]]=next[src]

## Graph distance along the chosen surface to the nearest open edge.
func edge_distance(chosen: PackedInt32Array,start: Dictionary) -> Dictionary:
	var links:={}
	for t in range(0,chosen.size(),3):
		for k in 3:
			var a:=chosen[t+k];var b:=chosen[t+(k+1)%3]
			if not links.has(a):links[a]=[]
			if not links.has(b):links[b]=[]
			links[a].append(b);links[b].append(a)
	var dist:=start.duplicate()
	var queue:=start.keys()
	while not queue.is_empty():
		var next:=[]
		for a in queue:
			for b in links.get(a,[]):
				var d:=float(dist[a])+V[a].distance_to(V[b])
				if d<.3 and d<float(dist.get(b,9.)):dist[b]=d;next.append(b)
		queue=next
	return dist

## Narrow leather strips hanging from the lower hem, two per edge.
func fringe(boundary: Array,map: Dictionary,pos: PackedVector3Array,nor: PackedVector3Array,uv: PackedVector2Array,uv2: PackedVector2Array,col: PackedColorArray,bones: PackedInt32Array,weights: PackedFloat32Array,idx: PackedInt32Array,length: float,below: float) -> void:
	for e: Vector2i in boundary:
		var a: int=map[e.x];var b: int=map[e.y]
		if (pos[a].y+pos[b].y)*.5>below:continue
		for part in 2:
			var t0:=.08+part*.5;var t1:=t0+.32
			var top0:=pos[a].lerp(pos[b],t0);var top1:=pos[a].lerp(pos[b],t1)
			var n:=nor[a].lerp(nor[b],.5).normalized()
			var drop:=length*(.75+.25*absf(sin(float(e.x*7+part)*3.7)))
			var src:=e.x if t0<.5 else e.y
			var quad:=[top0,top1,top1+Vector3(0,-drop,0)+n*.004,top0+Vector3(0,-drop,0)+n*.004]
			for side in 2:
				var first:=pos.size()
				for q in 4:
					var p: Vector3=quad[q]
					pos.append(p);nor.append(n if side==0 else -n)
					uv.append(Vector2(float(q%2)*.01,p.y));uv2.append(Vector2(10.3,0.))
					col.append(Color(0,.5,.5,.5))
					for k in 4:bones.append(B[src*4+k]);weights.append(W[src*4+k])
				if side==0:idx.append_array([first,first+1,first+2,first,first+2,first+3])
				else:idx.append_array([first,first+2,first+1,first,first+3,first+2])
