"""Pack secondary paint UVs for the licensed HC hair pieces.

Only the offline bake uses xatlas 0.0.11. The original texture coordinates,
triangle positions, joint bindings, and materials survive the extra UV seams.
Already-charted assets can be repainted without the optional dependency.
"""
import numpy as np
from fit import GLB, TYPES, write_glb

CHART_VERSION = 1


def brow_chart(positions, male):
    # The source mesh includes lashes under the brow. Each needs its own
    # continuous brush strip, even where the original UV slivers overlap.
    result = np.zeros((len(positions),2),dtype=np.float32)
    brows = positions[:,1] > (1.7025 if male else 1.665)
    for is_brow in (True,False):
        group = brows == is_brow
        xyz = positions[group]
        x = abs(xyz[:,0])
        grid = np.linspace(x.min(),x.max(),32)
        lower, upper = [], []
        for cx in grid:
            near = np.argsort(abs(x-cx))[:max(5,int(len(x)*.105))]
            lower.append(xyz[near,1].min())
            upper.append(xyz[near,1].max())
        lo = np.interp(x,grid,lower)
        hi = np.interp(x,grid,upper)
        h = np.clip((xyz[:,1]-lo)/np.maximum(.0005,hi-lo),0,1)
        result[group,0] = .012+.976*(x-grid[0])/(grid[-1]-grid[0])
        result[group,1] = (.025 if is_brow else .525)+.45*(1.-h)
    return result


def unwrap(path):
    glb = GLB(path)
    primitive = glb.doc["meshes"][0]["primitives"][0]
    attributes = primitive["attributes"]
    if primitive.get("extras",{}).get("paint_chart")==CHART_VERSION:
        return glb
    original = {name:glb.array(key) for name,key in attributes.items()}
    ids = np.asarray(glb.array(primitive["indices"])).reshape(-1,3)
    if path.stem.startswith("eyebrows"):
        remap = np.arange(len(original["POSITION"]))
        uv = brow_chart(original["POSITION"],path.stem.endswith("_male"))
    else:
        import xatlas
        atlas = xatlas.Atlas()
        atlas.add_mesh(original["POSITION"],ids,original["NORMAL"])
        packing = xatlas.PackOptions()
        packing.padding = 6
        packing.resolution = 512
        atlas.generate(pack_options=packing)
        remap,ids,uv = atlas[0]

    doc = glb.doc
    new_data = {}
    def replace(key,data):
        acc = doc["accessors"][key]
        values = np.ascontiguousarray(data,dtype=TYPES[acc["componentType"]])
        view = len(doc["bufferViews"])
        doc["bufferViews"].append({"buffer":0,"byteLength":values.nbytes})
        new_data[view] = values.tobytes()
        acc["bufferView"] = view
        acc.pop("byteOffset",None)
        acc["count"] = len(values)
        if "min" in acc:
            acc["min"]=values.min(0).tolist()
            acc["max"]=values.max(0).tolist()

    for name,key in list(attributes.items()):
        replace(key,original[name][remap])
    replace(primitive["indices"],ids.reshape(-1,1))
    key = len(doc["accessors"])
    doc["accessors"].append({"componentType":5126,"type":"VEC2"})
    replace(key,uv)
    attributes["TEXCOORD_1"] = key
    primitive.setdefault("extras",{})["paint_chart"] = CHART_VERSION

    # Drop superseded buffer views instead of appending the old mesh to
    # every generated GLB. The embedded original image and skin are retained.
    references = doc["accessors"]+[im for im in doc["images"] if "bufferView" in im]
    used = sorted({entry["bufferView"] for entry in references})
    views = []
    blob = bytearray()
    remapped_views = {}
    for previous in used:
        view = doc["bufferViews"][previous].copy()
        start = view.get("byteOffset",0)
        data = new_data.get(previous,glb.blob[start:start+view["byteLength"]])
        blob.extend(b"\0"*((-len(blob))%4))
        view["byteOffset"]=len(blob)
        blob.extend(data)
        remapped_views[previous]=len(views)
        views.append(view)
    for entry in references:
        entry["bufferView"]=remapped_views[entry["bufferView"]]
    blob.extend(b"\0"*((-len(blob))%4))
    doc["bufferViews"]=views
    doc["buffers"]=[{"byteLength":len(blob)}]
    write_glb(path,doc,blob)
    return GLB(path)
