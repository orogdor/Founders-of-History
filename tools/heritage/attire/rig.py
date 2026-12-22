"""Shared body rig: loads the human base, poses it, moves skin weights to new
garments and writes skinned GLB files on the same skeleton."""
import json,struct,base64,os
import numpy as np
from scipy.spatial import cKDTree
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),"../../.."))
BASE=ROOT+"/assets/people/hc/base/base_%s.glb"
OUT=ROOT+"/assets/heritage/attire/"
CT={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}

def read(path):
    b=open(path,"rb").read();n=struct.unpack("<I",b[12:16])[0]
    j=json.loads(b[20:20+n]);bin_=b[28+n:]
    def acc(i):
        a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]];t=CT[a["componentType"]];c=NC[a["type"]]
        o=v.get("byteOffset",0)+a.get("byteOffset",0);st=v.get("byteStride",0);sz=np.dtype(t).itemsize*c
        if st and st!=sz:
            raw=np.frombuffer(bin_,np.uint8,count=st*(a["count"]-1)+sz,offset=o)
            idx=np.arange(a["count"])[:,None]*st+np.arange(sz)
            r=np.frombuffer(raw[idx].tobytes(),t)
        else:r=np.frombuffer(bin_,t,count=a["count"]*c,offset=o)
        r=r.reshape(a["count"],c)
        if a.get("normalized"):r=r.astype(np.float32)/np.iinfo(t).max
        return r
    return j,acc

def qmat(q):
    x,y,z,w=q
    return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def rot(axis,a):
    axis=np.array(axis,float);axis/=np.linalg.norm(axis);s=np.sin(a/2)
    return qmat([*(axis*s),np.cos(a/2)])

