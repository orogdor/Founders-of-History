"""python3 tools/beasts/build.py [species …]  ->  /tmp/beasts/<species>.{json,bin}; then bake.gd makes the game files."""
import sys,json,os,time
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from sculpt import Beast,thin
from frame import quadruped,COAT,HORN,EYE,SKIN,HAIR
import pieces,species_farm
CATALOG={}
for mod in [species_farm]+[__import__(m) for m in ("species_wild","species_yard") if os.path.exists(os.path.dirname(os.path.abspath(__file__))+"/%s.py"%m)]:
    for k,f in list(vars(mod).items()):
        if callable(f) and getattr(f,"__module__","")==mod.__name__ and not k.startswith("_") and k not in ("legs","scaled","paws","claws"):CATALOG[k]=f
OUT=os.environ.get("BEASTS","/tmp/beasts")

def info(b,v):
    d,_=b.distances(v);tags=[m["tag"] for m in b.meta];r={}
    pos=[k for k,m in enumerate(b.meta) if m["sign"]>0];D=d[:,pos];near=D.min(1);T=[tags[k] for k in pos]
    group={"head":("head","brow","jaw","ear"),"ear":("ear",),"leg":("leg_f","leg_h","thigh"),"tail":("tail",),"neck":("neck",)}
    for g,names in group.items():
        ks=[i for i,t in enumerate(T) if t in names]
        r[g]=np.clip(1-(D[:,ks].min(1)-near)/.02,0,1) if ks else np.zeros(len(v))
    r["neck"]*=1-r["head"];return r

def flow_of(b,v,n):
    """The way the hair lies: from the nose back over the body and down the legs."""
    f=np.tile([0.,-.38,-1.],(len(v),1));i=info(b,v)
    f=f*(1-i["leg"])[:,None]+np.array([0,-1.,-.15])*i["leg"][:,None]
    f=f*(1-i["tail"])[:,None]+np.array([0,-1.,-.35])*i["tail"][:,None]
    f=f-n*np.einsum("ij,ij->i",f,n)[:,None];return f/np.maximum(1e-6,np.linalg.norm(f,axis=1))[:,None]

def make(name):
    t0=time.time();s=CATALOG[name]();b=s["build"](s) if "build" in s else quadruped(name,s)
    hv,hf=b.surface(s.get("cell",.011))
    meshes={}
    for level,count in (("near",s.get("near",9000)),("mid",s.get("mid",2300)),("far",s.get("far",520))):
        m=pieces.Mesh();v,f=thin(hv,hf,count);v=b.settle(v,2 if level!="far" else 1);n=b.normals(v,s.get("cell",.011)*(.9 if level=="near" else 1.6))
        w=b.weights(v,f,s.get("soft",.045),{"near":7,"mid":3,"far":1}[level]);i=info(b,v)
        c=np.clip(s["coat"](v,n,i),0,1);ln=np.clip(s["length"](v,n,i),0,1);sk=np.clip(s["skin"](v,n,i),0,1) if "skin" in s else np.zeros(len(v))
        if s.get('shells',0):ln=np.maximum(ln,.14)
        ln=ln*(1-sk)
        for q in s.get("cuts_dark",[]):c=mix_dark(c,v,q)
        m.add(v,n,f,c,COAT,[(k,w[:,j]) for j,k in enumerate(b.order)],flow=flow_of(b,v,n),ao=b.occlusion(v,n),length=ln)
        m.m[-1][:,0]=np.where(sk>.5,SKIN,COAT)
        near=level=="near"
        if level!="far":
            e=s["_eye"];pieces.eyeball(m,e,s["eye"]["r"]*1.02,"head",s.get("iris",[.12,.06,.02]),s["eye"].get("look",s["eye"].get("out",[.9,.1,.35])),s.get("pupil","round"))
        if "hooves" in s:feet(m,b,s,level)
        if "extra" in s:s["extra"](m,b,s,near) if level!="far" else s.get("extra_far",s["extra"])(m,b,s,False)
        meshes[level]=pack(m,b)
    save(name,s,b,meshes)
    print("%-10s %5.1f s  "%(name,time.time()-t0)+"  ".join("%s %d v %d t"%(k,len(x["v"]),len(x["f"])) for k,x in meshes.items()),flush=True)

