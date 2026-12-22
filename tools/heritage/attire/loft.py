"""Garment surfaces lofted round the body: ray-measured body profiles, hanging
cloth, sleeves, legs, shoes and headgear as metre-mapped grids."""
import numpy as np
from scipy.ndimage import gaussian_filter
from rig import *
TAU=2*np.pi

def _lib():
    import ctypes,subprocess,tempfile
    here=os.path.dirname(os.path.abspath(__file__));so=os.path.join(tempfile.gettempdir(),"attire_ray.so")
    if not os.path.exists(so) or os.path.getmtime(so)<os.path.getmtime(here+"/ray.c"):subprocess.check_call(["gcc","-O3","-march=native","-ffast-math","-shared","-fPIC","-o",so,here+"/ray.c","-lm"])
    return ctypes.CDLL(so)
LIB=_lib()
def cast(o,d,v,f,lim=1e9,first=False):
    """Outermost hit distance of rays o+t*d on triangles, 0 when none."""
    import ctypes
    o=np.ascontiguousarray(np.broadcast_to(o,d.shape),dtype=np.float64);d=np.ascontiguousarray(d,dtype=np.float64);out=np.zeros(d.shape[:-1])
    a,b_,c=v[f[:,0]],v[f[:,1]],v[f[:,2]];ce=(a+b_+c)/3;r2=np.max([((q-ce)**2).sum(1) for q in (a,b_,c)],0)*1.01+1e-9
    T=np.ascontiguousarray(np.concatenate([a,b_-a,c-a,ce,r2[:,None]],1),dtype=np.float64);D=ctypes.POINTER(ctypes.c_double)
    LIB.cast(ctypes.c_int(out.size),o.ctypes.data_as(D),d.ctypes.data_as(D),ctypes.c_int(len(T)),T.ctypes.data_as(D),ctypes.c_double(lim),ctypes.c_int(first),out.ctypes.data_as(D));return out

def fill(r):
    """Fill rays that found nothing from their neighbours on the ring."""
    r=r.copy();n=r.shape[1]
    for row in r:
        ok=row>0
        if ok.all() or not ok.any():continue
        x=np.arange(n);row[~ok]=np.interp(x[~ok],x[ok],row[ok],period=n)
    for k in range(1,len(r)):
        if not r[k].any():r[k]=r[k-1]
    return r
def blur(r,a,b):
    q=r[:,:-1];p=np.concatenate([q[:,-24:],q,q[:,:24]],1);o=gaussian_filter(p,(a,b),mode="nearest")[:,24:-24]
    return np.concatenate([o,o[:,:1]],1)

