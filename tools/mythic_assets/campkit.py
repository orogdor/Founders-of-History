"""Building blocks for the camps and villages of orcs, goblins and trolls. Metres, Y up, every front looks along +Z.
Each surface of a model carries the name of its covering: those of the houses (assets/heritage: timber, hide, rawhide,
thatch, turf, boards...), "gear" for leather, iron, bone, fur and cord (scripts/attire.gdshader), "rock" and "glow"."""
import sys,os
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,os.path.join(HERE,"..","heritage","attire"));sys.path.insert(0,HERE)
from gear import *
from glb import Glb
from loft import tube
from scipy.ndimage import gaussian_filter1d,gaussian_filter as gf
LEATHER,METAL,TUFT,BONE,WOOD,CORD=2,3,4,5,6,7
UP=np.array([0,1.,0]);ALONG=("timber","paletimber");REPEAT={"wattle":1.,"gear":1.,"rock":1.,"glow":1.}
def V(*a):return np.array(a,float)
def turn(p,yaw):c,s=np.cos(yaw),np.sin(yaw);p=np.asarray(p,float);return np.stack([p[...,0]*c+p[...,2]*s,p[...,1],-p[...,0]*s+p[...,2]*c],-1)
def rgb(h):h=h.lstrip("#");return np.array([int(h[i:i+2],16) for i in (0,2,4)])/255.
def lerp(a,b,t):return a+(b-a)*t
def ring(n):return np.arange(n+1)/n*TAU
MEANS={}
def mean(mat):
    """Average colour of a covering, linear."""
    if mat not in MEANS:
        if mat=="rock":MEANS[mat]=np.array([.235,.200,.150])
        elif mat=="glow":MEANS[mat]=np.array([.80,.28,.05])
        else:
            from PIL import Image
            q=np.asarray(Image.open(os.path.join(HERE,"..","..","assets","heritage",mat+".webp")).convert("RGB").resize((64,64)),float)/255;MEANS[mat]=(q**2.2).mean((0,1))
    return MEANS[mat]
SMALL={}
def small(mat):
    """The covering in patches of twelve centimetres, linear."""
    if mat not in SMALL:
        from PIL import Image
        SMALL[mat]=(np.asarray(Image.open(os.path.join(HERE,"..","..","assets","heritage",mat+".webp")).convert("RGB").resize((16,16),Image.BOX),float)/255)**2.2
    return SMALL[mat]
def tones(metal,strap,tuft,cord,wood):return {0:rgb("#8a7a60")**2.2,1:rgb("#7a4030")**2.2,2:rgb(strap)**2.2,3:rgb(metal)**2.2,4:rgb(tuft)**2.2,5:rgb("#cdc3a4")**2.2,6:rgb(wood)**2.2,7:rgb(cord)**2.2,8:rgb("#cdc3a4")**2.2}
GEAR={"orc":tones("#77736d","#5a3b26","#4a3728","#9c8763","#6a4b31"),"goblin":tones("#8b7148","#6b4a30","#7a6a4c","#a8925f","#7b5c3c"),"troll":tones("#66625c","#4a3526","#5a4a38","#8c7a58","#5e4730")}
class Bucket(Piece):
    """Remembers the tint that was in hand when a part was made."""
    def grid(s,P,*a,**k):
        p=super().grid(P,*a,**k);p["tint"]=s.owner.dye;p["mat"]=s.name;return p