class Body:
    def __init__(s,sex):
        s.sex=sex;s.j,acc=read(BASE%sex);j=s.j
        me={m["name"]:m for m in j["meshes"]};p=me["Body"]["primitives"][0];a=p["attributes"]
        s.v=acc(a["POSITION"]).astype(float);s.n=acc(a["NORMAL"]).astype(float);s.uv=acc(a["TEXCOORD_0"])
        s.f=acc(p["indices"]).reshape(-1,3).astype(int)
        jt=acc(a["JOINTS_0"]).astype(int);w=acc(a["WEIGHTS_0"]).astype(float)
        sk=j["skins"][0];s.joints=[j["nodes"][i]["name"] for i in sk["joints"]];s.nj=len(s.joints)
        s.ib=acc(sk["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1).astype(float)
        s.W=np.zeros((len(s.v),s.nj));np.add.at(s.W,(np.arange(len(s.v))[:,None],jt),w);s.W/=s.W.sum(1,keepdims=True)
        # node hierarchy
        s.nodes=j["nodes"];s.parent={}
        for i,n in enumerate(s.nodes):
            for c in n.get("children",[]):s.parent[c]=i
        s.jn=sk["joints"];s.idx={n:i for i,n in enumerate(s.joints)}
        s.rest=s.globals({})
        s.jp={n:s.rest[i][:3,3] for i,n in enumerate(s.joints)}
        # dense samples for weight transfer
        a_,b_,c_=s.v[s.f[:,0]],s.v[s.f[:,1]],s.v[s.f[:,2]]
        wa,wb,wc=s.W[s.f[:,0]],s.W[s.f[:,1]],s.W[s.f[:,2]]
        P=[];Q=[]
        for u,v in [(1/3,1/3),(.1,.1),(.8,.1),(.1,.8),(.45,.45),(.45,.1),(.1,.45)]:
            t=1-u-v;P.append(a_*t+b_*u+c_*v);Q.append(wa*t+wb*u+wc*v)
        s.sp=np.concatenate(P);s.sw=np.concatenate(Q);s.tree=cKDTree(s.sp)
    def local(s,i,pose):
        n=s.nodes[i];m=np.eye(4)
        r=qmat(n.get("rotation",[0,0,0,1]))*np.array(n.get("scale",[1,1,1]))
        m[:3,:3]=r;m[:3,3]=n.get("translation",[0,0,0]);return m
    def globals(s,pose):
        """pose: joint name -> world-space rotation applied about the joint."""
        G={}
        def go(i):
            if i in G:return G[i]
            m=s.local(i,pose)
            if i in s.parent:m=go(s.parent[i])@m
            nm=s.nodes[i].get("name","")
            if nm in pose:
                R=np.eye(4);R[:3,:3]=pose[nm];T=np.eye(4);T[:3,3]=m[:3,3];Ti=np.eye(4);Ti[:3,3]=-m[:3,3]
                m=T@R@Ti@m
            G[i]=m;return m
        return np.array([go(i) for i in s.jn])
    def mats(s,pose):return np.einsum("nij,njk->nik",s.globals(pose),s.ib)
    def skin(s,v,W,M):
        A=np.einsum("vj,jab->vab",W,M);return np.einsum("vab,vb->va",A[:,:3,:3],v)+A[:,:3,3]
    def unskin(s,v,W,M):
        A=np.einsum("vj,jab->vab",W,M);return np.linalg.solve(A[:,:3,:3],(v-A[:,:3,3])[:,:,None])[:,:,0]
    def weights(s,p,k=10,keep=None,power=2.):
        tree,sw=s.tree,s.sw
        if keep is not None:
            js=[i for i,n in enumerate(s.joints) if any(n.startswith(t) for t in keep)]
            ok=s.sw[:,js].sum(1)>.6;tree=cKDTree(s.sp[ok]);sw=s.sw[ok]
            m=np.zeros(s.nj);m[js]=1;sw=sw*m
        d,i=tree.query(p,k=k);w=1/np.maximum(d,.004)**power;w/=w.sum(1,keepdims=True)
        W=np.einsum("vk,vkj->vj",w,sw[i]);return W/W.sum(1,keepdims=True)

def normals(v,f,weld=True):
    n=np.zeros_like(v);fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    if weld:
        key=np.round(v*20000).astype(np.int64);_,inv=np.unique(key,axis=0,return_inverse=True);inv=inv.ravel()
        a=np.zeros((inv.max()+1,3))
        for k in range(3):np.add.at(a,inv[f[:,k]],fn)
        n=a[inv]
    else:
        for k in range(3):np.add.at(n,f[:,k],fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)

def save(body,path,meshes):
    """meshes: [dict(name,v,f,n,uv,uv2,col,W)]"""
    j={"asset":{"version":"2.0","generator":"Founders of History attire"},"scene":0,"scenes":body.j["scenes"],"buffers":[],"bufferViews":[],"accessors":[],"meshes":[]}
    nodes=json.loads(json.dumps(body.j["nodes"]))
    old=[i for i,n in enumerate(nodes) if "mesh" in n or n.get("name")=="Eyebrows"]
    for n in nodes:n.pop("mesh",None);n.pop("skin",None)
    blob=bytearray()
    def acc(a,comp,typ,mm=False,target=None,norm=False):
        while len(blob)%4:blob.append(0)
        o=len(blob);raw=a.tobytes();blob.extend(raw)
        bv={"buffer":0,"byteOffset":o,"byteLength":len(raw)}
        if target:bv["target"]=target
        j["bufferViews"].append(bv);d={"bufferView":len(j["bufferViews"])-1,"componentType":comp,"count":len(a),"type":typ}
        if norm:d["normalized"]=True
        if mm:d["min"]=a.min(0).tolist();d["max"]=a.max(0).tolist()
        j["accessors"].append(d);return len(j["accessors"])-1
    ibm=acc(body.ib.transpose(0,2,1).astype(np.float32).reshape(-1,16),5126,"MAT4")
    sk=dict(body.j["skins"][0]);sk["inverseBindMatrices"]=ibm;j["skins"]=[sk]
    for i,m in enumerate(meshes):
        W=m["W"];top=np.argsort(-W,axis=1)[:,:4];w=np.take_along_axis(W,top,1);w/=w.sum(1,keepdims=True)
        at={"POSITION":acc(m["v"].astype(np.float32),5126,"VEC3",True,34962),"NORMAL":acc(m["n"].astype(np.float32),5126,"VEC3",target=34962),
            "TEXCOORD_0":acc(m["uv"].astype(np.float32),5126,"VEC2",target=34962)}
        if m.get("uv2") is not None:at["TEXCOORD_1"]=acc(m["uv2"].astype(np.float32),5126,"VEC2",target=34962)
        if m.get("col") is not None:at["COLOR_0"]=acc((np.clip(m["col"],0,1)*255+.5).astype(np.uint8),5121,"VEC4",target=34962,norm=True)
        at["JOINTS_0"]=acc(top.astype(np.uint8),5121,"VEC4",target=34962);q=np.round(w*65535).astype(np.int64);q[:,0]+=65535-q.sum(1);at["WEIGHTS_0"]=acc(q.astype(np.uint16),5123,"VEC4",target=34962,norm=True)
        ix=acc(m["f"].astype(np.uint32).reshape(-1,1),5125,"SCALAR",target=34963)
        j["meshes"].append({"name":m["name"],"primitives":[{"attributes":at,"indices":ix}]})
        if i<len(old):k=old[i]
        else:
            nodes.append({});k=len(nodes)-1
            par=body.parent[old[0]];nodes[par]["children"].append(k)
        nodes[k].update({"name":m["name"],"mesh":i,"skin":0})
    # drop unused mesh nodes
    dead=set(old[len(meshes):])
    for n in nodes:
        if "children" in n:n["children"]=[c for c in n["children"] if c not in dead]
    j["nodes"]=nodes;j["buffers"]=[{"byteLength":len(blob)}]
    while len(blob)%4:blob.append(0)
    js=json.dumps(j,separators=(",",":")).encode();js+=b" "*(-len(js)%4)
    os.makedirs(os.path.dirname(path),exist_ok=True)
    with open(path,"wb") as fh:
        fh.write(struct.pack("<III",0x46546C67,2,28+len(js)+len(blob))+struct.pack("<II",len(js),0x4E4F534A)+js+struct.pack("<II",len(blob),0x004E4942)+bytes(blob))
