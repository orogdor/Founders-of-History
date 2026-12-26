"""Bodies of the orcs, goblins and trolls: a human figure (Quaternius CC0 body, MakeHuman CC0 head) sculpted in NumPy
and carried over to each people's own skeleton. The same carrying function fits human clothes (dress.py)."""
import sys,os
HERE=os.path.dirname(os.path.abspath(__file__));ROOT=os.path.abspath(os.path.join(HERE,"..",".."));sys.path.insert(0,HERE)
from glb import *
from meshkit import *
PEOPLE=os.path.join(ROOT,"assets","people")
HEAD_SHIFT=np.array([0,.012,-.058]);HEAD_GROW=1.03;HEAD_PIVOT=np.array([0,1.64,.05])
BODY,HEAD,EYE,BONE_=0,1,2,3
class Human:
    """The undeformed figure in the T pose, with its joints."""
    def __init__(s,sex="male"):
        g=Glb(f"{PEOPLE}/hc/base/base_{sex}.glb");J=g.j;k=J["skins"][0];s.names=[J["nodes"][x]["name"] for x in k["joints"]];ib=g.get(k["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1).astype(float)
        s.at=np.array([np.linalg.inv(q)[:3,3] for q in ib]);up={c:i for i,n in enumerate(J["nodes"]) for c in n.get("children",[])};s.parent=[k["joints"].index(up[x]) if up.get(x) in k["joints"] else -1 for x in k["joints"]];s.id={n:i for i,n in enumerate(s.names)}
        p=J["meshes"][0]["primitives"][0];a=p["attributes"];P=g.get(a["POSITION"]).astype(float);U=g.get(a["TEXCOORD_0"]);F=g.get(p["indices"]).reshape(-1,3).astype(int);j=g.get(a["JOINTS_0"]).astype(int);w=g.get(a["WEIGHTS_0"]).astype(float);w/=w.sum(1,keepdims=True)
        W=np.zeros((len(P),len(s.names)));np.add.at(W,(np.arange(len(P))[:,None],j),w);f,inv=weld(P);s.full=Mesh(P[f],inv[F],U[F],np.zeros(len(F)),W[f])
        man="man" if sex=="male" else "woman";g=Glb(f"{PEOPLE}/bodies/{man}.glb");s.face_joint=None;parts=[];n=0
        for me in g.j["meshes"]:
            if me["name"] in ("body_head","body_neck"):p=me["primitives"][0];a=p["attributes"];q=g.get(a["POSITION"]).astype(float);parts.append((q,g.get(a["TEXCOORD_0"]),g.get(p["indices"]).reshape(-1,3).astype(int)+n));n+=len(q)
        s.sex=sex;s.rise=0.;s.to=np.eye(4);Q=np.concatenate([q[0] for q in parts])
        if sex=="male":Q=(Q-HEAD_PIVOT)*HEAD_GROW+HEAD_PIVOT+HEAD_SHIFT
        else:
            # the woman's head is set on the skull of the smaller figure; `to` leads from the man's face to hers
            top=s.full.P[:,1].max()+.003;Q=Q*1.05;Q[:,1]+=top-Q[:,1].max();span=lambda X:(lambda q:(q[:,2].min()+q[:,2].max())/2)(X[(X[:,1]>top-.10)&(X[:,1]<top-.03)]);Q[:,2]+=span(s.full.P)-span(Q);g2=Glb(f"{PEOPLE}/bodies/man.glb");R=np.concatenate([g2.get(me["primitives"][0]["attributes"]["POSITION"]).astype(float) for me in g2.j["meshes"] if me["name"] in ("body_head","body_neck")]);R=(R-HEAD_PIVOT)*HEAD_GROW+HEAD_PIVOT+HEAD_SHIFT
            up=R[:,1]>1.56;A=np.c_[R[up],np.ones(up.sum())];X=np.linalg.lstsq(A,Q[up],rcond=None)[0];s.to=np.eye(4);s.to[:3,:3]=X[:3].T;s.to[:3,3]=X[3];s.rise=s.at[s.id["neck_01"]][1]-1.520
        f,inv=weld(Q,1e-5);UU=np.concatenate([q[1] for q in parts]);FF=np.concatenate([q[2] for q in parts]);s.face=Mesh(Q[f],inv[FF],UU[FF],np.ones(len(FF)),np.zeros((len(f),len(s.names))))
    def face_to(s,P,back=False):
        """From the measure of the man's face to this figure's, or back."""
        M_=np.linalg.inv(s.to) if back else s.to;return P@M_[:3,:3].T+M_[:3,3]
    def body(s,cut=(1.556,-.03),lean=.30,gap=.020):
        """One closed figure: this body to the neck, the detailed head above it."""
        way=np.array([0,1.,lean]);way/=np.linalg.norm(way);dy=s.rise;at=np.array([0,cut[0]+dy,cut[1]]);low=s.full.clip(at,-way);high=s.face.clip(at+way*gap,way)
        # the largest border of each half is the neck
        low=keep_with(low,np.array([0,1.2,0]));high=keep_with(high,np.array([0,1.75,.0]));n=len(low.P);m=join(low,high);A=[l for l in low.loops() if abs(((low.P[l]-at)@way)).max()<1e-4][0];B=[l for l in high.loops() if abs(((high.P[l]-at)@way-gap)).max()<1e-4][0]+n
        turn=lambda r:np.sign(np.cross(m.P[r]-m.P[r].mean(0),np.roll(m.P[r],-1,0)-m.P[r].mean(0)).sum(0)@way);A=A if turn(A)>0 else A[::-1];B=B if turn(B)>0 else B[::-1];f=zipper(m.P,A,B)
        nn=np.cross(m.P[f[:,1]]-m.P[f[:,0]],m.P[f[:,2]]-m.P[f[:,0]]);c=m.P[f].mean(1)-m.P[np.r_[A,B]].mean(0);f=f if (nn*c).sum()>0 else f[:,::-1]
        uvB={int(v):None for v in B};hf=high.F+n
        for t,u in zip(hf,high.UV):
            for v,q in zip(t,u):
                if int(v) in uvB:uvB[int(v)]=q
        tree=cKDTree(m.P[B]);uv=np.array([[uvB[int(v)] if int(v) in uvB else uvB[int(B[tree.query(m.P[v])[1]])] for v in t] for t in f]);m=Mesh(m.P,np.concatenate([m.F,f]),np.concatenate([m.UV,uv]),np.concatenate([m.M,np.ones(len(f),int)]),m.W)
        # weights above the collar follow the height along the neck
        I=s.id;d=(m.P-s.at[I["neck_01"]])@way;near=(m.P[:,1]>1.47+dy)&(np.hypot(m.P[:,0],m.P[:,2]+.02)<.24);top=smoothstep(.03,.115,d);neck=smoothstep(-.035,.03,d)*(np.hypot(m.P[:,0]*1.0,m.P[:,2]+.02)<.13);old=m.W.copy();has=old.sum(1)>0
        base=np.zeros_like(old);base[:,I["spine_03"]]=1;old[~has]=base[~has];new=old*(1-neck[:,None]);new[:,I["neck_01"]]+=neck*(1-top);new[:,I["Head"]]+=neck*top;up=(np.arange(len(m.P))>=n);new[up]=0;new[up,I["neck_01"]]=(1-top)[up];new[up,I["Head"]]=top[up];m.W=np.where(near[:,None]|up[:,None],new,m.W);m.W/=m.W.sum(1,keepdims=True)
        d0=(m.P-at)@way-gap/2;ring=np.exp(-(d0/.030)**2)*(np.hypot(m.P[:,0],m.P[:,2]+.02)<.15);m.P=m.smooth(m.P,14,.6,ring);m.W=m.smooth(m.W,6,.5,np.clip(ring*1.2,0,1));m.W/=m.W.sum(1,keepdims=True);return m
def keep_with(m,p):
    """The connected piece nearest to a point, plus everything inside it (gums, tongue)."""
    import scipy.sparse.csgraph as cg
    n,l=cg.connected_components(m.adjacency(),directed=False);size=np.bincount(l);big=np.argmax(size);ok=l==big;f=ok[m.F].all(1);return Mesh(m.P,m.F[f],m.UV[f],m.M[f],m.W,**m.ch).compact()
def write(path,parts,names,at,parent,rename=None,images=None,materials=None):
    """parts: (name, Mesh or dict v,n,uv,f,W, material). Skinned GLB with identity rest rotations."""
    j={"asset":{"version":"2.0","generator":"Founders of History peoples"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"buffers":[],"bufferViews":[],"accessors":[],"meshes":[],"skins":[],"materials":materials or [{"name":"Skin","pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.7}}]};g=Glb.__new__(Glb);g.j=j;g.b=bytearray();nb=len(names);lab=[(rename or {}).get(n,n) for n in names]
    j["nodes"].append({"name":"Creature","children":[1]+[2+nb+i for i in range(len(parts))]});
    for i,n in enumerate(names):
        q=at[i]-(at[parent[i]] if parent[i]>=0 else 0);node={"name":lab[i],"translation":[float(v) for v in q]};kids=[1+k for k in range(nb) if parent[k]==i]
        if kids:node["children"]=kids
        j["nodes"].append(node)
    j["nodes"].append({"name":"unused"}) if False else None
    ib=np.tile(np.eye(4),(nb,1,1));ib[:,:3,3]=-at;j["skins"].append({"joints":[1+i for i in range(nb)],"inverseBindMatrices":g.put(ib.transpose(0,2,1).reshape(nb,16).astype(np.float32),"MAT4"),"skeleton":1})
    j["nodes"][0]["children"]=[1]+[1+nb+i for i in range(len(parts))]
    for name,p,mat in parts:
        o=np.argsort(-p["W"],1)[:,:4];w=np.take_along_axis(p["W"],o,1);w/=np.maximum(w.sum(1,keepdims=True),1e-9);at_={"POSITION":g.put(p["v"].astype(np.float32),"VEC3",box=True,target=34962),"NORMAL":g.put(p["n"].astype(np.float32),"VEC3",target=34962),"TEXCOORD_0":g.put(p["uv"].astype(np.float32),"VEC2",target=34962),"JOINTS_0":g.put(o.astype(np.uint8),"VEC4",target=34962),"WEIGHTS_0":g.put(w.astype(np.float32),"VEC4",target=34962)}
        if "uv2" in p:at_["TEXCOORD_1"]=g.put(p["uv2"].astype(np.float32),"VEC2",target=34962)
        if "col" in p:at_["COLOR_0"]=g.put(np.clip(p["col"]*255+.5,0,255).astype(np.uint8),"VEC4",norm=True,target=34962)
        if "tan" in p:at_["TANGENT"]=g.put(p["tan"].astype(np.float32),"VEC4",target=34962)
        j["meshes"].append({"name":name,"primitives":[{"attributes":at_,"indices":g.put(p["f"].astype(np.uint32).ravel(),"SCALAR",target=34963),"material":mat}]});j["nodes"].append({"name":name,"mesh":len(j["meshes"])-1,"skin":0})
    g.save(path)
def split(m,mask,N=None,extra=None):
    """Corner data to vertex data for the faces in mask."""
    F=m.F[mask];U=m.UV[mask];N=m.normals() if N is None else N;key=np.concatenate([F.reshape(-1,1).astype(float),np.round(U.reshape(-1,2)*16384)],1);_,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True);v=F.ravel()[first];out={"v":m.P[v],"n":N[v],"uv":U.reshape(-1,2)[first],"W":m.W[v],"f":inv.ravel().reshape(-1,3),"src":v}
    for k,x in (extra or {}).items():out[k]=x[v]
    return out