class Shape:
    """Body measurements for one sex, reused by all cuts."""
    def __init__(s,sex):
        s.b=b=Body(sex);s.sex=sex;s.m=sex=="male"
        j=b.idx;arm=[i for n,i in j.items() if any(t in n for t in ["lowerarm","hand","index","middle","ring","pinky","thumb"])]
        up=[j["upperarm_l"],j["upperarm_r"]];x=abs(b.v[:,0]);s.sx=b.jp["upperarm_l"][0]
        out=(b.W[:,arm].sum(1)>.3)|((b.W[:,up].sum(1)>.5)&(x>s.sx+.012))
        s.torso=b.f[~out[b.f].any(1)&(b.v[b.f][:,:,1]<b.jp['neck_01'][1]+.045).all(1)]
        s.legs={}
        for sd,sg in (("l",1),("r",-1)):s.legs[sd]=b.f[(b.v[b.f][:,:,0]*sg>.004).all(1)&(b.v[b.f][:,:,1]<1.05).all(1)]
        s.armf={sd:b.f[(b.v[b.f][:,:,0]*sg>s.sx-.03).all(1)] for sd,sg in (("l",1),("r",-1))}
        s.headf=b.f[(b.v[b.f][:,:,1]>(1.56 if s.m else 1.52)).all(1)]
        s.yc=1.375 if s.m else 1.345;s.zc=-.015
        s.N=112;s.th=np.arange(s.N+1)/s.N*TAU-np.pi   # theta 0 = front (+z), seam at the back
        s.waist=1.10 if s.m else 1.12;s.hip=.95 if s.m else .93;s.crotch=.86 if s.m else .84
        ay=.045 if s.m is False else 0.;s.hz=-.004;s.hy=lambda y:y-ay;s.hk=1. if s.m else .965
        # torso radius tables
        s.ys=np.arange(.02,s.yc+.001,.01);c,sn=np.cos(s.th),np.sin(s.th)
        d=np.stack([sn,0*sn,c],-1);D=np.broadcast_to(d,(len(s.ys),s.N+1,3))
        O=np.zeros_like(D).copy();O[...,1]=s.ys[:,None];O[...,2]=s.zc
        s.rb=blur(fill(cast(O,D,b.v,s.torso)),1.,1.5)
        s.ph=np.radians(np.arange(0,89.1,1.5));P=s.ph[:,None]
        D=np.stack([np.cos(P)*sn,np.sin(P)*np.ones_like(sn),np.cos(P)*c],-1);O=np.zeros_like(D);O[...,1]=s.yc;O[...,2]=s.zc
        r=cast(O,D,b.v,s.torso)
        # shoulder caps where the arm was cut away
        for sg in (1,-1):
            S=np.array([sg*(s.sx+.012),b.jp["upperarm_l"][1]-.012,b.jp["upperarm_l"][2]+.012]);R=.063 if s.m else .053
            L=S-np.array([0,s.yc,s.zc]);tc=(D*L).sum(-1);h=R*R-((L*L).sum()-tc*tc);r=np.where(h>0,np.maximum(r,tc+np.sqrt(np.maximum(h,0))),r)
        s.rd=blur(fill(r),1.2,1.6)
    def body_r(s,y):
        y=np.clip(np.asarray(y,float),s.ys[0],s.ys[-1]);k=(y-s.ys[0])/.01;i=np.clip(k.astype(int),0,len(s.ys)-2);t=(k-i)[...,None]
        return s.rb[i]*(1-t)+s.rb[i+1]*t

