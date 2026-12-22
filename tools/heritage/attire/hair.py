"""python3 tools/heritage/attire/hair.py <out dir> [names...]: hair and beards grown lock by lock over the scalp."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from loft import *
PI=np.pi
class Grow:
    def __init__(g,s,seed=1):
        g.s=s;g.pc=Piece(s,"Hair");g.r=np.random.default_rng(seed);b=s.b;a,b_,c=(b.v[b.f[:,k]] for k in range(3));n=b.n;P=[];N=[]
        for u,v in [(1/3,1/3),(.12,.12),(.76,.12),(.12,.76),(.45,.45),(.45,.1),(.1,.45),(.25,.6),(.6,.25),(.2,.2)]:
            t=1-u-v;P.append(a*t+b_*u+c*v);N.append(n[b.f[:,0]]*t+n[b.f[:,1]]*u+n[b.f[:,2]]*v)
        P=np.concatenate(P);N=np.concatenate(N);k=P[:,1]>1.1;g.P=P[k];g.N=N[k]/np.linalg.norm(N[k],axis=1,keepdims=True);g.t=cKDTree(g.P);g.dy=0 if s.m else -.047;g.c=np.array([0,1.715+g.dy,-.006])
    def line(g,az):
        """Height of the hairline round the head, az 0 in front."""
        a=np.degrees(abs(az));return np.interp(a,[0,28,48,62,74,92,108,125,150,180],[1.772,1.768,1.757,1.728,1.712,1.735,1.700,1.655,1.625,1.618])+g.dy
    def roots(g,n,lo=None,mask=None):
        out=[];
        while sum(map(len,out))<n:
            d=g.r.normal(0,1,(n*3,3));d/=np.linalg.norm(d,axis=1,keepdims=True);r=cast(np.broadcast_to(g.c,d.shape),d,g.s.b.v,g.s.headf);p=g.c+d*r[:,None];az=np.arctan2(p[:,0],p[:,2]);ok=(r>0)&(p[:,1]>(lo or g.line)(az))
            if mask is not None:ok&=mask(p,az)
            out.append(p[ok])
        return np.concatenate(out)[:n]
    def push(g,p,off):
        dd,i=g.t.query(p);q,n=g.P[i],g.N[i];h=((p-q)*n).sum(1);k=np.maximum(off-h,0)*(dd<.09);return p+n*k[:,None],n
    def grow(g,p,d0,L,steps=12,grav=.25,off=.006,lift=None,flow=None,curl=0.,cf=9.,clump=0.,stiff=.72,flat=.25,tuck=.35):
        """Points n x steps+1 x 3 and the surface normals along the locks."""
        n=len(p);L=np.broadcast_to(np.asarray(L,float),(n,));off=np.broadcast_to(np.asarray(off,float),(n,));h=L/steps;d=d0/np.maximum(np.linalg.norm(d0,axis=1,keepdims=True),1e-9);pts=[p+0];nm=[g.push(p,0*off)[1]];ph=g.r.uniform(0,TAU,n)
        for k in range(steps):
            t=(k+1)/steps;w=flow(p,t) if flow is not None else 0
            d=d*stiff+np.array([0,-1,0])*grav+w;_,N=g.push(p,off);inn=(d*N).sum(1,keepdims=True);d=d-N*np.minimum(inn,0)*.95-N*np.maximum(inn,0)*flat;
            if tuck:lowr=smooth(g.c[1]-.01,g.c[1]-.09,p[:,1])[:,None];out=np.stack([p[:,0],0*p[:,0],p[:,2]+.045],1);l=np.linalg.norm(out,axis=1,keepdims=True);d=d-out/np.maximum(l,1e-6)*np.maximum((d*out).sum(1,keepdims=True)/np.maximum(l,1e-6),0)*lowr-out/np.maximum(l,1e-6)*lowr*tuck*smooth(.105,.14,l)+np.stack([np.where(p[:,0]>=0,1.,-1.)*.55*(abs(p[:,0])<.082)*(p[:,2]>-.005),0*p[:,0],0*p[:,0]],1)*lowr
            d/=np.linalg.norm(d,axis=1,keepdims=True);side=np.cross(d,N)
            q=p+d*h[:,None]+side*(curl*np.sin(ph+t*cf)*h)[:,None];o=off*np.minimum(1,t*3.);q,N2=g.push(q,o);p=q;pts.append(p+0);nm.append(N2)
        return np.stack(pts,1),np.stack(nm,1)
    def ribbons(g,P,N,w,tip=.25,bulge=.35,ao=None):
        """Curved strips that lie along the locks."""
        k=np.unique(np.round(np.linspace(0,P.shape[1]-1,min(P.shape[1],9))).astype(int));P=P[:,k];N=N[:,k]
        n,m=P.shape[:2];w=np.broadcast_to(np.asarray(w,float),(n,));t=np.linspace(0,1,m);tn=np.gradient(P,axis=1);tn/=np.maximum(np.linalg.norm(tn,axis=2,keepdims=True),1e-9);sd=np.cross(tn,N);sd/=np.maximum(np.linalg.norm(sd,axis=2,keepdims=True),1e-9);up=np.cross(sd,tn)
        ww=(w[:,None]*np.interp(t,[0,.12,.6,1],[.75,1.,.9,tip]));us=np.array([-1,0,1.]);G=P[:,:,None]+sd[:,:,None]*(us[None,None]*ww[:,:,None])[...,None]+up[:,:,None]*((1-us**2)[None,None]*ww[:,:,None]*bulge)[...,None]
        for i in range(n):
            L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P[i],axis=0),axis=1))];u0=g.r.uniform(0,.2);sh=g.r.uniform(.72,1.);a=sh*np.interp(t,[0,.2,1],[.62,.9,1.]) if ao is None else ao*sh*np.ones(m)
            p=g.pc.grid(G[i],U=(u0+us[None]*ww[i][:,None])*np.ones((m,1)),V=L[:,None]*np.ones((1,3))+g.r.uniform(0,.2),ao=a[:,None]);p["orient"]=False
    def cap(g,lo=None,off=.003,ao=.55,mask=None):
        """Close scalp cover under the locks."""
        b=g.s.b;n=73;a=np.arange(n)/(n-1)*TAU-PI;el=np.radians(np.linspace(89.5,-52,40));D=np.stack([np.cos(el)[:,None]*np.sin(a),np.sin(el)[:,None]*np.ones(n),np.cos(el)[:,None]*np.cos(a)],-1);r=blur(cast(np.broadcast_to(g.c,D.shape),D,b.v,g.s.headf),.6,.6);P=g.c+D*(r+off)[...,None]
        lim=(lo or g.line)(a);y=P[...,1];
        # slide the lower rows up to the hairline
        for j in range(n):
            k=np.nonzero(y[:,j]<lim[j])[0]
            if len(k):i=max(k[0],1);t=(y[i-1,j]-lim[j])/max(y[i-1,j]-y[i,j],1e-6);P[i:,j]=P[i-1,j]*(1-t)+P[i,j]*t-(D[i,j]*off*1.2)
        q=g.pc.grid(P,U=np.broadcast_to(a*.09,(40,n)),V=np.broadcast_to((PI/2-el)[:,None]*.1,(40,n)),ao=ao);
        if mask is not None:q["f"]=q["f"][~mask(P.reshape(-1,3))[q["f"]].any(1)]
        return q
    def braid(g,path,w,tip=.35,turns=None,ao=.95,end=True):
        """Three strands plaited along a path."""
        path=np.asarray(path,float);L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))];m=max(24,int(L[-1]/.0045));s_=np.linspace(0,L[-1],m);c=gaussian_filter(np.stack([np.interp(s_,L,path[:,k]) for k in range(3)],-1),(2,0),mode="nearest");tn=np.gradient(c,axis=0);tn/=np.linalg.norm(tn,axis=1,keepdims=True);_,N=g.push(c,np.zeros(m));sd=np.cross(tn,N);sd/=np.maximum(np.linalg.norm(sd,axis=1,keepdims=True),1e-9);sd=gaussian_filter(sd,(3,0),mode="nearest");sd/=np.linalg.norm(sd,axis=1,keepdims=True);N=np.cross(sd,tn)
        W=w*np.interp(s_/L[-1],[0,.1,.75,1],[.9,1,.85,tip]);ph=s_/ (w*3.1)*PI if turns is None else s_/L[-1]*turns*PI
        for k in range(3):
            a=ph+k*TAU/3;q=c+sd*(np.sin(a)*W*.62)[:,None]+N*(np.sin(2*a)*W*.30)[:,None];p=tube(g.pc,q,W*.52,8,0,ao=ao);p["U"]=np.broadcast_to(np.linspace(0,1,9)*w*3.2+k*.03,p["U"].shape);p["orient"]=True
        if end:
            e=c[-1];t=tn[-1];tube(g.pc,np.array([e-t*.008,e,e+t*.004]),[W[-1]*1.25]*3,8,2);n=16;pt=np.repeat(e[None],n,0)+g.r.normal(0,W[-1]*.4,(n,3));P,N=g.grow(pt,np.repeat(t[None],n,0)+g.r.normal(0,.15,(n,3)),g.r.uniform(.03,.05,n),6,.3,.004);g.ribbons(P,N,.0035,.1)
    def done(g,pc=None):
        m=(pc or g.pc).mesh("Hair_New");b=g.s.b;h=np.eye(b.nj)[b.idx["Head"]][None];y=m["v"][:,1]-g.dy;w=smooth(1.60,1.48,y)[:,None];W=b.weights(m["v"],keep=["neck","spine_03","Head"]);m["W"]=h*(1-w)+W*w;return m
def back(p,k=1.):return np.stack([p[:,0]*.35,0*p[:,0]+.35,-np.ones(len(p))*k],1)
def side(p,x0=.0):s=np.where(p[:,0]>=x0,1.,-1.);return np.stack([s,0*s+.25,-.25+0*s],1)
def crownflow(g,p):
    d=p-(g.c+np.array([0,.09,-.045]));return d
def layers(g,n,fn,w,**k):
    """Grow in three layers so that the outer locks lie over the inner ones."""
    for q,(sh,o) in enumerate(((.38,.004),(.34,.009),(.28,.014))):
        m=int(n*sh);p=g.roots(m,k.get("lo"),k.get("mask"));d,L,kw=fn(p,q);kw=dict(kw);kw["off"]=kw.get("off",0)+o;P,N=g.grow(p,d,L,**kw);g.ribbons(P,N,w*g.r.uniform(.75,1.25,m),k.get("tip",.22))
R=lambda g,a,b,n:g.r.uniform(a,b,n)
def cropped(g):g.cap();layers(g,620,lambda p,q:(crownflow(g,p)+g.r.normal(0,.03,p.shape)+[0,0,.02],R(g,.024,.042,len(p)),dict(steps=5,grav=.10,off=.001,flat=.75,tuck=0)),.0068,tip=.15)
def rough(g):g.cap();layers(g,560,lambda p,q:(crownflow(g,p)+g.r.normal(0,.07,p.shape),R(g,.045,.085,len(p)),dict(steps=7,grav=.16,off=.004,curl=.35,cf=6,flat=.55,tuck=0)),.0085,tip=.12)
def loose(g,L=(.24,.36),curl=.18,part=0.):
    g.cap()
    def f(p,q):
        d=side(p,part)*np.array([1,1,1]);b=smooth(.02,-.07,p[:,2])[:,None];d=d*(1-b)+np.stack([p[:,0]*6,0*p[:,0]+.1,-1+0*p[:,0]],1)*b;return d,R(g,*L,len(p)),dict(steps=16,grav=.34,off=.003,curl=curl,cf=8,flow=lambda P,t:np.stack([np.sign(P[:,0])*.05*(t<.5),0*P[:,0],-.16*np.where(P[:,2]>-.01,1.,0)*(P[:,1]<g.c[1]+.05)],1))
    layers(g,560,f,.0105,tip=.12)
def shoulder(g):
    g.cap()
    layers(g,560,lambda p,q:(back(p)+g.r.normal(0,.05,p.shape),R(g,.20,.29,len(p)),dict(steps=15,grav=.27,off=.004,curl=.10,cf=5)),.0105,tip=.16)
def swept(g):
    g.cap()
    layers(g,520,lambda p,q:(back(p)*[1,1.9,1]+g.r.normal(0,.05,p.shape),R(g,.10,.17,len(p)),dict(steps=11,grav=.10,off=.008,curl=.16,cf=4,stiff=.86,tuck=0)),.0110,tip=.08)
def matted(g):
    g.cap();p=g.roots(120);P,N=g.grow(p,side(p)*[1,.6,1]+back(p)*.6,R(g,.18,.32,120),steps=16,grav=.34,off=.010,curl=.35,cf=7)
    for i in range(120):q=tube(g.pc,P[i],.0062*np.interp(np.linspace(0,1,17),[0,.2,.9,1],[.8,1.1,.8,.5])*(1+.18*np.sin(np.arange(17)*1.9+i)),7,0,ao=g.r.uniform(.7,1.));q["U"]=q["U"]+i*.013
def bowl(g,y0=1.640,fr=1.742):
    """Even cut round the head with a fringe."""
    g.cap();dy=g.dy
    def f(p,q):
        d=crownflow(g,p);az=np.arctan2(p[:,0],p[:,2]);cut=np.where(abs(np.arctan2(d[:,0],d[:,2]))<1.02,fr,y0)+dy;L=np.clip((p[:,1]-cut)*1.12+np.hypot(d[:,0],d[:,2])*.0+.020+.55*np.maximum(0,.095-np.hypot(p[:,0],p[:,2]+.03)),.012,.30);return d,L*g.r.uniform(.97,1.03,len(p)),dict(steps=12,grav=.30,off=.005,curl=.03,cf=3)
    layers(g,640,f,.0098,tip=.65)
def page(g):bowl(g,1.585,1.738)
def tonsure(g):
    c=g.c+np.array([0,.10,-.02]);bald=lambda p:np.linalg.norm((p-c)*[1,1,1],axis=1)<.058;g.cap(mask=bald);g.cap_=0
    layers(g,560,lambda p,q:(crownflow(g,p),np.clip((p[:,1]-(1.69+g.dy))*.9+.02,.02,.10),dict(steps=8,grav=.28,off=.004)),.0085,mask=lambda p,a:~bald(p),tip=.5)
def wavy(g):loose(g,(.15,.21),.42,.028)
def gather(g,to,off=.006,n=460,w=.0095,lo=None,mask=None,st=13):
    """Comb all hair back to a tie point."""
    g.cap()
    for q,o in enumerate((.003,.007,.011)):
        p=g.roots(n//3,lo,mask);d=to-p;L=np.linalg.norm(d,axis=1)*1.22;P,N=g.grow(p,d+[0,.02,0],L,steps=st,grav=0,off=o+off*.3,flow=lambda P,t:(to-P)/np.maximum(np.linalg.norm(to-P,axis=1,keepdims=True),.02)*(.5+t*1.5),stiff=.6)
        d=np.linalg.norm(P-to,axis=2);
        for i in range(len(P)):
            k=np.argmin(d[i]);P[i,k:]=to+(P[i,k]-to)*np.linspace(1,.2,len(P[i])-k)[:,None]
        g.ribbons(P,N,w,.45)
def tail(g,L=.26,to=None):
    to=g.c+np.array([0,.015,-.128]) if to is None else to;gather(g,to);tube(g.pc,np.array([to+[0,.004,.008],to+[0,-.002,-.012]]),.016,12,2);p=to+g.r.normal(0,.007,(110,3));P,N=g.grow(p,np.tile([0,-.1,-1.],(110,1))+g.r.normal(0,.22,(110,3)),R(g,L*.7,L*1.1,110),14,.42,.012,curl=.10,cf=6);g.ribbons(P,N,.0085,.12)
def suebian(g):
    to=g.c+np.array([-.092,.045,.015]);gather(g,to);t=np.linspace(0,TAU*1.75,60);u=np.array([0,1,0.]);v=np.array([0,0,1.]);n=np.array([-1,0,0.]);R_=.022*np.linspace(1,.55,60)
    c=to+n*.012+np.outer(np.cos(t)*R_,u)+np.outer(np.sin(t)*R_,v)+np.outer(np.linspace(0,.022,60),n);tube(g.pc,c,np.linspace(.013,.010,60),10,0)
    p=np.repeat(c[-1:],24,0)+g.r.normal(0,.004,(24,3));P,N=g.grow(p,np.tile([-.6,.4,.3],(24,1))+g.r.normal(0,.3,(24,3)),R(g,.04,.07,24),7,.2,.01);g.ribbons(P,N,.005,.1)
def neckpath(g,sg,x=.085,z=.02,end=1.28,front=True):
    dy=g.dy;p=np.array([[sg*.098,1.655,-.028],[sg*.095,1.60,-.022],[sg*x,1.54,.0+z*.6],[sg*x*1.05,1.47,.045+z],[sg*x*1.08,1.40,.075+z],[sg*x*1.04,(1.40+end)/2,.09+z],[sg*x,end,.085+z]]) if front else None;p=p+[0,dy,0];q=np.stack([np.interp(np.linspace(0,6,60),range(7),p[:,k]) for k in range(3)],-1);q=gaussian_filter(q,(3,0),mode="nearest")
    for _ in range(3):q,_n=g.push(q,np.full(60,.028));q=gaussian_filter(q,(1.5,0),mode="nearest")
    return q
def plaits(g,w=.020,end=1.22):
    dy=g.dy
    for sg in (1,-1):
        to=g.c+np.array([sg*.092,-.062,-.028]);first=sg==1;c=g.cap;g.cap=(lambda:c()) if first else (lambda:None);gather(g,to,mask=lambda p,a,sg=sg:p[:,0]*sg>-.002,n=300);g.cap=c;g.braid(neckpath(g,sg,end=end),w)
def halfplaits(g):
    loose(g,(.22,.32),.12)
    for sg in (1,-1):q=neckpath(g,sg,.088,.02,1.36);q=np.concatenate([[g.c+np.array([sg*.082,.055,.055]),g.c+np.array([sg*.103,.01,.035])],q[6:]]);q,_=g.push(q,np.full(len(q),.017));g.braid(q,.0095)
def crownbraid(g):
    to=g.c+np.array([0,-.045,-.115]);gather(g,to);a=np.linspace(-PI,PI,110);p=g.c+np.stack([.098*np.sin(a),.062-.030*np.cos(a)*-1*.6-.012,.098*np.cos(a)],-1);p,_=g.push(p,np.full(110,-1.));dd,i=g.t.query(p);p=g.P[i]+g.N[i]*.017;p=gaussian_filter(np.concatenate([p[:-1]]*3),(3,0))[109:219];g.braid(np.concatenate([p,p[:2]]),.021,1.,end=False);tube(g.pc,np.array([to+[-.03,0,-.0],to+[0,.004,-.012],to+[.03,0,.0]]),[.012,.020,.012],12,0)
def longbraid(g,end=1.02):
    to=g.c+np.array([0,-.062,-.112]);gather(g,to);dy=g.dy;p=np.array([to,[0,1.60+dy,-.125],[0,1.50+dy,-.150],[0,1.38+dy,-.175],[0,1.2+dy,-.165],[0,end+dy,-.150]]);q=np.stack([np.interp(np.linspace(0,5,80),range(6),p[:,k]) for k in range(3)],-1);q=gaussian_filter(q,(3,0),mode="nearest")
    for _ in range(3):q[3:],_n=g.push(q[3:],np.full(77,.026));q=gaussian_filter(q,(1.5,0),mode="nearest")
    g.braid(q,.026)
def bun(g):
    to=g.c+np.array([0,.035,-.118]);gather(g,to);t=np.linspace(0,TAU*2.6,120);r_=np.linspace(.036,.006,120);c=to+np.stack([np.cos(t)*r_,np.sin(t)*r_,-np.linspace(.008,.030,120)],-1);tube(g.pc,c,np.linspace(.014,.012,120),10,0)
    d=np.array([.8,.35,0]);d/=np.linalg.norm(d);tube(g.pc,np.array([to+[0,0,-.026]-d*.075,to+[0,0,-.03]+d*.075]),[.0022,.0035],7,5)
def earcoils(g):
    for sg in (1,-1):
        to=g.c+np.array([sg*.098,-.012,-.012]);c=g.cap;g.cap=(lambda:c()) if sg==1 else (lambda:None);gather(g,to,mask=lambda p,a,sg=sg:p[:,0]*sg>-.002,n=300);g.cap=c;t=np.linspace(0,TAU*2.3,120);r_=np.linspace(.038,.008,120);g.braid(to+np.stack([np.full(120,sg*.012)+sg*np.linspace(0,.010,120),np.cos(t)*r_,np.sin(t)*r_],-1),.0135,.8,end=False)
# ------------------------------------------------------------------ beards
def jaw(g,n,top=1.652,az=1.28,chin=1.0,stache=True,under=True):
    b=g.s.b;c=np.array([0,1.625,.012]);out=[]
    while sum(map(len,out))<n:
        d=g.r.normal(0,1,(n*4,3));d/=np.linalg.norm(d,axis=1,keepdims=True);r=cast(np.broadcast_to(c,d.shape),d,b.v,g.s.headf);p=c+d*r[:,None];a=np.arctan2(abs(p[:,0]),p[:,2]-.0);y=p[:,1];edge=np.interp(a,[0,.25,.55,1.0,1.28],[1.608,1.612,1.634,1.662,1.70]);ok=(r>0)&(y<edge)&(a<az)&(y>1.572)&(p[:,2]>-.012)
        if not under:ok&=y>1.585
        out.append(p[ok])
    return np.concatenate(out)[:n]
def beard(g,L=(.05,.08),w=.0065,n=420,chin=1.7,curl=.12,stache=True,grav=.42,az=1.28,braid=False):
    for q,o in enumerate((.002,.005,.009)):
        p=jaw(g,n//3,az=az);cx=np.exp(-(p[:,0]/.030)**2);l=R(g,*L,len(p))*(1+(chin-1)*cx)*np.interp(np.arctan2(abs(p[:,0]),p[:,2]),[0,.7,1.28],[1,.8,.35]);d=np.stack([p[:,0]*2.,-1+0*l,.45*cx],1)+g.r.normal(0,.10,p.shape);P,N=g.grow(p,d,l,9,grav,o,curl=curl,cf=6,flow=lambda P,t:np.stack([-P[:,0]*3*t,0*P[:,0],0*P[:,0]+.06],1));g.ribbons(P,N,w,.10)
    if stache:moustache(g,.034,60)
def moustache(g,L=.045,n=80,droop=.35,w=.005):
    x=np.r_[np.linspace(.002,.024,n//2),-np.linspace(.002,.024,n//2)];y=1.642-abs(x)*.12+g.r.uniform(-.003,.003,n);o=np.stack([x*.7,y,0*x-.02],1);d=np.tile([0,0,1.],(n,1));r=cast(o,d,g.s.b.v,g.s.headf);p=o+d*r[:,None];P,N=g.grow(p,np.stack([np.sign(x)*1.2,-.45+0*x,.1+0*x],1),L*g.r.uniform(.8,1.1,n),8,droop,.003);g.ribbons(P,N,w,.12)
def b_short(g):beard(g,(.012,.020),.0052,460,1.1,.05)
def b_full(g):beard(g,(.040,.065),.0065,480,1.5)
def b_long(g):beard(g,(.07,.11),.0075,520,1.9,.18)
def b_plait(g):
    beard(g,(.030,.050),.0065,440,1.3);p=np.array([[0,1.575,.095],[0,1.545,.112],[0,1.50,.118],[0,1.455,.120],[0,1.42,.122]]);q=np.stack([np.interp(np.linspace(0,4,40),range(5),p[:,k]) for k in range(3)],-1);g.braid(gaussian_filter(q,(2,0),mode="nearest"),.0135)
def b_moustache(g):moustache(g,.062,110,.42,.0055)
def b_chin(g):
    p=jaw(g,600);p=p[(abs(p[:,0])<.026)];P,N=g.grow(p,np.stack([0*p[:,0],-1+0*p[:,0],.4+0*p[:,0]],1),R(g,.03,.045,len(p)),8,.4,.004);g.ribbons(P,N,.0055,.1);moustache(g,.034,60)
MALE=dict(cropped=cropped,rough=rough,loose=loose,shoulder=shoulder,swept=swept,matted=matted,bowl=bowl,page=page,tonsure=tonsure,wavy=wavy,tail=tail,suebian=suebian,plaits=plaits,halfplaits=halfplaits)
FEMALE=dict(loose=lambda g:loose(g,(.34,.48),.16),wavy=lambda g:loose(g,(.30,.42),.42,.02),matted=matted,tail=lambda g:tail(g,.40),plaits=lambda g:plaits(g,.023,1.10),halfplaits=lambda g:halfplaits(g),crownbraid=crownbraid,longbraid=longbraid,bun=bun,earcoils=earcoils)
BEARD=dict(short=b_short,full=b_full,long=b_long,plait=b_plait,moustache=b_moustache,chin=b_chin)
if __name__=="__main__":
    out=sys.argv[1];sel=sys.argv[2:]
    import traceback
    for sex,D in (("male",MALE),("female",FEMALE)):
        s=Shape(sex)
        for i,(k,f) in enumerate(D.items()):
            nm="hair_%s_%s"%(k,sex)
            if sel and nm not in sel:continue
            try:g=Grow(s,i+3);f(g);m=g.done();save(s.b,out+"/"+nm+".glb",[m]);save(s.b,out+"/"+nm+"_lite.glb",[g.done(g.pc.lighter())]);print(nm,len(m["f"]),flush=True)
            except Exception:print("FAILED",nm);traceback.print_exc()
        if sex=="male":
            for i,(k,f) in enumerate(BEARD.items()):
                nm="beard_"+k
                if sel and nm not in sel:continue
                try:g=Grow(s,i+30);f(g);m=g.done();m["name"]="Beard_New";save(s.b,out+"/"+nm+".glb",[m]);save(s.b,out+"/"+nm+"_lite.glb",[g.done(g.pc.lighter())]);print(nm,len(m["f"]),flush=True)
                except Exception:print("FAILED",nm);traceback.print_exc()
