"""Fit portrait hair to the game's actual eye line and crown.
Both source and destination models are existing project art. The new hair uses
the original alpha-cut strand atlas; the active character rig drives the head.
"""
from pathlib import Path
import copy
import json
import struct
import numpy as np
from fit import GLB,PEOPLE

STYLES={"male":["mh_short_messy","mh_bob_page","mh_short03","mh_curly_long","mh_moustache","mh_beard_goatee"],
        "female":["mh_braid","mh_ponytail","mh_bun_braid","mh_curly_long","mh_short_messy"]}
def center(v):
    return (v.min(0)+v.max(0))*.5
def export(sex):
    body="man" if sex=="male" else "woman"
    source=GLB(PEOPLE/f"bodies/{body}.glb")
    hc=GLB(PEOPLE/f"hc/base/base_{sex}.glb")
    src={n:p for n,p,_ in source.parts()}
    dst={n:p for n,p,_ in hc.parts()}
    se=center(src["eyes"]["POSITION"]);de=center(dst["Eyes"]["POSITION"])
    se[0]=de[0]=0
    scale_y=(dst["Body"]["POSITION"][:,1].max()-de[1])/(src["body_head"]["POSITION"][:,1].max()-se[1])
    # Register card roots to the skull; keep the length of loose ends.
    scale=np.array([1.05,scale_y,1.02]);head=hc.bind()[0].index("head")
    out=PEOPLE/"hc/hair/fitted"
    out.mkdir(exist_ok=True)
    for name in STYLES[sex]:
        old=GLB(PEOPLE/f"clothes/{name}/{body}.glb")
        doc=copy.deepcopy(hc.doc)
        for k in ["materials","textures","samplers","images"]:doc[k]=copy.deepcopy(old.doc.get(k,[]))
        for img in doc["images"]:img["uri"]="../../../textures/"+Path(img["uri"]).name
        for k in ["accessors","bufferViews","meshes"]:doc[k]=[]
        doc.pop("animations",None)
        data=bytearray()
        def add(vals,dtype,width,code,component):
            arr=np.array(vals,dtype=dtype).reshape(-1,width)
            data.extend(b"\x00"*((-len(data))%4))
            doc["bufferViews"].append({"buffer":0,"byteOffset":len(data),"byteLength":arr.nbytes})
            data.extend(arr.tobytes());a={"bufferView":len(doc["bufferViews"])-1,"componentType":component,"type":code,"count":len(arr)}
            if code=="VEC3":a.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
            doc["accessors"].append(a);return len(doc["accessors"])-1
        skin=doc["skins"][0];skin["inverseBindMatrices"]=add(hc.array(skin["inverseBindMatrices"]),"<f4",16,"MAT4",5126)
        root=doc["nodes"][doc["scenes"][0]["nodes"][0]]
        root["children"]=[i for i in root["children"] if "mesh" not in doc["nodes"][i]]
        for node in doc["nodes"]:node.pop("mesh",None);node.pop("skin",None)
        for _,p,faces in old.parts():
            pos=(p["POSITION"]-se)*scale+de
            # A beard follows the chin rather than the top of the scalp.
            if name in ["mh_moustache","mh_beard_goatee"]:pos[:,2]+=.014
            j=np.zeros((len(pos),4));j[:,0]=head
            w=np.zeros((len(pos),4));w[:,0]=1.
            at={"POSITION":add(pos,"<f4",3,"VEC3",5126),"NORMAL":add(p["NORMAL"],"<f4",3,"VEC3",5126),
                "TEXCOORD_0":add(p["TEXCOORD_0"],"<f4",2,"VEC2",5126),"JOINTS_0":add(j,"<u2",4,"VEC4",5123),
                "WEIGHTS_0":add(w,"<f4",4,"VEC4",5126)}
            mi=len(doc["meshes"])
            doc["meshes"].append({"name":name,"primitives":[{"attributes":at,"indices":add(faces,"<u2",1,"SCALAR",5123),"material":0}]})
            root["children"].append(len(doc["nodes"]));doc["nodes"].append({"name":"Hair_"+name,"mesh":mi,"skin":0})
        data.extend(b"\0"*((-len(data))%4));doc["buffers"]=[{"byteLength":len(data)}]
        payload=json.dumps(doc,separators=(",",":")).encode();payload+=b" "*((-len(payload))%4)
        (out/f"{name}_{sex}.glb").write_bytes(struct.pack("<4sIIII",b"glTF",2,28+len(payload)+len(data),len(payload),0x4e4f534a)+payload+struct.pack("<II",len(data),0x004e4942)+data)
if __name__=="__main__":
    for sex in STYLES:export(sex)