class Piece:
    """Collects grids into one mesh. Codes: 0 cloth, 1 second cloth, 2 leather,
    3 metal, 4 fur, 5 bone, 6 wood, 7 cord."""
    def __init__(s,shape,name):s.s=shape;s.name=name;s.parts=[]
    def grid(s,P,U=None,V=None,E=None,L=None,code=0,W=None,keep=None,ao=None,flip=False,sim=None,wear=None):
        """P rows x cols x 3."""
        P=np.asarray(P,float);R,C=P.shape[:2]
        if U is None:
            du=np.linalg.norm(np.diff(P,axis=1),axis=2).mean(0);U=np.broadcast_to(np.concatenate([[0],np.cumsum(du)]),(R,C))
        if V is None:
            dv=np.linalg.norm(np.diff(P,axis=0),axis=2).mean(1);V=np.broadcast_to(np.concatenate([[0],np.cumsum(dv)])[:,None],(R,C))
        if E is None:E=np.full((R,C),1.)
        if L is None:L=U
        code=np.broadcast_to(np.asarray(code,float),(R,C)).copy();ao=np.broadcast_to(np.asarray(1. if ao is None else ao,float),(R,C));wear=np.broadcast_to(np.asarray(0. if wear is None else wear,float),(R,C))
        i=np.arange((R-1)*C).reshape(R-1,C)[:,:-1].ravel();q=np.stack([i,i+C,i+1,i+1,i+C,i+C+1],1).reshape(-1,3)
        if flip:q=q[:,::-1]
        s.parts.append(dict(P=P,U=U,V=V,E=E,L=L,code=code,ao=ao,wear=wear,f=q,W=W,keep=keep,sim=sim))
        return s.parts[-1]
    def lighter(s):
        """The same piece for the middle distance: every grid thinned out, trimmings reduced to a few."""
        q=Piece(s.s,s.name);tiny=0;least=min(.016,max(np.ptp(p["P"].reshape(-1,3),0).max() for p in s.parts)*.7)
        for p in s.parts:
            P=p["P"];R,C=P.shape[:2];size=np.ptp(P.reshape(-1,3),0).max()
            if size<least:continue
            wide=1.
            if C<=5 and R<=9 and size<.60:
                tiny+=1
                if tiny%4:continue
                wide=2.3
            r=np.unique(np.round(np.linspace(0,R-1,max(3 if R>3 else R,int(round(R/ (3.2 if R>8 else 2.0)))+1))).astype(int));c=np.unique(np.round(np.linspace(0,C-1,max(min(C,3 if C<=5 else 5),int(round((C-1)/3.0))+1))).astype(int))
            quads=np.zeros((R-1,C-1));i=p["f"].min(1);rr,cc=i//C,i%C;ok=(rr<R-1)&(cc<C-1);np.add.at(quads,(rr[ok],cc[ok]),1)
            G=P[np.ix_(r,c)]
            if wide>1:m=G.mean(1,keepdims=True);G=m+(G-m)*wide
            n=dict(p);n["P"]=G
            for k in ("U","V","E","L","code","ao","wear"):n[k]=p[k][np.ix_(r,c)]
            if p["W"] is not None and not isinstance(p["W"],str):n["W"]=p["W"].reshape(R,C,-1)[np.ix_(r,c)].reshape(len(r)*len(c),-1)
            flip=1;a=len(r);b=len(c);j=np.arange((a-1)*b).reshape(a-1,b)[:,:-1];keep=np.array([[quads[r[x]:r[x+1],c[y]:c[y+1]].mean()>.9 for y in range(b-1)] for x in range(a-1)]);j=j[keep]
            f=np.stack([j,j+b,j+1,j+1,j+b,j+b+1],1).reshape(-1,3)
            if len(p["f"]) and len(f):
                nn=lambda X,F:np.cross(X[F[:,1]]-X[F[:,0]],X[F[:,2]]-X[F[:,0]]).sum(0)
                k0=p["f"][0];o0=(k0.max()-k0.min());first=p["f"][0];same=(first[1]-first[0])%C==0 if True else True
                if not same:f=f[:,::-1]
            n["f"]=f
            if len(f):q.parts.append(n)
        return q
    def mesh(s,name=None):
        b=s.s.b;v=[];f=[];uv=[];uv2=[];col=[];W=[];n=0;N=[]
        for p in s.parts:
            P=p["P"].reshape(-1,3);v.append(P)
            fn=p["f"];ce=p["P"].mean(1,keepdims=True)*np.ones_like(p["P"]);ce=ce.reshape(-1,3)
            if p.get("orient",True):
                nn=np.cross(P[fn[:,1]]-P[fn[:,0]],P[fn[:,2]]-P[fn[:,0]])
                if (nn*(P[fn].mean(1)-ce[fn[:,0]])).sum()<0:fn=fn[:,::-1]
            a=np.linalg.norm(np.cross(P[fn[:,1]]-P[fn[:,0]],P[fn[:,2]]-P[fn[:,0]]),axis=1);fn=fn[a>1e-10]
            N.append(normals(P,fn));f.append(fn+n);n+=len(P)
            uv.append(np.stack([p["U"].ravel(),p["V"].ravel()],1));uv2.append(np.stack([p["E"].ravel(),P[:,0]],1))
            col.append(np.stack([p["ao"].ravel(),np.full(len(P),1. if p.get("kind")=="sleeve" else 0.),p["code"].ravel()/8.,P[:,1]/2.],1))
            w=p["W"]
            if w is None:w=b.weights(P,keep=p["keep"])
            elif isinstance(w,str):w=np.eye(b.nj)[b.idx[w]][None].repeat(len(P),0)
            W.append(w.reshape(-1,b.nj))
        return dict(name=name or s.name,v=np.concatenate(v),f=np.concatenate(f),n=np.concatenate(N),uv=np.concatenate(uv),uv2=np.concatenate(uv2),col=np.concatenate(col),W=np.concatenate(W))

def smooth(a,b,x):t=np.clip((np.asarray(x,float)-a)/(b-a),0,1);return t*t*(3-2*t)

