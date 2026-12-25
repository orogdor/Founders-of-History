"""Small reader and writer for the creature GLBs: arrays in, arrays out, everything else untouched."""
import json,struct
import numpy as np
KIND={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
WIDE={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
class Glb:
    def __init__(s,path):
        b=open(path,"rb").read();n=struct.unpack("<I",b[12:16])[0];s.j=json.loads(b[20:20+n]);s.b=bytearray(b[28+n:])
    def get(s,i):
        a=s.j["accessors"][i];v=s.j["bufferViews"][a["bufferView"]];w=WIDE[a["type"]];t=np.dtype(KIND[a["componentType"]])
        at=v.get("byteOffset",0)+a.get("byteOffset",0);step=v.get("byteStride",0) or t.itemsize*w
        raw=np.frombuffer(bytes(s.b[at:at+step*(a["count"]-1)+t.itemsize*w]),np.uint8)
        if step==t.itemsize*w:out=np.frombuffer(raw.tobytes(),t)
        else:out=np.lib.stride_tricks.as_strided(raw,(a["count"],t.itemsize*w),(step,1)).copy().view(t)
        return out.reshape(a["count"],w).copy() if w>1 else out.reshape(-1).copy()
    def put(s,arr,kind,norm=False,box=False,target=None):
        while len(s.b)%4:s.b.append(0)
        v={"buffer":0,"byteOffset":len(s.b),"byteLength":arr.nbytes}
        if target:v["target"]=target
        s.j["bufferViews"].append(v);s.b.extend(arr.tobytes())
        code=[k for k,t in KIND.items() if np.dtype(t)==arr.dtype][0]
        a={"bufferView":len(s.j["bufferViews"])-1,"componentType":code,"count":len(arr),"type":kind}
        if norm:a["normalized"]=True
        if box:a["min"]=np.atleast_1d(arr.min(0)).tolist();a["max"]=np.atleast_1d(arr.max(0)).tolist()
        s.j["accessors"].append(a);return len(s.j["accessors"])-1
    def world(s):
        """Rest matrices of all nodes."""
        N=s.j["nodes"];up={c:i for i,n in enumerate(N) for c in n.get("children",[])};M={}
        def one(i):
            if i in M:return M[i]
            n=N[i];m=np.eye(4)
            if "matrix" in n:m=np.array(n["matrix"],float).reshape(4,4).T
            else:
                x,y,z,w=n.get("rotation",[0,0,0,1]);r=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
                m[:3,:3]=r*np.array(n.get("scale",[1,1,1]));m[:3,3]=n.get("translation",[0,0,0])
            M[i]=one(up[i])@m if i in up else m;return M[i]
        return [one(i) for i in range(len(N))]
    def tidy(s):
        """Drop buffer views that nothing points to."""
        J=s.j;used=sorted({a["bufferView"] for a in J["accessors"]}|{i["bufferView"] for i in J.get("images",[]) if "bufferView" in i})
        out=bytearray();views=[]
        for u in used:
            v=dict(J["bufferViews"][u]);o=v.get("byteOffset",0)
            while len(out)%4:out.append(0)
            part=s.b[o:o+v["byteLength"]];v["byteOffset"]=len(out);out.extend(part);views.append(v)
        new={u:i for i,u in enumerate(used)}
        for a in J["accessors"]:a["bufferView"]=new[a["bufferView"]]
        for i in J.get("images",[]):
            if "bufferView" in i:i["bufferView"]=new[i["bufferView"]]
        J["bufferViews"]=views;s.b=out
    def drop_accessors(s):
        """Forget accessors that nothing points to."""
        J=s.j;used=set()
        for m in J["meshes"]:
            for p in m["primitives"]:used|=set(p["attributes"].values())|({p["indices"]} if "indices" in p else set())
        for k in J.get("skins",[]):used.add(k["inverseBindMatrices"])
        for a in J.get("animations",[]):
            for q in a["samplers"]:used|={q["input"],q["output"]}
        order=sorted(used);new={u:i for i,u in enumerate(order)};J["accessors"]=[J["accessors"][u] for u in order]
        for m in J["meshes"]:
            for p in m["primitives"]:
                p["attributes"]={k:new[v] for k,v in p["attributes"].items()}
                if "indices" in p:p["indices"]=new[p["indices"]]
        for k in J.get("skins",[]):k["inverseBindMatrices"]=new[k["inverseBindMatrices"]]
        for a in J.get("animations",[]):
            for q in a["samplers"]:q["input"]=new[q["input"]];q["output"]=new[q["output"]]
    def save(s,path):
        s.drop_accessors();s.tidy()
        while len(s.b)%4:s.b.append(0)
        s.j["buffers"]=[{"byteLength":len(s.b)}];t=json.dumps(s.j,separators=(",",":")).encode();t+=b" "*(-len(t)%4)
        open(path,"wb").write(struct.pack("<III",0x46546C67,2,28+len(t)+len(s.b))+struct.pack("<II",len(t),0x4E4F534A)+t+struct.pack("<II",len(s.b),0x004E4942)+bytes(s.b))
