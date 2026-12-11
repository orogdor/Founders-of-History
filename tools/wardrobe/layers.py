"""Bake the faces of an inner garment covered by a compatible outer pattern.

Run after fit.py. The engine only unions bit masks when a wearer changes
their cut. Exposed necklines, cuffs and long underskirts retain their mesh.
"""
import base64
import itertools
import json
from functools import lru_cache

import numpy as np
from scipy.spatial import cKDTree

from fit import GLB, OUT, unit
from patterns import ARMY, CLOTHES, SOURCE

ORDER = {"shirt":0, "legs":0, "torso":1, "armor":2, "cuirass":3, "outer":4, "apron":5}
ARMOUR = [
    "mil_hide_armor", "mil_leather_cuirass mil_bronze_cuirass",
    "mil_leather_cuirass mil_mail_shirt", "mil_gambeson mil_mail_hauberk mil_plate_cuirass",
    "mil_gambeson mil_plate_cuirass", "mil_team_coat", "mil_plate_carrier"
]


def combinations(sex):
    groups = []
    for period in CLOTHES.values():
        groups.append(set(" ".join(period[sex].values()).split()) - {"-"})
    if sex == "male":
        for unit,items in ARMY.items():
            era = SOURCE["units"][unit]["era"]
            groups.append(set(items + ARMOUR[era].split() + ["mil_team_sash"]))
    pairs = set()
    for group in groups:
        for inside,outside in itertools.permutations(group,2):
            inner_slot,outer_slot = (SOURCE["items"][name]["slot"] for name in (inside,outside))
            if inner_slot in ORDER and outer_slot in ORDER and ORDER[inner_slot] < ORDER[outer_slot]:
                pairs.add((inside+"_"+sex,outside+"_"+sex))
    return sorted(pairs)


@lru_cache(maxsize=160)
def cuts(name):
    glb = GLB(OUT/(name+".glb"))
    mesh = glb.doc["meshes"][0]
    _,data,indices = next(glb.parts())
    faces = indices.astype(int)
    offsets = [(name, 0.)]
    for label,target in zip(mesh.get("extras",{}).get("targetNames",[]),mesh["primitives"][0].get("targets",[])):
        if not label.startswith("tuck_"):
            offsets.append((name+"~"+label,glb.array(target["POSITION"])))
    output = {}
    for key,offset in offsets:
        tri = (data["POSITION"] + offset)[faces]
        centers = tri.mean(axis=1)
        output[key] = (tri,centers,unit(data["NORMAL"][faces].mean(axis=1)),cKDTree(centers))
    return output


def covered(inside,outside):
    _,centers,normals,_ = inside
    triangles,_,_,tree = outside
    # Some inner cloth already penetrates the outer in the bind pose. Start
    # the ray a little inside the fabric so those triangles get tucked too.
    # Test the closest intersections along either side of their own normals.
    _,near = tree.query(centers,k=min(42,len(triangles)))
    tri = triangles[near]
    a,b = tri[:,:,1]-tri[:,:,0],tri[:,:,2]-tri[:,:,0]
    direction = normals[:,None,:]
    cross = np.cross(direction,b)
    det = (a*cross).sum(2)
    inv = np.divide(1.,det,out=np.zeros_like(det),where=abs(det)>1e-8)
    offset = centers[:,None,:]-tri[:,:,0]
    u = (offset*cross).sum(2)*inv
    q = np.cross(offset,a)
    v = (direction*q).sum(2)*inv
    t = (b*q).sum(2)*inv
    return ((abs(det)>1e-8)&(u>=0)&(v>=0)&(u+v<=1)&(t>=-.060)&(t<.22)).any(axis=1)


def pack(data):
    return base64.b64encode(data.tobytes()).decode()


def bake(sex):
    result = {}
    for inner,outer in combinations(sex):
        lower = cuts(inner)
        if inner not in result:
            keys = np.rint(lower[inner][1]*1000).astype("<i2")
            result[inner] = {"keys":pack(keys),"cuts":{}}
        for low_id,low in lower.items():
            masks = result[inner]["cuts"].setdefault(low_id,{})
            for high_id,high in cuts(outer).items():
                mask = covered(low,high)
                if outer.startswith("med_wool_mantle_"):
                    # Its open sides reveal the skirt as the wearer moves.
                    # Keep fabric behind the cloak hem, including the lining.
                    mask &= low[1][:,1] > 1.16
                if mask.any():
                    masks[high_id] = pack(np.packbits(mask,bitorder="little"))
    result = {k:v for k,v in result.items() if any(v["cuts"].values())}
    (OUT/("layers_"+sex+".json")).write_text(json.dumps(result,separators=(",",":"))+"\n")
    print(sex,len(result),"inner patterns",flush=True)


if __name__=="__main__":
    for sex in ["female","male"]:bake(sex)