def folds(th,n,seed,sharp=1.6):
    """Irregular fold profile round a ring, about -1..1."""
    r=np.random.default_rng(seed);w=np.zeros_like(th)
    a=th+.16*np.sin(2*th+r.uniform(0,TAU))+.10*np.sin(3*th+r.uniform(0,TAU))
    for k,g in ((n,1.),(n+3,.55),(max(2,n-4),.5)):w=w+g*np.cos(k*a+r.uniform(0,TAU))
    w/=1.6;return np.sign(w)*abs(w)**(1/sharp)

def torso(s,pc,hem,ease=.012,neck=(.085,.075,.07),belt=None,flare=.12,nf=11,amp=.02,seed=1,code=0,front=None,hemwave=0,edge=True,top=None,blouse=.012,sleeveless=0.,dy=.014,fitted=0.,vsplit=None,drop=None,hemcurve=None,trimneck=True):
    """Body of a tunic, gown or coat, from the neck opening down to the hem.
    neck: half widths side/front/back. belt: height of the belt or None.
    front: half angle in degrees of an open front. top: strapless top height."""
    th=s.th;C=len(th);c,sn=np.cos(th),np.sin(th)
    rows=[]
    if top is None:
        r=s.rd+ease*(1+.3*np.sin(s.ph)[:,None]);hz=r*np.cos(s.ph)[:,None]
        e=1/np.sqrt((sn/neck[0])**2+(c/np.where(c>0,neck[1],neck[2]))**2)
        # highest elevation at which the cloth still reaches the opening
        pm=np.zeros(C)
        for i in range(C):
            k=np.nonzero((hz[:,i]<e[i])&(s.ph>.5))[0];k=k[0]-1 if len(k) else len(s.ph)-2
            if k<len(s.ph)-1:
                h0,h1=hz[k,i],hz[k+1,i];pm[i]=s.ph[k]+(s.ph[k+1]-s.ph[k])*np.clip((h0-e[i])/max(h0-h1,1e-6),0,1)
            else:pm[i]=s.ph[k]
        pm=blur(pm[None].repeat(3,0),0,1.2)[1]
        nr=22
        for t in np.linspace(1,0,nr,endpoint=False):
            p=pm*(t**.85);k=p/np.radians(1.5);i=np.clip(k.astype(int),0,len(s.ph)-2);w=k-i;ix=np.arange(C)
            R=r[i,ix]*(1-w)+r[i+1,ix]*w
            rows.append(np.stack([R*np.cos(p)*sn,s.yc+R*np.sin(p),s.zc+R*np.cos(p)*c],-1))
        y0=s.yc
    else:y0=top
    low=np.arange(y0,hem-1e-6,-dy);low=np.linspace(y0,hem,max(2,len(low)))
    B=s.body_r(low)+ease;R=np.zeros_like(B);cur=B[0].copy();fo=folds(th,nf,seed);fo2=folds(th,nf+5,seed+9)
    by=belt
    for i,y in enumerate(low):
        if i:
            d=low[i-1]-y
            if by is None:
                lim=cur+flare*d*smooth(s.yc,s.hip,y)-fitted*d*6*np.maximum(cur-B[i],0)
                cur=np.maximum(B[i],lim)
            elif y>by:cur=np.maximum(B[i],cur-.0*d)
            else:cur=np.maximum(B[i]*1.0,cur+(flare)*d)
        Rr=cur.copy()
        if by is not None and abs(y-by)<.20:
            tight=s.body_r(np.array([by]))[0]+ease*.55
            if y>=by:
                t=smooth(by+.13,by+.004,y);puff=blouse*np.sin(np.pi*np.clip((y-by)/.13,0,1))*(1+.5*fo2)
                Rr=np.maximum(Rr*(1-t)+tight*t+puff,B[i]*.0+s.body_r(np.array([y]))[0]+ease*.5)
            elif i and low[i-1]>=by:cur=tight.copy();Rr=cur.copy()
        a=amp*smooth(by if by is not None else s.hip+.10,hem,y)**.8+amp*.10*smooth(s.yc,s.yc-.2,y)
        Rr=Rr+a*(fo*.75+.4*fo2*smooth(hem+.35,hem,y))+a*.55
        Rr=np.maximum(Rr,B[i]-ease*.35)
        R[i]=Rr
    R=blur(R,.8,.6)
    if hemcurve is not None:hc=hemcurve(th)
    else:hc=np.zeros(C)
    if hemwave:hc=hc+hemwave*(folds(th,9,seed+3)*.5+.5*folds(th,23,seed+4))
    zc=s.zc
    for i,y in enumerate(low[1:] if top is None else low):
        k=i+1 if top is None else i
        yy=y+hc*smooth(low[0],hem,y)**2
        rows.append(np.stack([R[k]*sn,yy,zc+R[k]*c],-1))
    P=np.array(rows)
    if top is None:
        Q=gaussian_filter(P,(3.5,0,0),mode="nearest");w=np.exp(-((np.arange(len(P))-nr)/5.)**2)[:,None,None];P=P*(1-w)+Q*w
    if drop is not None:P=drop(P)
    if front:
        # open front: columns run from the left edge round the back to the right edge
        Q=np.empty_like(P)
        for k in range(len(P)):
            g=front(P[k,:,1].mean()) if callable(front) else (front,front);a0,a1=np.radians(g[0]),TAU-np.radians(g[1])
            new=np.linspace(a0,a1,C);new=np.where(new>np.pi,new-TAU,new)
            for a in range(3):Q[k,:,a]=np.interp(new,th,P[k,:,a])
        P=Q
    dv=np.linalg.norm(np.diff(P,axis=0),axis=2);V=np.concatenate([np.zeros((1,P.shape[1])),np.cumsum(dv,0)]);top_d=V;bot=V[-1:]-V
    E=np.minimum(bot,top_d if trimneck else 1.) if edge else np.full(V.shape,1.)
    rad=.17;U=np.broadcast_to((th if not front else np.linspace(-np.pi,np.pi,P.shape[1]))[None]*rad,V.shape).copy()
    grow=np.linalg.norm(np.diff(P,axis=1),axis=2).sum(1)/(TAU*rad);U=U*np.clip(grow,.6,None)[:,None]
    if front:
        du=np.linalg.norm(np.diff(P,axis=1),axis=2);cu=np.concatenate([np.zeros((len(P),1)),np.cumsum(du,1)],1);fe=np.minimum(cu,cu[:,-1:]-cu);E=np.minimum(E,fe);U=cu
    ao=np.ones(V.shape)
    if by is not None:
        y=P[...,1];ao=1-.35*np.exp(-((y-by)/.03)**2)
    ao=ao*(1-.12*smooth(.0,-1.,np.broadcast_to(fo if P.shape[1]==C else np.zeros(P.shape[1]),V.shape))*smooth(s.hip+.1,hem,P[...,1]))
    p=pc.grid(P,U,V,E,U,code,ao=ao,flip=False)
    p["kind"]="torso";p["belt"]=by
    return p

