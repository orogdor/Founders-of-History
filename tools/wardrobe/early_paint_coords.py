"""Store bind-space painting coordinates in unused early garment vertex colours.

Red remains the designer's distance to the seam. The other three channels
follow the original skin and require no runtime mesh allocation or UV unwrap.
The fitted wardrobe already exports horizontal position and height in fit.py.
"""
from pathlib import Path
import numpy as np
from fit import GLB, write_glb

ROOT=Path("assets/people/hc/tailor")


def bake(path):
    g=GLB(path)
    blob=bytearray(g.blob)
    for mesh in g.doc["meshes"]:
        for primitive in mesh["primitives"]:
            at=primitive["attributes"]
            pos=g.array(at["POSITION"])
            normal=g.array(at["NORMAL"])
            key=at["COLOR_0"]
            source=g.doc["accessors"][key]
            assert source["componentType"]==5126 and source["type"]=="VEC4"
            view=g.doc["bufferViews"][source["bufferView"]]
            start=view.get("byteOffset",0)+source.get("byteOffset",0)
            colours=np.ndarray((len(pos),4),dtype="<f4",buffer=blob,offset=start,strides=(view.get("byteStride",16),4))
            colours[:,1]=np.clip(.5+pos[:,0]/1.8,0,1)
            colours[:,2]=np.clip(.5+.5*normal[:,2],0,1)
            colours[:,3]=(pos[:,1]-pos[:,1].min())/max(.001,np.ptp(pos[:,1]))
            if "min" in source:
                source["min"]=colours.min(0).tolist();source["max"]=colours.max(0).tolist()
    write_glb(path,g.doc,blob)


if __name__=="__main__":
    for path in sorted(ROOT.glob("*.glb")):bake(path)