def mix_dark(c,v,q):
    d=np.linalg.norm(v-np.array(q[0])*[np.sign(1),1,1],axis=1);e=np.linalg.norm(v-np.array(q[0])*[-1,1,1],axis=1);w=np.clip(1-np.minimum(d,e)/q[1],0,1)[:,None];return c*(1-w*.8)

def feet(m,b,s,level):
    h=s["hooves"];cell=.006 if level!="far" else .012;goal={"near":260,"mid":90,"far":36}[level]
    for key in ("front","hind"):
        rows=h[key];foot="%s_foot_"%key[0]
        for x,sd in ((1,"l"),(-1,"r")):
            k=Beast("hoof");r0=[[r[0]*x]+r[1:] for r in rows]
            if h["kind"]=="cloven":
                gap=h.get("gap",.004)
                for y in (1,-1):
                    k.loft([[r[0]+y*(r[3]*.5+gap*.5),r[1],r[2],r[3]*.47,r[4],r[5]] for r in r0],"root",.002,(.004,.003),up=(0,0,1))
                if h.get("dew"):
                    for y in (1,-1):k.ball([r0[0][0]+y*r0[0][3]*.6,r0[0][1]+h["dew"],r0[0][2]-r0[0][5]*1.05],[.010,.016,.010],"root",.002)
            else:k.loft(r0,"root",.004,(.008,.004),up=(0,0,1))
            col=np.array(h["colour"])
            pieces.solid(m,k,cell,goal if h["kind"]=="hoof" else goal*1.3,lambda v,n:np.outer(.75+.5*np.clip(v[:,1]/max(.02,rows[0][1]),0,1),col),HORN,foot+sd)

def pack(m,b):
    v=np.concatenate(m.v);k=len(v);W=np.zeros((k,len(b.order)));at=0
    ix={n:i for i,n in enumerate(b.order)}
    for part,bones in zip(m.v,m.b):
        for name,w in bones:W[at:at+len(part),ix[name]]+=w
        at+=len(part)
    top=np.argsort(-W,axis=1)[:,:4];tw=np.take_along_axis(W,top,1);tw/=np.maximum(1e-9,tw.sum(1))[:,None]
    n=np.concatenate(m.n);n/=np.maximum(1e-9,np.linalg.norm(n,axis=1))[:,None]
    return dict(v=v,n=n,c=np.concatenate(m.c),m=np.concatenate(m.m),f=np.concatenate(m.f),flow=np.concatenate(m.flow),ao=np.concatenate(m.ao),bi=top,bw=tw)

def save(name,s,b,meshes):
    os.makedirs(OUT,exist_ok=True);blob=b"";head={"bones":[[n,b.bones[n]["parent"],[float(x) for x in b.bones[n]["at"]]] for n in b.order],"meshes":{},"fur":s.get("fur",.01),"wool":s.get("wool",0),"move":s.get("move",{}),"shells":s.get("shells",0),"muzzle":[0.,float(b.bones["head"]["tip"][1]),float(b.bones["head"]["tip"][2])] if b.bones.get("head",{}).get("tip") is not None else [0,0,0]}
    def put(a,t):
        nonlocal blob
        a=np.ascontiguousarray(a,t).tobytes();o=len(blob);blob+=a;return [o,len(a)]
    for k,m in meshes.items():
        head["meshes"][k]={"count":len(m["v"]),"v":put(m["v"],"f4"),"n":put(m["n"],"f4"),"c":put(np.column_stack([np.sqrt(np.clip(m["c"],0,1)),m["ao"]]),"f4"),"m":put(m["m"],"f4"),"flow":put(m["flow"],"f4"),"bi":put(m["bi"],"i4"),"bw":put(m["bw"],"f4"),"f":put(m["f"][:,::-1],"i4")}
    open(OUT+"/%s.bin"%name,"wb").write(blob);json.dump(head,open(OUT+"/%s.json"%name,"w"))

if __name__=="__main__":
    for n in (sys.argv[1:] or list(CATALOG)):make(n)