def hemroll(pc,p,which=("bottom","top"),depth=.012,th=.004):
    """Turn the edges in so that the cloth shows its thickness."""
    P=p["P"];R,C=P.shape[:2];G=[P];ex={k:[p[k]] for k in ("U","V","E","L","code","ao","wear")}
    n=normals(P.reshape(-1,3),p["f"]).reshape(P.shape)
    if p.get("inside"):n=-n
    if "bottom" in which:
        a=P[-1]-n[-1]*th;d=P[-3]-P[-1];d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9);G+= [a[None],(a+d*depth-n[-1]*th*.5)[None]]
        for k in ex:ex[k]+=[p[k][-1:]]*2
    if "top" in which:
        a=P[0]-n[0]*th;d=P[2]-P[0];d/=np.maximum(np.linalg.norm(d,axis=1,keepdims=True),1e-9);G=[(a+d*depth-n[0]*th*.5)[None],a[None]]+G
        for k in ex:ex[k]=[p[k][:1]]*2+ex[k]
    p["P"]=np.concatenate(G);
    for k in ex:p[k]=np.concatenate(ex[k])
    if p.get("W") is not None and not isinstance(p["W"],str):
        W=p["W"].reshape(R,C,-1);p["W"]=np.concatenate(([W[:1]]*2 if "top" in which else [])+[W]+([W[-1:]]*2 if "bottom" in which else [])).reshape(-1,W.shape[-1])
    R=len(p["P"]);i=np.arange((R-1)*C).reshape(R-1,C)[:,:-1].ravel();q=np.stack([i,i+C,i+1,i+1,i+C,i+C+1],1).reshape(-1,3)
    p["f"]=q if not p.get("flip") else q[:,::-1];p["roll"]=(2 if "top" in which else 0,2 if "bottom" in which else 0);return p