class Camp(A):
    def __init__(a,name,seed=1):
        super().__init__(name,seed);a.sets={};a.dye=np.ones(3);a.on("gear")
    def on(a,mat,tint=None):
        """Chooses the covering, and the colour laid over it."""
        if mat not in a.sets:b=Bucket(None,mat);b.owner=a;a.sets[mat]=b
        a.pc=a.sets[mat]
        if tint is not None:a.dye=rgb(tint) if isinstance(tint,str) else np.asarray(tint,float)
        elif mat in ("gear","rock"):a.dye=np.ones(3)
        if mat=="timber" and tint is not None:a.dye=lerp(a.dye,np.ones(3)*1.02,.42)
        return a
    def parts(a):return [p for b in a.sets.values() for p in b.parts]
    def merge(a,b,at=(0,0,0),yaw=0.,s=1.):
        """Another model stood into this one."""
        s=np.broadcast_to(np.asarray(s,float),(3,))
        for mat,q in b.sets.items():
            a.on(mat)
            for p in q.parts:n=dict(p);n["P"]=turn(p["P"]*s,yaw)+np.array(at,float);a.pc.parts.append(n)
        a.on("gear")
    # ------------------------------------------------------------ writing
    def surfaces(a):
        out=[]
        for mat,b in a.sets.items():
            v=[];f=[];uv=[];col=[];N=[];n=0
            for p in b.parts:
                P=p["P"].reshape(-1,3);fn=p["f"]
                if p.get("orient",True):
                    ce=(p["P"].mean(1,keepdims=True)*np.ones_like(p["P"])).reshape(-1,3);nn=np.cross(P[fn[:,1]]-P[fn[:,0]],P[fn[:,2]]-P[fn[:,0]])
                    if (nn*(P[fn].mean(1)-ce[fn[:,0]])).sum()<0:fn=fn[:,::-1]
                ar=np.linalg.norm(np.cross(P[fn[:,1]]-P[fn[:,0]],P[fn[:,2]]-P[fn[:,0]]),axis=1);fn=fn[ar>1e-9]
                if not len(fn):continue
                U,W=p["U"].ravel(),p["V"].ravel()
                if mat in ALONG and p.get("swap",True):U,W=W,U
                shift=np.array(p.get("shift",(a.r.uniform(0,4),a.r.uniform(0,4)) if mat in ALONG else (0,0)))
                den=1. if mat=="gear" else 1./REPEAT.get(mat,2.);uv.append((np.stack([U,W],1)+shift)*den);ao=p["ao"].ravel()
                if mat=="gear":col.append(np.stack([ao,0*ao,p["code"].ravel()/8.,P[:,1]/2.],1))
                elif mat=="rock":col.append(np.stack([ao,p["wear"].ravel(),0*ao,0*ao+1],1))
                else:col.append(np.concatenate([p["tint"][None]*ao[:,None],(.5+.5*np.clip(P[:,1]/1.1,0,1))[:,None]*np.ones((len(P),1))*(0. if p.get("dry") else 1.)],1))
                from loft import normals
                N.append(p["N"].reshape(-1,3) if "N" in p else normals(P,fn));v.append(P);f.append(fn+n);n+=len(P)
            if v:out.append((mat,*[np.concatenate(q) for q in (v,f,N,uv,col)]))
        return out
    def save(a,out):
        j={"asset":{"version":"2.0","generator":"Founders of History camps"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":a.name,"mesh":0}],"buffers":[],"bufferViews":[],"accessors":[],"meshes":[{"name":a.name,"primitives":[]}],"materials":[]};g=Glb.__new__(Glb);g.j=j;g.b=bytearray();n=0
        for i,(mat,v,f,N,uv,col) in enumerate(a.surfaces()):
            at={"POSITION":g.put(v.astype(np.float32),"VEC3",box=True,target=34962),"NORMAL":g.put(N.astype(np.float32),"VEC3",target=34962),"TEXCOORD_0":g.put(uv.astype(np.float32),"VEC2",target=34962)}
            at["COLOR_0"]=g.put(np.clip(col*255+.5,0,255).astype(np.uint8),"VEC4",norm=True,target=34962);j["materials"].append({"name":mat,"pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.9}})
            j["meshes"][0]["primitives"].append({"attributes":at,"indices":g.put(f.astype(np.uint32).ravel(),"SCALAR",target=34963),"material":i});n+=len(f)
        g.save(f"{out}/{a.name}.glb");return n
    def far(a,kind):
        """The same model for the distance and for the campaign map: few triangles, one surface, colours in the vertices."""
        big=max(np.ptp(np.concatenate([p["P"].reshape(-1,3) for p in a.parts()]),0));least=min(.42,.085*big);v=[];f=[];N=[];C=[];n=0
        for mat,b in a.sets.items():
            for p in b.parts:
                P=p["P"];R,K=P.shape[:2];q=P.reshape(-1,3);ext=np.sort(np.ptp(q,0));whole=len(p["f"])>=2*(R-1)*(K-1)*.98
                if ext[2]<least or (not whole and mat!="daub") or (ext[1]<.05 and ext[2]<.9) or ext[1]<.028:continue
                base=mean(mat) if mat not in ("gear",) else None;ao=p["ao"]
                if whole:
                    long=np.linalg.norm(np.diff(P,axis=0),axis=2).sum(0).max();round_=np.linalg.norm(np.diff(P,axis=1),axis=2).sum(1).max();r=np.unique(np.round(np.linspace(0,R-1,int(np.clip(min(R,1+long/.55),2 if R<4 else 3,11)))).astype(int));k=np.unique(np.round(np.linspace(0,K-1,int(np.clip(min(K,1+round_/.42),4,26)))).astype(int))
                    G=P[np.ix_(r,k)];ao=ao[np.ix_(r,k)];code=p["code"][np.ix_(r,k)].ravel();A,B=len(r),len(k);i=np.arange((A-1)*B).reshape(A-1,B)[:,:-1].ravel();F=np.stack([i,i+B,i+1,i+1,i+B,i+B+1],1).reshape(-1,3);X=G.reshape(-1,3)
                    want=np.cross(q[p["f"][:,1]]-q[p["f"][:,0]],q[p["f"][:,2]]-q[p["f"][:,0]])
                    if not p.get("orient",True):
                        have=np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]]);j=np.argmax(np.abs(want.sum(0)))
                        if want.sum(0)[j]*have.sum(0)[j]<0:F=F[:,::-1]
                    else:
                        ce=(G.mean(1,keepdims=True)*np.ones_like(G)).reshape(-1,3);have=np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]])
                        if (have*(X[F].mean(1)-ce[F[:,0]])).sum()<0:F=F[:,::-1]
                else:X,F,code=q,p["f"],p["code"].ravel()
                ar=np.linalg.norm(np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]]),axis=1);F=F[ar>1e-8]
                if not len(F):continue
                from loft import normals
                c=np.array([GEAR[kind][int(round(z))] for z in code]) if base is None else np.broadcast_to(base*(p["tint"] if mat not in ("rock","glow") else 1.)**2.2,(len(X),3))
                if base is not None and mat!="glow":
                    if mat=="rock":c=c*(.86+.28*np.sin(X@[5.1,3.3,4.7]+np.sin(X@[2.3,7.1,1.9])*2)[:,None]**2)
                    else:
                        U,W=(p["U"][np.ix_(r,k)],p["V"][np.ix_(r,k)]) if whole else (p["U"],p["V"]);U,W=U.ravel(),W.ravel()
                        if mat in ALONG:U,W=W,U
                        T=small(mat);d_=len(T)/REPEAT.get(mat,2.);c=T[(W*d_).astype(int)%len(T),(U*d_).astype(int)%len(T)]*p["tint"]**2.2
                shade=(.52+.48*ao.ravel())[:,None];v.append(X);f.append(F+n);N.append(normals(X,F));C.append(np.concatenate([np.clip(c*shade,0,1)**(1/2.2),np.ones((len(X),1))],1));n+=len(X)
        return [np.concatenate(z) for z in (v,f,N,C)]
    def save_far(a,out,kind):
        v,f,N,C=a.far(kind);g=Glb.__new__(Glb);g.b=bytearray();g.j={"asset":{"version":"2.0","generator":"Founders of History camps"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":a.name+"_far","mesh":0}],"buffers":[],"bufferViews":[],"accessors":[],"materials":[{"name":"far","pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.9}}]}
        at={"POSITION":g.put(v.astype(np.float32),"VEC3",box=True,target=34962),"NORMAL":g.put(N.astype(np.float32),"VEC3",target=34962),"COLOR_0":g.put(np.clip(C*255+.5,0,255).astype(np.uint8),"VEC4",norm=True,target=34962)};g.j["meshes"]=[{"name":a.name+"_far","primitives":[{"attributes":at,"indices":g.put(f.astype(np.uint32).ravel(),"SCALAR",target=34963),"material":0}]}];g.save(f"{out}/{a.name}_far.glb");return len(f)
    # -------------------------------------------------------------- wood
    def pole(a,p,q,r0,r1=None,n=9,bend=.02,knots=.06,code=WOOD):
        """A peeled pole: a little crooked, with knots."""
        p,q=np.array(p,float),np.array(q,float);L=np.linalg.norm(q-p);m=max(5,int(L/.34)+2);t=np.linspace(0,1,m);w=nrm(np.cross(q-p,a.r.normal(0,1,3)));w2=nrm(np.cross(q-p,w));k=a.r.uniform(0,TAU,3);c=p+(q-p)*t[:,None]+w*(bend*L*.25*np.sin(t*4.2+k[0])*np.sin(t*np.pi))[:,None]+w2*(bend*L*.18*np.sin(t*6.+k[1])*np.sin(t*np.pi))[:,None];r=np.interp(t,[0,1],[r0,r1 if r1 is not None else r0*.8])*(1+knots*np.sin(t*L*5.3+k[2])*np.sin(t*L*2.1+k[0]));a.tub(c,r,code,n);return c
    def trunk(a,p,q,r0,r1=None,ridge=.07,n=20,code=WOOD,point=0.,cut="#d9b98a"):
        """A barked log with sawn or sharpened ends."""
        p,q=np.array(p,float),np.array(q,float);r1=r0*.9 if r1 is None else r1;d=q-p;L=np.linalg.norm(d);d/=L;u=nrm(np.cross(d,[.13,.97,.31] if abs(d[1])<.9 else [1,0,.1]));w=np.cross(d,u);m=max(4,int(L/.26)+1);t=np.linspace(0,1,m);th=ring(n);k=a.r.uniform(0,TAU,4)
        g=1+ridge*(.55*np.sin(th*7+k[0]+t[:,None]*L*.7)+.35*np.sin(th*13+k[1]-t[:,None]*L*1.3)+.5*np.sin(th*3+k[2]+t[:,None]*L*.4));g[:,-1]=g[:,0];r=np.interp(t,[0,1],[r0,r1]);P=p+d*(t*L)[:,None,None]+(u*np.cos(th)[:,None]+w*np.sin(th)[:,None])[None]*(r[:,None]*g)[...,None]
        a.pc.grid(P,U=np.broadcast_to(th*max(r0,r1),P.shape[:2]),V=np.broadcast_to((t*L)[:,None],P.shape[:2]),code=code,ao=np.clip(.60+2.2*(g-.92),.40,1));was=a.dye
        a.dye=was*0+rgb(cut) if cut else was
        for e,s in ((0,-1),(m-1,1)):
            c=P[e].mean(0)
            if point and s>0:tip=q+d*point;K=np.stack([P[e],c+(P[e]-c)*.52+d*point*.52,c+(P[e]-c)*.07+d*point]);a.pc.grid(K,code=code)
            else:c=c+d*s*.004;a.pc.grid(np.stack([P[e],c+(P[e]-c)*.55,np.broadcast_to(c,P[e].shape)]),code=code,ao=.92);a.face(-1,d*s)
        a.dye=was
    def face(a,i,way):
        """Makes a flat part look the right way."""
        p=a.pc.parts[i];P=p["P"].reshape(-1,3);f=p["f"];n=np.cross(P[f[:,1]]-P[f[:,0]],P[f[:,2]]-P[f[:,0]]).sum(0);p["orient"]=False
        if n@np.asarray(way,float)<0:p["f"]=f[:,::-1]
    def plank(a,p,q,w,t,way=UP,warp=.0,code=WOOD):
        """A board from p to q, its broad face towards `way`."""
        p,q=np.array(p,float),np.array(q,float);d=nrm(q-p);n=np.array(way,float);n=nrm(n-d*(n@d));s=np.cross(d,n);m=max(2,int(np.linalg.norm(q-p)/.6)+1);k=np.linspace(0,1,m)[:,None];c=p+(q-p)*k+n*(warp*np.sin(k*np.pi));b=min(.010,w/6,t/3);sec=[(-w/2,-t/2),(-w/2,t/2-b),(-w/2+b,t/2),(w/2-b,t/2),(w/2,t/2-b),(w/2,-t/2),(-w/2,-t/2)];e=1+.03*np.sin(k[:,0]*7+a.r.uniform(0,6));P=np.stack([c+s*x*e[:,None]+n*y for x,y in sec],1);pre=P[:1].mean(1,keepdims=True).repeat(len(sec),1);post=P[-1:].mean(1,keepdims=True).repeat(len(sec),1);h=a.r.uniform(.82,1.)
        a.pc.grid(np.concatenate([pre,P,post]),code=code,ao=h*np.concatenate([[[.8]*len(sec)],np.broadcast_to(np.array([.62,.9,1,1,.9,.62,.62]),(m,len(sec))),[[.8]*len(sec)]]))
        # flat edges: every corner keeps its own light
    def beam(a,p,q,w,h,up=UP):a.plank(p,q,w,h,up)
    # ------------------------------------------------------- cord and cloth
    def rope(a,p,q,r=.014,sag=.0,code=CORD,n=5):
        p,q=np.array(p,float),np.array(q,float);t=np.linspace(0,1,max(3,int(np.linalg.norm(q-p)/.4)+2))[:,None];a.tub(p+(q-p)*t-UP*(4*sag*t*(1-t)),r,code,n)
    def bind(a,c,way,r,turns=4,w=.018,code=CORD):
        """Rope wound round a joint."""
        c=np.array(c,float);d=nrm(np.array(way,float));u=nrm(np.cross(d,[.3,.2,.9]));v=np.cross(d,u);t=np.linspace(0,turns*TAU,turns*9+1)[:,None];a.tub(c+d*((t/TAU-turns/2)*w*1.9)+u*np.cos(t)*r+v*np.sin(t)*r,w,code,5)
    def sheet(a,G,ao=None,code=0,**k):
        """Cloth or hide given as a grid of points, rows from top to bottom. Seen from both sides."""
        p=a.pc.grid(np.asarray(G,float),code=code,ao=ao,**k);p["orient"]=False;return p
    def tufts(a,line,length,n,way=(0,-1,0),out=None,code=TUFT,w=.012,spread=.35):
        """Fur or grass along a line, as one part."""
        line=np.asarray(line,float);L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(line,axis=0),axis=1))];k=np.sort(a.r.uniform(0,L[-1],n));c=np.stack([np.interp(k,L,line[:,i]) for i in range(3)],-1);way=np.array(way,float);t=np.linspace(0,1,3);rows=[]
        for i in range(n):
            d=way+a.r.normal(0,spread,3)+(0 if out is None else np.array(out(c[i]) if callable(out) else out,float));d=nrm(d);l=length*a.r.uniform(.55,1.15);s=nrm(np.cross(d,a.r.normal(0,1,3)))*w;P=c[i]+d*(t[:,None]*l)+way*(t[:,None]**2*l*.35);rows.append(np.stack([P-s*(1-t[:,None]**1.6*.9),P+s*(1-t[:,None]**1.6*.9)],1))
        G=np.concatenate(rows);p=a.pc.grid(G,code=code,ao=np.tile(np.linspace(.5,1,3)[:,None],(n,2)));f=p["f"];p["f"]=f[(f//2).max(1)//3==(f//2).min(1)//3];p["orient"]=False
    def flag(a,p,q,drop,tint="#8c2f1f",mark="#e0d2b0",wave=.05,tatter=.10,n=15,m=16):
        """Cloth hanging from the line p-q with the three claw cuts of the clan."""
        p,q=np.array(p,float),np.array(q,float);x=np.linspace(0,1,n);y=np.linspace(0,1,m);s=nrm(np.cross(q-p,UP));k=a.r.uniform(0,TAU);cut=gaussian_filter1d(a.r.random(n),.8)*tatter*drop;G=p+(q-p)*x[None,:,None]-UP*((y[:,None]*drop)-cut[None]*y[:,None]**6)[...,None]+s*(wave*np.sin(x[None]*5+y[:,None]*4+k)*(.25+y[:,None]))[...,None]
        a.on("cloth",tint).sheet(G,ao=np.clip(.86+.14*np.cos(x[None]*5+y[:,None]*4+k),.6,1))
        if mark:
            w=np.linalg.norm(q-p);a.on("cloth",mark)
            for j in (-1,0,1):
                u=np.linspace(-1,1,10);h=.030*w*np.sqrt(np.clip(1-u**2,0,1))+.002;cx=.5+j*.21+.07*u;cy=.46+.27*u
                for z in (.008,-.008):
                    S=[]
                    for o in (-1,-.3,.3,1):X=cx+o*h/w;S.append(p+(q-p)*X[:,None]-UP*(cy*drop)[:,None]+s*(wave*np.sin(X*5+cy*4+k)*(.25+cy)+z)[:,None])
                    a.sheet(np.stack(S,1))
        a.on("gear")
    def rug(a,c,w,d,mat="rawhide",tint="#b59a78",fur=True,y=.03):
        c=np.array(c,float);t=ring(28);k=a.r.uniform(0,TAU);r=1+.16*np.sin(2*t+k)+.10*np.sin(5*t);r[-1]=r[0];q=np.linspace(0,1,6)[:,None];G=np.stack([c[0]+w*q*r*np.cos(t),c[1]+y*(1-q**2)+0*t+.012*np.sin(q*9+3*t),c[2]+d*q*r*np.sin(t)],-1);p=a.on(mat,tint).sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP);a.on("gear")
        if fur:a.tufts(G[-1],.10,int(26*(w+d)),(0,-.15,0),lambda x:nrm(x-c)*1.2,TUFT,.014,.25)
    # -------------------------------------------------------------- stuff
    def stone(a,c,r,s=(1,1,1),cuts=8,rows=6,cols=9):
        """A field stone: a ball cut flat a few times."""
        was=a.pc;d=a.dye;a.on("rock");t=np.linspace(-PI/2,PI/2,rows);ph=ring(cols)+a.r.uniform(0,TAU);D=np.stack([np.cos(t)[:,None]*np.cos(ph),np.sin(t)[:,None]*np.ones(cols+1),np.cos(t)[:,None]*np.sin(ph)],-1);g=np.ones(D.shape[:2])
        for i in range(cuts):q=nrm(a.r.normal(0,1,3));h=a.r.uniform(.62,.95);x=D@q;g=np.minimum(g,np.where(x>.05,h/np.maximum(x,.05),9.))
        g[:,-1]=g[:,0];g[0]=g[0].mean();g[-1]=g[-1].mean();a.pc.grid(D*g[...,None]*np.array(s,float)*r+np.array(c,float),ao=np.clip(.70+.3*D[...,1],.35,1));a.pc=was;a.dye=d
    def lump(a,c,s,seed=None,n=26,rough=.16,mat="rock"):
        """A large weathered boulder."""
        r=np.random.default_rng(a.r.integers(1<<30) if seed is None else seed);t=np.linspace(-PI/2,PI/2,n);ph=ring(n*2-4);D=np.stack([np.cos(t)[:,None]*np.cos(ph),np.sin(t)[:,None]*np.ones(len(ph)),np.cos(t)[:,None]*np.sin(ph)],-1);g=np.ones(D.shape[:2])
        for i in range(17):q=nrm(r.normal(0,1,3)*[1,.8,1]);h=r.uniform(.66,.96);x=D@q;g=np.minimum(g,np.where(x>.05,h/np.maximum(x,.05),9.))
        for f,am in ((2.3,.10),(5.1,.045),(11.,.018)):k=r.normal(0,f,(3,3));o=r.uniform(0,TAU,3);g=g*(1+rough*am/.1*sum(np.sin(D@k[i]+o[i]) for i in range(3))/3)
        g[:,-1]=g[:,0];g[0]=g[0].mean();g[-1]=g[-1].mean();a.on(mat);P=D*g[...,None]*np.array(s,float)+np.array(c,float);soft=gf(g,(1.6,1.6),mode=("nearest","wrap"));a.pc.grid(P,ao=np.clip(.80+3.2*(g-soft)+.18*D[...,1],.35,1),wear=np.clip((g-soft)*9,0,.8));a.on("gear")
    def floor(a,r,mat="hide",tint="#5c4838",y=.03,z=1.,c=(0,0)):
        th=ring(30);q=np.linspace(1,0,4)[:,None];G=np.stack([c[0]+r*q*np.cos(th),y+0*q*th,c[1]+r*z*q*np.sin(th)],-1);a.on(mat,tint).sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP);a.on("gear")
    def awning(a,A,B,C,D,sag=.12,mat="rawhide",tint="#d9bd98",n=11,m=11,fur=0,thick=.0,tie=True):
        """A cover stretched between four corners (back left, back right, front right, front left)."""
        A,B,C,D=[np.array(q,float) for q in (A,B,C,D)];x=np.linspace(0,1,n)[None,:,None];z=np.linspace(0,1,m)[:,None,None];G=(A*(1-x)+B*x)*(1-z)+(D*(1-x)+C*x)*z;b=np.sin(x*np.pi)*np.sin(z*np.pi);pull=np.sin(x*np.pi)*(z-.5)**2*4+np.sin(z*np.pi)*(x-.5)**2*4;G=G-UP*(sag*b+sag*.35*pull)-(G-(A+B+C+D)/4)*[1,0,1]*.05*pull;k=a.r.uniform(0,TAU);G=G+UP*(.012*np.sin(x*17+k+z*3)*np.sin(z*np.pi));w=np.linalg.norm(B-A);l=np.linalg.norm(D-A);a.on(mat,tint).sheet(G,ao=np.clip(.96+.05*np.sin(x*17+k)[...,0]*np.ones((m,1)),.5,1),U=(x[...,0]*w+0*z[...,0])+a.r.uniform(0,3),V=(z[...,0]*l+0*x[...,0])+a.r.uniform(0,3));a.on("gear")
        if tie:[a.tub([q,q+nrm(q-(A+B+C+D)/4)*.12],.012,CORD,5) for q in (A,B,C,D)]
        if fur:
            for E in (G[-1],G[:,0],G[:,-1]):a.tufts(E,.14,int(fur*np.linalg.norm(E[-1]-E[0])),(0,-1,0),None,TUFT,.014,.3)
        return G
    def bone(a,p,q,r):
        p,q=np.array(p,float),np.array(q,float);d=q-p;t=np.array([0,.03,.09,.2,.8,.91,.97,1]);a.tub(p+d*t[:,None],np.array([.3,1.5,1.35,.85,.80,1.3,1.5,.3])*r,BONE,7)
    def barrel(a,c,r,h,way=UP,open_=False,tint="#c9a77c",n=20):
        c=np.array(c,float);d=nrm(np.array(way,float));e=nrm(np.cross(d,[.2,.1,.97]));w=np.cross(d,e);f=lambda P:c+P[...,0:1]*e+P[...,1:2]*w+P[...,2:3]*d
        th=ring(n);z=np.linspace(0,1,9);R=r*(.82+.18*np.sin(z*np.pi)**.9);P=np.stack([R[:,None]*np.cos(th),R[:,None]*np.sin(th),np.broadcast_to((z*h)[:,None],(9,n+1))],-1);a.on("timber",tint);st=np.tile([1.,.86],n//2+1)[:n+1];a.pc.grid(f(P),U=np.broadcast_to(th*r*1.7,P.shape[:2]),V=np.broadcast_to((z*h)[:,None],P.shape[:2]),ao=.9*st[None]*np.ones((9,1)))
        lid=h*(.30 if open_ else .96);a.pc.grid(f(np.stack([np.stack([q*np.cos(th),np.sin(th)*q,0*th+(h if i==0 else lid)],-1) for i,q in enumerate((r*.80,r*.80,r*.4,0.))])),ao=.75);a.face(-1,d);a.on("gear")
        for q in (.10,.30,.70,.90):x=r*(.82+.18*np.sin(q*np.pi)**.9)+.004;a.rod([(h*q-.022,x-.004),(h*q-.022,x+.006),(h*q+.022,x+.006),(h*q+.022,x-.004)],METAL,n,axis=f)
    def crate(a,c,s,yaw=0.,tint="#b8946a"):
        """Boarded box; c is the middle of its floor."""
        w,h,d=s;K=lambda x,y,z:np.array(c,float)+turn(V(x,y,z),yaw);n=3;a.on("timber",tint)
        for i in range(n):
            y=h*(i+.5)/n
            for z in (-d/2,d/2):a.plank(K(-w/2,y,z),K(w/2,y,z),h/n*.93,.025,turn(V(0,0,np.sign(z)),yaw))
            for x in (-w/2,w/2):a.plank(K(x,y,-d/2),K(x,y,d/2),h/n*.93,.025,turn(V(np.sign(x),0,0),yaw))
            a.plank(K(-w/2,h,-d/2+d*(i+.5)/n),K(w/2,h,-d/2+d*(i+.5)/n),d/n*.95,.025,UP)
        for x in (-w/2,w/2):
            for z in (-d/2,d/2):a.plank(K(x,0,z),K(x,h,z),.07,.055,turn(V(np.sign(x),0,np.sign(z)),yaw))
        a.on("gear")
    def sack(a,c,r,h=None,tint="#b79f78",lean=.0,mat="cloth"):
        c=np.array(c,float);h=h or r*2.1;u=np.linspace(0,1,12);th=ring(18);k=a.r.uniform(0,TAU,3);R=r*np.interp(u,[0,.06,.25,.55,.80,.88,.93,1],[0,.80,1.,.96,.55,.22,.26,.42]);g=1+.06*np.sin(3*th+k[0])[None]*np.sin(u*np.pi)[:,None]+.05*np.sin(9*th+k[1])[None]*smooth(.6,.9,u)[:,None];g[:,-1]=g[:,0];P=np.stack([R[:,None]*g*np.cos(th)+lean*u[:,None]**2*h,np.broadcast_to((u*h)[:,None],g.shape),R[:,None]*g*np.sin(th)],-1)+c;a.on(mat,tint);a.pc.grid(P,ao=np.clip(.72+.3*np.sin(u*np.pi)[:,None]*np.ones(19),.4,1));a.on("gear");a.bind(c+V(lean*.77*h,h*.88,0),UP,r*.25,2,.010)
    def pot(a,c,r,h=None,feet=True,handle=True,soup="#6d5a2e",code=METAL):
        """A round-bellied cauldron standing at c."""
        c=np.array(c,float);h=h or r*1.35;f=lambda P:c+P[...,[0,2,1]]
        a.rod([(.0,0),(.02*h,r*.45),(.18*h,r*.86),(.42*h,r*1.0),(.72*h,r*.93),(.90*h,r*.80),(.97*h,r*.86),(h,r*.90),(.97*h,r*.78),(.80*h,r*.80)],code,26,axis=f)
        if soup:
            th=ring(20);G=np.stack([np.stack([c[0]+q*np.cos(th),0*th+c[1]+.80*h+.006*np.sin(th*5+q*30),c[2]+q*np.sin(th)],-1) for q in np.linspace(r*.80,0,5)]);a.on("mudplaster",soup).sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP);a.on("gear")
        if handle:t=np.linspace(0,np.pi,13);a.tub(c+np.stack([r*.92*np.cos(t),h*.95+r*.75*np.sin(t),0*t],-1),r*.035,code,6)
        if feet:[a.tub([c+V(r*.6*np.cos(q),h*.12,r*.6*np.sin(q)),c+V(r*.72*np.cos(q),-h*.12,r*.72*np.sin(q))],r*.07,code,7) for q in (.5,2.6,4.7)]
    def wheel(a,c,r,axis=(1,0,0),spokes=8,tint="#b08d62"):
        c=np.array(c,float);d=nrm(np.array(axis,float));u=nrm(np.cross(d,[0,1,.01]));v=np.cross(d,u);t=np.linspace(0,TAU,31)[:,None];a.on("timber",tint).tub(c+u*np.cos(t)*r+v*np.sin(t)*r,r*.075,WOOD,8);a.tub([c-d*r*.16,c+d*r*.16],r*.14,WOOD,12)
        for i in range(spokes):q=i/spokes*TAU;a.tub([c+(u*np.cos(q)+v*np.sin(q))*r*.10,c+(u*np.cos(q)+v*np.sin(q))*r*.97],r*.045,WOOD,6)
        a.on("gear").tub(c+u*np.cos(t)*r*1.07+v*np.sin(t)*r*1.07,r*.022,METAL,5)
    def ladder(a,p,q,w,n,r=.035,tint="#a98a63"):
        p,q=np.array(p,float),np.array(q,float);s=nrm(np.cross(q-p,UP if abs(nrm(q-p)[1])<.95 else V(0,0,1)))*w/2
        for k in (-1,1):a.on("timber",tint).pole(p+s*k,q+s*k,r)
        for i in range(n):
            c=p+(q-p)*((i+.7)/n);a.on("timber",tint).pole(c-s*1.25,c+s*1.25,r*.75,r*.7,n=6);a.on("gear");[a.bind(c+s*k,nrm(q-p),r*1.15,2,.009) for k in (-1,1)]
    def target(a,c,way,r,paint=None):
        """A round shield hung on a wall."""
        c=np.array(c,float);d=nrm(np.array(way,float));u=nrm(np.cross(UP,d));v=np.cross(d,u);t=ring(26);q=np.linspace(1,0,5)[:,None];rim=(u*np.cos(t)[:,None]+v*np.sin(t)[:,None]);G=c+rim[None]*(r*q)[...,None]+d*(.09*(1-q[...,None]**2));a.on("timber",paint or "#8a6a47").sheet(G,U=(G-c)@u,V=(G-c)@v);a.pc.parts[-1]["swap"]=False;a.face(-1,d);a.on("gear").tub(c+rim*r,.024,LEATHER,6);a.ball(c+d*.10,r*.24,METAL,(1,1,1),12)
        for i in range(8):x=i/8*TAU;a.ball(c+(u*np.cos(x)+v*np.sin(x))*r*.86+d*.035,.020,METAL,(1,1,1),6)
    def claws(a,f,y0,y1,x,w=.05,tint="#7c2a1c",slant=.10):
        """The clan's three claw cuts painted on a curved wall; f(x,y) gives the point."""
        a.on("cloth",tint)
        for j in (-1,0,1):
            u=np.linspace(1,-1,12);h=w*np.sqrt(np.clip(1-u**2,0,1))+.002;cx=x*(j*.36+slant*u);cy=(y0+y1)/2+(y1-y0)/2*u;a.sheet(np.stack([np.array([f(X+o*k,y) for X,y,k in zip(cx,cy,h)]) for o in (-1,-.4,.4,1)],1))
        a.on("gear")
    def ball(a,c,r,code=METAL,s=(1,1,1),n=16,rough=0.):
        """As in arms.py, with as many rows as its size deserves."""
        m=max(4,n//2+1);t=np.linspace(-PI/2,PI/2,m);ph=ring(n);P=np.stack([np.cos(t)[:,None]*np.cos(ph),np.cos(t)[:,None]*np.sin(ph),np.sin(t)[:,None]*np.ones(n+1)],-1);a.pc.grid(np.array(c)+P*r*np.array(s),code=code)
    def dots(a,q,way,s=.009,code=METAL):
        """Nail heads and spots: low six-sided domes."""
        d=nrm(np.array(way,float));u=nrm(np.cross(d,[.31,.2,.93]));w=np.cross(d,u);th=ring(6)
        for p in q:a.pc.grid(np.stack([np.array(p,float)+(u*np.cos(th)[:,None]+w*np.sin(th)[:,None])*s*k+d*s*h for k,h in ((1,0),(.72,.62),(0,.9))]),code=code);a.face(-1,d)
    def light(a,c,r,tint="#ffb45a"):a.on("glow",tint);a.ball(c,r,0,(1,1,1),10);a.on("gear")