def sleeve(s,pc,side,end,ease=.014,cuff=None,code=0,seed=1,wrinkle=.004,start=-.055,flare=0.,edge=True,hang=0.,n=44,puff=0.):
    """Arm tube from inside the armhole to `end` (0 shoulder, 1 wrist)."""
    b=s.b;sg=1 if side=="l" else -1;S=b.jp["upperarm_"+side];H=b.jp["hand_"+side];E_=b.jp["lowerarm_"+side]
    L=abs(H[0]-S[0]);x=np.linspace(start,L*end,max(6,int((L*end-start)/.0095)))
    ph=np.arange(n+1)/n*TAU;D=np.stack([0*ph,np.cos(ph),np.sin(ph)],-1)
    t=np.clip(x/L,-.2,1.05);ctr=np.stack([S[0]+sg*x,np.interp(x,[0,abs(E_[0]-S[0]),L],[S[1]-.012,E_[1],H[1]]),np.interp(x,[0,abs(E_[0]-S[0]),L],[S[2]+.008,E_[2],H[2]])],-1)
    O=np.broadcast_to(ctr[:,None],(len(x),n+1,3)).copy();DD=np.broadcast_to(D,(len(x),n+1,3))
    r=cast(O,DD,b.v,s.armf[side]);
    lim=.075 if s.m else .062
    k0=np.argmax(x>.012);r=fill(r);r=np.where(x[:,None]<.10,np.minimum(r,lim+.012),r);r[:k0]=r[k0][None]*(.80+.20*smooth(start,.012,x[:k0]))[:,None];r=blur(r,1.6,1.4)
    e=ease+flare*smooth(L*.45,L*end,x)
    if cuff is not None:e=e*(1-smooth(L*end-.10,L*end-.01,x))+cuff*smooth(L*end-.10,L*end-.01,x)
    e=e*(.35+.65*smooth(.0,.11,x))
    e=e+puff*np.sin(np.pi*np.clip(x/(L*end),0,1))
    R=r+e[:,None]
    rg=np.random.default_rng(seed+(0 if side=="l" else 50));el=abs(E_[0]-S[0])
    wr=np.zeros_like(R)
    for k in range(9):
        c0=rg.uniform(.02,L*end);sl=rg.uniform(-.035,.035);a0=rg.uniform(0,TAU);w=rg.uniform(.007,.013)
        g=(.6+1.0*np.exp(-((c0-el)/.07)**2)+.8*np.exp(-((c0-L*end)/.08)**2 if cuff is not None else 0))
        wr+=g*np.exp(-((x[:,None]-c0-sl*np.cos(ph-a0))/w)**2)*(.6+.4*np.cos(ph-a0))
    R=R+wrinkle*wr*np.clip(e/ .014,.3,1.6)[:,None]
    P=O+DD*R[...,None]
    if hang:P[...,1]-=hang*smooth(L*.35,L*end,x)[:,None]*np.maximum(-np.cos(ph),0)
    dv=np.linalg.norm(np.diff(P,axis=0),axis=2);V=np.concatenate([np.zeros((1,n+1)),np.cumsum(dv,0)]);E=V[-1:]-V if edge else np.full(V.shape,1.)
    U=np.broadcast_to(ph*.055,V.shape);ao=1-.25*np.exp(-((x[:,None]-.0)/.02)**2)*np.ones(V.shape)
    p=pc.grid(P,U,V,E,U,code,ao=ao,flip=sg<0);p["flip"]=sg<0;p["kind"]="sleeve";p["side"]=side
    return p

def leg(s,pc,side,y0,y1,ease=.012,code=0,seed=1,wrinkle=.004,cuff=None,n=44,flare=0.,edge=True,wrapn=0,keep=None,dy=.012,offset=None):
    b=s.b;sg=1 if side=="l" else -1;ys=np.linspace(y0,y1,max(3,int(abs(y0-y1)/dy)));T,K,F=b.jp["thigh_"+side],b.jp["calf_"+side],b.jp["foot_"+side]
    cx=sg*np.interp(ys,[.1,.5,.85,1.0],[.105,.112,.106,.10]);cz=np.interp(ys,[.08,.15,.35,.55,.85,1.0],[-.085,-.09,-.09,-.045,-.03,-.03])
    ph=np.arange(n+1)/n*TAU-np.pi;D=np.stack([np.sin(ph),0*ph,np.cos(ph)],-1)
    O=np.stack([cx,ys,cz],-1)[:,None].repeat(n+1,1);DD=np.broadcast_to(D,O.shape)
    r=cast(O,DD,b.v,s.legs[side]);
    # stop the inner thigh at the middle plane
    inner=np.where(-sg*D[:,0]>.05,(abs(cx)[:,None]-.004)/np.maximum(-sg*D[:,0],.05),9.)
    r=blur(fill(np.minimum(r,inner+.0)),1.2,1.2)
    e=ease+flare*smooth(y0,y1,ys)
    if cuff is not None:t=smooth(y1+.10,y1+.012,ys);e=e*(1-t)+cuff*t
    R=r+e[:,None];rg=np.random.default_rng(seed+(0 if side=="l" else 70));wr=np.zeros_like(R)
    for k in range(int(4+18*abs(y0-y1))):
        c0=rg.choice([rg.uniform(y1,y0),rg.normal(K[1],.05),rg.normal(y1+.05,.04)]);a0=rg.uniform(0,TAU);sl=rg.uniform(-.04,.04);w=rg.uniform(.007,.014)
        wr+=np.exp(-((ys[:,None]-c0-sl*np.cos(ph-a0))/w)**2)*(.55+.45*np.cos(ph-a0))
    R=R+wrinkle*wr*np.clip(e/.012,.2,2)[:,None]
    if wrapn:
        q=(ys[:,None]/ (abs(y0-y1)/wrapn)+ph/TAU)%1;R=R+.0035*q
    if offset is not None:R=R+offset(ys[:,None],ph[None])
    R=np.minimum(R,inner+.018)
    P=O+DD*R[...,None];dv=np.linalg.norm(np.diff(P,axis=0),axis=2);V=np.concatenate([np.zeros((1,n+1)),np.cumsum(dv,0)]);E=np.minimum(V[-1:]-V,9) if edge else np.full(V.shape,1.)
    U=np.broadcast_to(ph*.075,V.shape);ao=np.ones(V.shape)
    if wrapn:ao=.55+.45*smooth(0,.25,q)
    p=pc.grid(P,U,V,E,U,code,ao=ao,keep=keep);p["kind"]="leg";p["side"]=side;return p

def shoe(s,pc,side,top,ease=.006,shaft=.008,code=0,sole=.012,n=56,seed=1,toe=.0,slouch=0.,heel=0.):
    """Turned shoe or boot: shaft rows, then rays fanning from the ankle to the sole."""
    b=s.b;sg=1 if side=="l" else -1;ph=np.arange(n+1)/n*TAU-np.pi;f=s.legs[side];c0=np.array([sg*.112,.055,-.03])
    rows=[]
    if top>.115:
        ys=np.linspace(top,.115,max(3,int((top-.115)/.01)));cx=sg*np.interp(ys,[.1,.5],[.108,.112]);cz=np.interp(ys,[.08,.15,.35,.55],[-.085,-.09,-.09,-.045])
        D=np.stack([np.sin(ph),0*ph,np.cos(ph)],-1);O=np.stack([cx,ys,cz],-1)[:,None].repeat(n+1,1);r=cast(O,np.broadcast_to(D,O.shape),b.v,f)
        r=blur(fill(r),1.5,1.3)+shaft
        if slouch:
            rg=np.random.default_rng(seed)
            for k in range(7):
                q=rg.uniform(.11,min(top,.24));a0=rg.uniform(0,TAU);r+=slouch*np.exp(-((ys[:,None]-q-.012*np.cos(ph-a0))/.008)**2)
        P=O+D[None]*r[...,None];rows+=list(P)
    # foot: elevation from the ankle opening to straight down
    el=np.radians(np.linspace(38,-90,34))
    D=np.stack([np.cos(el)[:,None]*np.sin(ph),np.sin(el)[:,None]*np.ones(n+1),np.cos(el)[:,None]*np.cos(ph)],-1)
    r=cast(np.broadcast_to(c0,D.shape),D,b.v,f);r=blur(fill(r),1.6,1.6)+ease
    P=c0+D*r[...,None]
    # flatten to a sole and lengthen the toe a little
    P[...,1]=np.maximum(P[...,1],-.004);fw=smooth(.03,.13,P[...,2]);P[...,2]+=toe*fw
    if rows:
        a=np.array(rows[-1]);w=smooth(0,1,np.linspace(0,1,7))[:,None,None];P[:7]=a*(1-w)+P[:7]*w
        rows=rows[:-1]
    G=np.array(rows+list(P)) if rows else P
    dv=np.linalg.norm(np.diff(G,axis=0),axis=2);V=np.concatenate([np.zeros((1,n+1)),np.cumsum(dv,0)])
    cd=np.full(V.shape,float(code));cd[G[...,1]<.004]=2
    ao=np.where(G[...,1]<.012,.6,1.)
    p=pc.grid(G,np.broadcast_to(ph*.05,V.shape),V,V,None,cd,ao=ao,keep=["calf","foot","ball"]);p["kind"]="shoe"
    # sole welt: a thin rim round the bottom
    rim=[];ring=P[np.argmax(P[...,1]<.006,axis=0),np.arange(n+1)].copy()
    cen=ring.mean(0)
    for dr,y in ((-.004,.012),(.003,.011),(.004,.004),(.003,-.006),(-.03,-.007)):
        q=ring.copy();o=q-cen;o[:,1]=0;l=np.linalg.norm(o,axis=1,keepdims=True);q+=o/l*dr;q[:,1]=y+heel*0;rim.append(q)
    pc.grid(np.array(rim),code=2,ao=.8,keep=["calf","foot","ball"])
    return p

def tube(pc,path,rad,n=8,code=7,W=None,keep=None,closed=False,flat=1.,up=None,cap=True,ao=1.):
    """Cord, strap or rod along a path; rad may vary. flat squashes along `up`."""
    p=np.asarray(path,float);m=len(p);rad=np.broadcast_to(np.asarray(rad,float),(m,))
    t=np.gradient(p,axis=0) if not closed else np.roll(p,-1,0)-np.roll(p,1,0)
    t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1e-9)
    if up is None:
        a=np.array([0,1.,0]) if abs(t[:,1]).mean()<.8 else np.array([1.,0,0]);u=np.broadcast_to(a,p.shape)
    else:u=np.broadcast_to(np.asarray(up,float),p.shape)
    s_=np.cross(t,u);s_/=np.maximum(np.linalg.norm(s_,axis=1,keepdims=True),1e-9);u=np.cross(s_,t)
    a=np.arange(n+1)/n*TAU;P=p[:,None]+rad[:,None,None]*(np.cos(a)[None,:,None]*s_[:,None]+np.sin(a)[None,:,None]*u[:,None]*flat)
    if closed:P=np.concatenate([P,P[:1]])
    elif cap:P=np.concatenate([p[:1,None].repeat(n+1,1),P,p[-1:,None].repeat(n+1,1)])
    return pc.grid(P,code=code,W=W,keep=keep,ao=ao)

def dome(s,pc,prof,yb=None,code=0,n=72,W="Head",th0=None,ease=0,ctr=None,V0=0):
    """Headgear from (radius scale) rows: prof=list of (y, rx, rfront, rback)."""
    a=np.arange(n+1)/n*TAU-np.pi;rows=[]
    cz=ctr if ctr is not None else s.hz
    for y,rx,rf,rb in prof:
        z=np.where(np.cos(a)>0,rf,rb);yy=y(a) if callable(y) else y
        rows.append(np.stack([rx*np.sin(a),np.broadcast_to(yy,a.shape),cz+z*np.cos(a)],-1))
    return pc.grid(np.array(rows),code=code,W=W)
