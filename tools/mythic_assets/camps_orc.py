"""Camps of the orcs: tents of laced hides, felt lodges, the clan hall, and what stands between them."""
from campkit import *
RED="#7c2a1c"
def cone_tent(a,R,H,poles,lean=(0,-.35),door=.46,doorh=2.55,sag=.10,seed=1,crown=.32,flaps=True,tint="#e6d8c6",furry=1.,guys=1.24,patches=5,shut=False):
    """Hides stretched over crossed poles: they sag between the poles, wrinkle at the ties and part at the door."""
    r=np.random.default_rng(seed);top=V(lean[0],H,lean[1]);n=poles*7;m=26;k0=door*.5;S=np.hypot(R,H);foot=lambda t:V(R*np.sin(t),0,R*np.cos(t));ang=np.linspace(k0,TAU-k0,poles);nz=gf(r.normal(0,1,(m,n+1)),(2.2,1.5),mode="nearest");nz/=nz.std()
    def wall(t,u,push=0.):
        t=np.asarray(t,float)%TAU;u=np.asarray(u,float);i=np.clip(np.searchsorted(ang,t)-1,0,poles-2);f=np.clip((t-ang[i])/(ang[i+1]-ang[i]),0,1);inside=(t>=ang[0])&(t<=ang[-1]);dip=np.where(inside,np.sin(f*np.pi)**1.3,0)*sag*np.sin(np.clip(u*1.12+.10,0,1)*np.pi)**.8
        rr=(1-u)*(1-dip)+u*crown/R;c=np.stack([np.sin(t)*R*rr+top[0]*u,H*u*np.ones_like(t),np.cos(t)*R*rr+top[2]*u],-1);out=np.stack([np.sin(t),0*t+R/H*.8,np.cos(t)],-1);return c+out/np.linalg.norm(out,axis=-1,keepdims=True)*(np.asarray(push)*np.ones_like(t))[...,None]
    def one(t,u,push=0.):return wall(np.array([t]),np.array([u]),push)[0]
    def flat(t,u):q=(t-np.pi)*R/S;d=S*(1-u);return d*np.sin(q),d*np.cos(q)
    tt=np.linspace(k0,TAU-k0,n+1);h=np.linspace(1,-.07,m);T,H_=np.meshgrid(tt,h);tie=np.min(np.abs(tt[None]-ang[:,None]),0)*R;G=np.array([wall(tt,np.full(n+1,u)) for u in h]);up=np.clip(h,0,1)[:,None]
    G=G+np.stack([np.sin(tt),0*tt+.25,np.cos(tt)],-1)[None]*(.016*nz*(1-up**3)+.020*np.sin(tie*24)[None]*np.exp(-tie/.30)[None]*np.sin(up*np.pi))[...,None];U,W=flat(T,H_)
    a.on("rawhide",tint).sheet(G,ao=np.clip(.74+.13*nz+.24*up**.6-.20*np.exp(-tie/.09)[None]+.16*np.exp(-np.maximum(tie-.12,0)/.2)[None],.45,1),U=U,V=W)
    # single hides laid over worn places and tied down
    for _ in range(patches):
        t0,u0=r.uniform(k0+.5,TAU-k0-.5),r.uniform(.12,.55);w,l=r.uniform(.45,.8),r.uniform(.5,.85);th=ring(22);k=r.uniform(0,TAU);q=np.linspace(0,1,5)[:,None];g=1+.18*np.sin(2*th+k)+.10*np.sin(3*th-k)+.05*np.sin(7*th);g[-1]=g[0];dt=w*q*g*np.cos(th)/(R*(1-u0));du=l*q*g*np.sin(th)/S;X,Y=t0+dt,u0+du;P=wall(X,np.clip(Y,0,.97),.052-.020*q**3);a.on("rawhide",("#9d8a78","#c4b3a0","#84705f","#d0c2ae")[r.integers(4)]).sheet(P,ao=np.clip(1.02-.10*q*np.ones((1,23)),.4,1),U=(X-t0)*R+r.uniform(0,3),V=Y*S+r.uniform(0,3));a.on("gear")
        for i in range(0,22,2):c=P[-1,i];e=P[-2,i];a.tub([e+(c-e)*.45+(c-e)*0,c+(c-e)*.35],.008,LEATHER,5)
    # sewn seams and the poles telling through the cover
    a.on("gear")
    for i in range(1,poles-1):a.tub(wall(np.full(12,ang[i]),np.linspace(.02,.96,12),.012),.012,CORD,5)
    if furry:
        q=wall(tt[::2],np.zeros(len(tt[::2]))+.018,.035);a.on("gear").tufts(q+UP*.05,.24,int(R*60*furry),(0,-.35,0),lambda c:nrm(V(c[0],0,c[2])),TUFT,.020,.3)
    for t in np.arange(k0+.16,TAU-k0-.1,.42/R*1.5):t+=r.normal(0,.03);a.stone(foot(t)*1.045+V(0,.04,0),r.uniform(.12,.21),(1,.72,1.1),8)
    # above the door the cover is laced shut
    ud=doorh/H;up=np.linspace(1.,ud,12);L=wall(np.full(12,TAU-k0),up);Q=wall(np.full(12,k0),up);x=np.linspace(0,1,7);g=np.stack([L*(1-s)+Q*s+V(0,0,1)*(.05*np.sin(s*np.pi)) for s in x],1);u0,w0=np.meshgrid(x*.9,up*S);a.on("rawhide",tint).sheet(g,ao=.92,U=u0,V=w0);a.on("gear")
    for i in range(9):j=1+i*1.1;k=int(j);f=j-k;l=g[k,2]*(1-f)+g[min(k+1,11),2]*f+V(0,0,.02);q=g[k,4]*(1-f)+g[min(k+1,11),4]*f+V(0,0,.02);a.tub([l,q+V(0,.10,0)],.010,LEATHER,5);a.tub([q,l+V(0,.10,0)],.010,LEATHER,5)
    # poles crossing over the smoke hole
    a.on("timber","#c8a882")
    for t in ang:b=foot(t);d=nrm(top-b);e=b+d*(np.linalg.norm(top-b)*r.uniform(1.13,1.30))+V(r.normal(0,.05),0,r.normal(0,.05))-V(np.sin(t),0,np.cos(t))*crown*.55;a.pole(b-d*.35,e,.058,.032,bend=.008,n=8)
    a.on("gear").bind(top+V(0,.10,0),UP,crown*.62,4,.028)
    # jambs bound with fur, a lintel, the curtain drawn to one side
    if not shut:
        for t in (k0,TAU-k0):q=wall(np.full(11,t),np.linspace(.01,ud,11),.02);a.on("hide","#7a5a40").tub(q,.046,0,7);a.on("gear").tufts(q,.12,46,(0,-.5,.2),(np.sin(t)*-1.,0,.6),TUFT,.014,.35)
        l0,l1=one(k0,ud,.05),one(TAU-k0,ud,.05);a.on("timber","#a98a66").pole(l0+V(.35,.02,.06),l1+V(-.35,-.03,.06),.052,.048,bend=.01)
        s=np.linspace(0,1,11);y=np.linspace(0,1,14);Q=np.array([[l0*(1-x)+l1*x for x in s*.40] for _ in y]);Q[...,1]=l0[1]*(1-y[:,None])*.985+.03;Q=Q+np.stack([.50*y[:,None]*s[None]*.45,0*y[:,None]*s[None],.10+.06*np.sin(s[None]*16+y[:,None]*2)+.22*y[:,None]*(1-s[None]*.3)],-1);a.on("rawhide","#97806c").sheet(Q,ao=np.clip(.76+.24*np.sin(s*16)[None]*np.ones((14,1)),.4,1),U=s[None]*1.3+3.+0*y[:,None],V=y[:,None]*2.4+0*s[None])
        # floor of furs, a bed, dark inside
        a.floor(R*.975);a.rug((-R*.42,.10,-R*.30),.62,1.05,"hide","#8c6a4a",y=.16);a.rug((R*.40,.10,-R*.35),.60,1.0,"hide","#74583f",y=.16)
    if flaps:
        for sx in (1,-1):
            b0,b1=one(k0*.95*sx,.79,.03),one(k0*1.25*sx,.985,.03);tip=top+V(sx*.95,.50,.50);x=np.linspace(0,1,7)[:,None,None];z=np.linspace(0,1,7)[None,:,None];F=(b0*(1-x)+b1*x)*(1-z)+(b0*(1-x)*.55+tip*(.45+.55*x))*z;F=F+V(0,0,1)*(.10*np.sin(x*np.pi)*np.sin(z*np.pi));a.on("rawhide","#b8a48e").sheet(F,ao=.95,U=x[...,0]*1.1+0*z[...,0],V=z[...,0]*1.1+0*x[...,0]);a.on("timber","#c8a882").pole(foot(sx*1.02)*1.12,tip+V(sx*.08,.12,0),.028,.020,bend=.004,n=6)
    a.on("timber","#b89a72")
    for i in range(1,poles-1,2):
        t=(ang[i]+ang[i+1])/2;p0,q0=one(t,.34,.03),foot(t)*guys+V(0,.10,0);a.on("gear").rope(p0,q0,.012,.03);a.on("timber","#b89a72").pole(q0+V(0,-.30,0)-nrm(foot(t))*.05,q0+V(0,.15,0)+nrm(foot(t))*.08,.030,.024,bend=0,n=6)
    a.on("gear");return wall,one
def trophies(a,H,z,size=.40,n=3,x0=.33):
    a.horned((0,H,z),size,(0,-.18,1),1.5) if size else None
    for sx in (1,-1):
        for k in range(n):c=V(sx*(x0+.17*k),H-.14-.03*k,z-.05);l=.20+.06*(k%2);a.rope(c,c-V(0,l,0),.007);tusk(a,c-V(0,l,0),(0,-1,.1),.17,.024,.2,(0,0,1))
def horned(a,c,s,look=(0,0,1),horns=1.2,up=UP):
    k=len(a.pc.parts);skull(a,c,s,look,up,horns)
    for p in a.pc.parts[k:]:p["ao"]=p["ao"]*(.10 if p["code"].flat[0]==LEATHER else 1.)*np.linspace(.62,.96,p["P"].shape[0])[:,None]
Camp.horned=horned
def tent(a,v):
    R=(2.75,2.62,2.86)[v];H=(4.85,5.05,4.55)[v];w,one=cone_tent(a,R,H,(11,10,12)[v],((-.15,-.35),(.2,-.30),(-.05,-.42))[v],seed=11+v,tint=("#ece0d0","#d2c0ab","#dcd6cc")[v],sag=(.10,.12,.09)[v],door=.52);trophies(a,2.78,R*.50+.20,(.42,.34,.38)[v])
    f=lambda x,y:one(np.pi+x/(R*(1-y/H)+.2),y/H,.035)
    a.claws(f,1.3,2.7,1.25,.075,RED)
    a.target(one(1.35,.27,.05),(1,.25,.35),.47,"#8f4a34" if v==1 else None)
    if v!=1:a.target(one(TAU-1.35,.26,.05),(-1,.25,.35),.43)
    a.rug((0,.03,R+.25),.85,.6)
def banner(a,at,h,w,drop,head=True,tint="#7a2f20",stones=True):
    c=np.array(at,float);a.on("timber","#a98a66").pole(c-V(0,.4,0),c+V(0,h,0),.068,.050,bend=.01);a.pole(c+V(-w*.62,h-.28,.05),c+V(w*.62,h-.25,.05),.040,.034,bend=.01);a.on("gear").bind(c+V(0,h-.27,.03),V(1,0,0),.085,3,.014);a.flag(c+V(-w*.5,h-.30,.07),c+V(w*.5,h-.28,.07),drop,tint)
    if head:a.horned(c+V(0,h+.12,.03),.30,(0,-.1,1),1.4)
    for sx in (1,-1):p=c+V(sx*w*.60,h-.27,.05);a.rope(p,p-V(0,.45,0),.008);tusk(a,p-V(0,.45,0),(0,-1,0),.14,.020,.2)
    if stones:[a.stone(c+V(.17*np.cos(i*2.1),.03,.17*np.sin(i*2.1)),.13,(1,.8,1),8) for i in range(3)]
def great_tusk(a,x,z,h,r=.20,lean=1.):
    """A tusk of a great beast set up as a gatepost; x tells the side."""
    sx=np.sign(x);t=np.linspace(0,1,20)[:,None];c=V(x,-.3,z)+V(sx*.42,0,0)*np.sin(t*np.pi*.9)+V(0,h+.3,0)*t+V(-sx*1.1*lean,0,0)*t**2.4+V(0,0,.35)*np.sin(t*2.6);a.on("gear").tub(c,r*np.clip(1-t[:,0]**1.7*.94,.05,1)*(1+.02*np.sin(t[:,0]*60)),BONE,14);p=a.pc.parts[-1];p["ao"]=np.clip(np.linspace(.42,1.,p["P"].shape[0])[:,None]*(.90+.10*np.sin(ring(14)*5+1.)),.3,1);a.bind(c[3],c[4]-c[2],r*1.07,4,.026);a.bind(c[9],c[10]-c[8],r*.86,3,.020)
    for k in (5,8,12):a.rope(c[k],c[k]-V(0,.42,-.02),.010);tusk(a,c[k]-V(0,.42,-.02),(0,-1,0),.18,.026,.2)
    [a.stone(V(x+.26*np.cos(i*1.6),.02,z+.26*np.sin(i*1.6)),.17,(1,.7,1),8) for i in range(4)]
def hall_tent(a):
    """The chief's great tent: two peaks, a gate of tusks, banners."""
    w,one=cone_tent(a,3.35,5.8,13,(0,-.5),door=.56,doorh=2.95,seed=21,crown=.40,tint="#d9c6b0",patches=7,guys=1.18)
    b=Camp("t",5);cone_tent(b,2.35,4.2,9,(0,.2),door=.30,doorh=.5,seed=22,flaps=False,tint="#c6b09a",guys=1.16,patches=3,shut=True);a.merge(b,(0,0,-2.35),np.pi)
    for sx in (1,-1):great_tusk(a,sx*1.62,3.35,3.75)
    a.horned((0,3.30,2.35),.60,(0,-.22,1),1.7);trophies(a,3.02,2.18,0,4,.45)
    f=lambda x,y:one(np.pi+x/(3.35*(1-y/5.8)+.2),y/5.8,.035)
    for sx in (1,-1):banner(a,(sx*3.0,0,2.5),4.2,.90,1.8)
    for t in (1.15,1.75,TAU-1.15,TAU-1.75):a.target(one(t,.25,.05),(np.sin(t),.25,np.cos(t)),.50,"#8f4a34" if t in (1.15,) else None)
    a.rug((0,.03,3.7),1.2,.8)

def lodge(a,v,tier=0):
    """A low round lodge: felt walls between posts, a wide hide roof with a smoke crown, turf banked against its foot."""
    R=(2.62,2.50,2.72)[v];wh=(1.72,1.80,1.66)[v];H=(3.75,3.95,3.6)[v];n=60;r=np.random.default_rng(50+v+tier*7);k0=.30;tt=np.linspace(k0,TAU-k0,n+1);posts=np.linspace(k0,TAU-k0,9);out=np.stack([np.sin(tt),0*tt,np.cos(tt)],-1);nz=gf(r.normal(0,1,(12,n+1)),(1.6,1.6),mode="nearest");nz/=nz.std();y=np.linspace(wh,-.25,12);tie=np.min(np.abs(tt[None]-posts[:,None]),0)*R
    bulge=(.05*np.sin(np.clip(tie/.55,0,1)*np.pi*.5))[None]*np.sin(np.clip(y/wh,0,1)*np.pi)[:,None];G=out[None]*(R+bulge+.014*nz+.02*np.sin(tt*R*9)*np.clip(y/wh,0,1)[:,None]**4)[...,None]+UP*y[:,None,None]
    a.on("cloth",("#a8977c","#96836a","#b3a48a")[v]).sheet(G,ao=np.clip(.70+.12*nz+.28*np.clip(tie/.2,0,1)[None]*np.clip(y/wh,0,1)[:,None]**.5,.4,1))
    # a skirt of hides below, laced to the felt; a red-brown hem above
    q=G[5:]+out[None]*np.linspace(.035,.075,7)[:,None,None];q[0]+=UP*(.05*np.sin(tt*11+v))[:,None];a.on("rawhide","#a08a74").sheet(q,ao=np.clip(.86+.10*nz[5:],.4,1))
    a.on("cloth","#6b2c20").sheet(np.stack([out*(R+.075)+UP*(wh-.02),out*(R+.085)+UP*(wh-.13),out*(R+.075)+UP*(wh-.24)]),ao=.9);a.on("gear")
    for yy in (wh-.27,wh*.62,wh*.36):a.tub(out*(R+.095+.02*(yy<.8*wh))[...,None]+UP*yy if np.ndim(R) else out*(R+.095)+UP*yy,.014,CORD,5)
    for i,t in enumerate(posts):
        c=V(np.sin(t),0,np.cos(t))*(R+.11);a.on("timber","#8f7a62").trunk(c-UP*.4,c+UP*(wh+.35+.10*(i%2)),.095,.080,n=12,point=.22);a.on("gear").bind(c+UP*(wh-.05),UP,.102,3,.016)
        if tier and i%2==0:a.rod([(0,.0),(0,.100),(.02,.106),(.09,.106),(.11,.100),(.11,0)],METAL,14,axis=lambda P,c=c:c+UP*(.62*wh)+P[...,[0,2,1]])
        if 0<i<8 and i%2:tusk(a,c+UP*(wh+.30),(np.sin(t)*.9,.8,np.cos(t)*.9),.42,.05,.35,(0,1,0))
    # roof: hides over rafters that stand out below the eaves
    N=66;th=np.linspace(-np.pi,np.pi,N+1);raf=np.linspace(-np.pi,np.pi,13)[:-1]+.12;m=16;u=np.linspace(1,0,m);E=R+.52;f=np.min(np.abs((th[None]-raf[:,None]+np.pi)%TAU-np.pi),0);sag=.10*np.sin(np.clip(f/(TAU/24),0,1)*np.pi*.5)**2;nn=gf(r.normal(0,1,(m,N+1)),(1.8,1.8),mode=("nearest","wrap"));nn/=nn.std();nn[:,-1]=nn[:,0]
    def roof(t,x,push=0.):rr=E*(1-x)+.46*x;ff=np.min(np.abs((np.asarray(t)[None]-raf.reshape((-1,)+(1,)*np.ndim(t))+np.pi)%TAU-np.pi),0);s=.10*np.sin(np.clip(ff/(TAU/24),0,1)*np.pi*.5)**2*np.sin(np.clip(x*1.1+.15,0,1)*np.pi);return np.stack([np.sin(t)*rr,wh-.12+(H-wh+.12)*(x**.88)-s+push,np.cos(t)*rr],-1)
    T,X=np.meshgrid(th,u);P=roof(T,X);P[...,1]+=.012*nn;P[-1,:,1]-=.03+.04*np.sin(th*9+v)+.03*np.sin(th*23);S=np.hypot(E,H-wh);phi=T*E/S;d=S*(1-X)+.4
    a.on("rawhide",("#d6c9b8","#c0b09c","#e0d6c8")[v]).sheet(P,ao=np.clip(.92+.08*nn-.35*np.clip(sag/.10,0,1)[None]*.35,.45,1),U=d*np.sin(phi),V=d*np.cos(phi));a.on("gear")
    a.tufts(P[-1],.17,int(E*46),(0,-1,0),lambda c:nrm(V(c[0],0,c[2]))*.45,TUFT,.017,.3)
    for t in raf:e=V(np.sin(t),0,np.cos(t));a.on("timber","#a98f70").pole(e*(E+.16)+UP*(wh-.24),e*.35+UP*(H+.02),.052,.040,bend=.004,n=7)
    a.on("gear")
    for x in (.10,.40,.70):a.tub(roof(th,np.full(N+1,x),.020),.013,CORD,5)
    for t in np.linspace(.4,TAU-.4,8):
        e=np.array([roof(np.array([t]),np.array([x]),.022)[0] for x in np.linspace(.96,0,9)]);b=e[-1]+V(np.sin(t),0,np.cos(t))*.06-UP*.42;a.tub(np.concatenate([e,b[None]]),.012,CORD,5);a.ball(b-UP*.05,.062,LEATHER,(1,1.35,1),9)
    # smoke crown
    th2=ring(22);a.on("timber","#8a7258").tub(np.stack([.47*np.cos(th2),0*th2+H+.03,.47*np.sin(th2)],-1),.06,WOOD,8);a.awning((-.62,H+.42,-.50),(.62,H+.42,-.50),(.55,H+.20,.45),(-.55,H+.20,.45),.05,tint="#a8937d")
    for x,z in ((-.42,-.32),(.42,-.32),(.40,.30),(-.40,.30)):a.on("timber","#8a7258").pole((x,H-.05,z),(x*1.35,H+.36 if z<0 else H+.18,z*1.45),.030,.024,n=6)
    # door: a frame of tusks and timber, a heavy hide curtain
    z=R*np.cos(k0)+.10;x0=R*np.sin(k0)
    for sx in (1,-1):a.on("timber","#7d674f").trunk((sx*x0,-.4,z),(sx*(x0-.02),2.08,z+.10),.12,.10,n=12);a.on("gear").bind((sx*x0,1.95,z+.09),UP,.12,3,.018)
    a.on("timber","#7d674f").trunk((-x0-.42,2.12,z+.10),(x0+.42,2.16,z+.10),.115,.10,n=12)
    s=np.linspace(0,1,12);yy=np.linspace(2.05,.05,12);Q=np.stack([np.stack([-x0+.10+(2*x0-.75)*s,0*s+h_,z+.02+.05*np.sin(s*15)+.10*(1-h_/2.)],-1) for h_ in yy]);a.on("rawhide","#7f6856").sheet(Q,ao=np.clip(.75+.25*np.sin(s*15)[None]*np.ones((12,1)),.4,1));a.on("gear")
    trophies(a,2.42,z+.22,.34+.04*(v==0),2,.40)
    a.floor(R*.96);a.rug((-1.0,.10,-.7),.6,1.0,"hide","#7a5c42",y=.16)
    # turf and stones banked against the foot
    b=np.array([.0,.35,.7,1.]);prof=np.array([.36,.27,.10,-.12]);w=.55+.10*np.sin(tt*3+v);B=np.stack([out*(R+.06+w*q)[:,None]+UP*(p*(1+.2*np.sin(tt*5+v))+.0)[:,None] for q,p in zip(b,prof)]);a.on("turf","#cfd2a6").sheet(B,ao=np.array([.6,.9,1,1])[:,None]*np.ones((4,n+1)),U=np.broadcast_to(tt*R,(4,n+1)),V=np.broadcast_to((b*.7)[:,None],(4,n+1)));a.on("gear")
    for t in np.linspace(k0+.05,TAU-k0-.05,24):t+=r.normal(0,.05);a.stone(V(np.sin(t),0,np.cos(t))*(R+.42+r.uniform(-.1,.25))+UP*.08,r.uniform(.13,.24),(1,.75,1),8)
    for sx,al in ((1,1.25),(-1,TAU-1.25)):a.target(V(np.sin(al)*(R+.19),1.10,np.cos(al)*(R+.19)),(np.sin(al),.08,np.cos(al)),.42,"#8f4a34" if (v+(sx>0))%2 else None)
    f=lambda x,y:V(np.sin(.62+x/R)*(R+.115),y,np.cos(.62+x/R)*(R+.115));a.claws(f,.62,1.38,.55,.045,RED)
def clan_hall(a,tier):
    """The clan's hall: a long oval of upright trunks under one great roof of hides, its ends crossed like horns."""
    LX,LZ=3.55,2.75;wh=2.25;H=5.0+.35*tier;r=np.random.default_rng(70+tier);n=46;t=np.linspace(0,TAU,n,endpoint=False);el=lambda t,g=0.:V(np.sin(t)*(LX+g),0,np.cos(t)*(LZ+g));door=.30
    for i,q in enumerate(t):
        d=(q+np.pi)%TAU-np.pi
        if abs(d)<door:continue
        c=el(q);h=wh+.10*np.sin(i*2.7)+(.28 if i%4==0 else 0);a.on("timber",("#8a745c","#96806a","#7d6650")[i%3]).trunk(c-UP*.4,c+UP*h,.205,.185,n=11,ridge=.09,point=.26)
    a.on("gear")
    for yy in (.75,1.72):
        q=np.array([el(x,.215) for x in np.linspace(door+.03,TAU-door-.03,70)])+UP*yy
        if tier:a.tub(q,.045,METAL,8,flat=1.);[a.ball(p,.045,METAL,(1,1,1),8) for p in q[2::5]]
        else:a.tub(q,.030,CORD,6);a.tub(q+UP*.075,.030,CORD,6)
    # posts with bronze or iron caps and tusks
    for k,q in enumerate(np.linspace(.62,TAU-.62,8)):
        c=el(q,.42);h=wh+.75;a.on("timber","#6f5a45").trunk(c-UP*.4,c+UP*h,.17,.15,n=14,point=.0);a.on("gear");a.rod([(0,.155),(0,.172),(.20,.172),(.26,.12),(.62,.0)],METAL,14,axis=lambda P,c=c,h=h:c+UP*(h-.12)+P[...,[0,2,1]]);a.bind(c+UP*(wh-.12),UP,.18,4,.022);d=nrm(el(q));tusk(a,c+UP*(wh+.25),(d[0],.75,d[2]),.62,.07,.35,UP)
    # the roof
    N=72;M=17;th=np.linspace(-np.pi,np.pi,N+1);ridge=1.35;EX,EZ=LX+.85,LZ+.85;raf=np.arange(16)/16*TAU+.1
    def roof(t,x,push=0.):
        t,x=np.asarray(t,float),np.asarray(x,float);f=np.min(np.abs((t[None]-raf.reshape((-1,)+(1,)*t.ndim)+np.pi)%TAU-np.pi),0);s=.12*np.sin(np.clip(f/(TAU/32),0,1)*np.pi*.5)**2*np.sin(np.clip(x*1.05+.12,0,1)*np.pi);px=np.sin(t);rx=EX*(1-x)+ridge*x;rz=EZ*(1-x)+.10*x;return np.stack([px*rx,wh-.25+(H-wh+.25)*x**.90-s+push+.22*x*abs(px)**2,np.cos(t)*rz],-1)
    T,X=np.meshgrid(th,np.linspace(1,0,M));nn=gf(r.normal(0,1,(M,N+1)),(1.8,1.8),mode=("nearest","wrap"));nn/=nn.std();nn[:,-1]=nn[:,0];P=roof(T,X);P[...,1]+=.016*nn;P[-1,:,1]-=.05*np.sin(th*9)+.03*np.sin(th*25)+.03;a.on("rawhide","#b7a591").sheet(P,ao=np.clip(.90+.09*nn,.45,1),U=T*3.1,V=(1-X)*4.2);a.on("gear");a.tufts(P[-1],.22,230,(0,-1,0),lambda c:nrm(V(c[0],0,c[2]))*.4,TUFT,.020,.3)
    # a second layer of darker hides along the ridge
    T2,X2=np.meshgrid(th,np.linspace(1,.60,7));P2=roof(T2,X2,.05);P2[-1,:,1]-=.02;P2[-1]+=np.stack([np.sin(th),0*th,np.cos(th)],-1)*(.05*np.sin(th*8)+.03*np.sin(th*19))[:,None];a.on("rawhide","#7c6858").sheet(P2,ao=.95,U=T2*2.4+3,V=(1-X2)*4.2);a.on("gear").tufts(P2[-1],.18,130,(0,-.6,0),lambda c:nrm(V(c[0],0,c[2]))*.8,TUFT,.018,.3)
    for t_ in raf:e=el(t_)/np.linalg.norm(el(t_));p=roof(np.array([t_]),np.array([0.]))[0];a.on("timber","#8f7961").pole(p+e*.35-UP*.18,roof(np.array([t_]),np.array([.97]),-.10)[0],.075,.055,bend=.004,n=7)
    a.on("gear")
    for x in (.12,.36):a.tub(roof(th,np.full(N+1,x),.024),.020,CORD if not tier else CORD,6)
    for t_ in np.linspace(.35,TAU-.35,12):e=roof(np.full(9,t_),np.linspace(.92,0,9),.026);b=e[-1]+nrm(V(np.sin(t_),0,np.cos(t_)))*.08-UP*.55;a.tub(np.concatenate([e,b[None]]),.016,CORD,5);a.ball(b-UP*.07,.085,LEATHER,(1,1.35,1),9)
    # horn-like crossed beams at both ends of the ridge, a smoke louver between them
    for sx in (1,-1):
        for q in (1,-1):a.on("timber","#6f5a45").trunk((sx*(ridge-.05),H-.55,-q*.62),(sx*(ridge+.42),H+1.25,q*.50),.10,.07,n=10,point=.18)
        a.on("gear").bind((sx*(ridge+.12),H+.28,0),V(0,1,0),.15,4,.026);a.horned((sx*(ridge+.40),H+.42,.04),.42,(sx*.9,-.15,.35),1.6)
    a.on("timber","#6f5a45").trunk((-ridge-.2,H+.20,0),(ridge+.2,H+.20,0),.10,.10,n=10)
    # gate: tusks, a carved lintel, doors of split logs standing open
    z=LZ*np.cos(door)+.22;x0=LX*np.sin(door)
    for sx in (1,-1):
        great_tusk(a,sx*(x0+.62),z+.75,3.9,.21,.95);a.on("timber","#6b5642").trunk((sx*x0,-.4,z),(sx*x0,2.75,z+.05),.19,.17,n=14);a.on("gear")
        if tier:[a.rod([(0,.17),(0,.205),(.10,.205),(.10,.17)],METAL,14,axis=lambda P,y=y,sx=sx:V(sx*x0,y,z+.02)+P[...,[0,2,1]]) for y in (.5,1.4,2.3)]
        dx=nrm(V(sx*.55,0,1.));e=V(sx*(x0-.12),0,z+.12)
        for k in range(4):q=e+dx*(.13+.24*k);a.on("timber",("#8a745c","#7d6650")[k%2]).plank(q+UP*.04,q+UP*(2.28+.05*(k%2)),.235,.07,V(sx,0,-.55),0.)
        for y in (.45,1.25,2.0):a.on("gear" if tier else "timber","#6b5642" if not tier else None).plank(e+UP*y+V(-sx*.045,0,.02),e+dx*1.0+UP*y+V(-sx*.045,0,.02),.10,.03,V(-sx,0,.55),0.,METAL if tier else WOOD)
        a.on("gear")
    a.on("timber","#6b5642").trunk((-x0-.75,2.82,z+.05),(x0+.75,2.86,z+.05),.19,.17,n=14);a.on("gear").horned((0,3.02,z+.26),.66,(0,-.2,1),1.75);trophies(a,2.80,z+.25,0,4,.45)
    # porch cover over the gate
    a.awning((-1.55,3.15,z-.10),(1.55,3.15,z-.10),(1.75,2.55,z+1.75),(-1.75,2.55,z+1.75),.14,tint="#9c8570",fur=16)
    for sx in (1,-1):a.on("timber","#7d674f").trunk((sx*1.75,-.4,z+1.78),(sx*1.72,2.75,z+1.72),.09,.075,n=10,point=.16);a.on("gear").bind((sx*1.73,2.5,z+1.74),UP,.095,3,.018)
    a.floor(LX*.97,z=LZ/LX);a.rug((0,.03,z+1.1),1.15,.75)
    for sx in (1,-1):banner(a,(sx*2.75,0,LZ+.55),4.3,.85,1.75,tint="#7a2f20" if not tier else "#5e2219")
    for q in (.95,1.45,TAU-.95,TAU-1.45):c=el(q,.30);a.target(c+UP*1.25,(c[0],.05,c[2]),.50,"#8f4a34" if q in (.95,TAU-1.45) else None)
    for q in np.linspace(door+.12,TAU-door-.12,34):c=el(q,.34+r.uniform(-.08,.14));a.stone(c+UP*.10,r.uniform(.17,.30),(1,.8,1),8)
    if tier:
        # iron tier: a row of spikes leaning out
        for q in np.linspace(.75,TAU-.75,15):c=el(q,.95);d=nrm(el(q));a.on("timber","#7d674f").trunk(c-UP*.35-d*.35,c+d*.42+UP*.95,.085,.07,n=9,point=.30)
        a.on("gear")
def orc_food(a):
    """Meat and fish drying under a hide roof, over jars and baskets."""
    T="#97816a"
    for x in (-1.55,1.55):
        for z,h in ((-.95,2.75),(.95,2.35)):a.on("timber",T).trunk((x,-.4,z),(x*1.02,h,z),.085,.07,n=10,point=.14);a.on("gear").bind((x*1.01,h-.22,z),UP,.088,3,.016)
    a.awning((-1.85,2.62,-1.15),(1.85,2.62,-1.15),(1.85,2.20,1.25),(-1.85,2.20,1.25),.16,tint="#cbb69c",fur=15)
    for z,y in ((-.55,1.95),(.15,1.86),(.70,1.90)):
        a.on("timber",T).pole((-1.7,y,z),(1.7,y+.03,z),.040,.036,n=7)
        for i in range(8 if z<.6 else 7):
            x=-1.38+i*.40+a.r.uniform(-.06,.06);l=a.r.uniform(.42,.72);k=a.r.integers(3);s=np.linspace(0,1,7);w=(.10,.13,.075)[k]*np.sin(np.clip(s*.85+.18,0,1)*np.pi)**.55;P=np.stack([np.stack([x+w*np.cos(q),y-.10-l*s,z+w*.42*np.sin(q)+.02*np.sin(s*4)],-1) for q in ring(8)],1);a.on("hide",("#8a3a2c","#6d2f24","#a06a48")[k]);a.pc.grid(P,ao=np.linspace(.75,1,7)[:,None]);a.on("gear").rope((x,y+.02,z),(x,y-.14,z),.008)
    a.on("gear").pot((-1.05,.06,-.35),.36,.55,feet=False,handle=False,soup=None,code=LEATHER);a.pot((-.32,.06,-.62),.28,.46,feet=False,handle=False,soup=None,code=LEATHER)
    a.barrel((1.05,0,-.42),.34,.82);a.sack((.42,0,-.55),.30,.66);a.sack((.05,0,.10),.26,.52,"#a58c66",.1);a.crate((-1.10,0,.42),(.70,.42,.52),.15);[a.bone((-1.3+.13*i,.47,.34+.06*(i%2)),(-1.05+.13*i,.49,.56),.028) for i in range(4)]
    a.horned((0,2.44,1.30),.34,(0,-.15,1),1.5);a.rug((.55,.02,.72),.75,.38,"rawhide","#9b846e",False)
def orc_materials(a):
    """Trunks, ore and rolled hides under a lean-to."""
    T="#8f7a62"
    for x in (-1.65,0,1.65):
        for z,h in ((-1.05,2.35),(.75,1.85)):a.on("timber",T).trunk((x,-.4,z),(x,h,z),.09,.075,n=10,point=.12)
    a.awning((-1.95,2.22,-1.25),(1.95,2.22,-1.25),(1.95,1.72,1.05),(-1.95,1.72,1.05),.13,tint="#a8917a",fur=12)
    for row,cnt in enumerate((4,3,2)):
        for i in range(cnt):z=-.80+(i+row*.5)*.36;y=.17+row*.30;a.on("timber",("#6f5c49","#7f6a54","#655240")[(i+row)%3]).trunk((-1.55+a.r.uniform(-.08,.08),y,z),(-.10+a.r.uniform(-.1,.1),y,z+.02),.17,.155,n=14,ridge=.10)
    for i in range(16):q=a.r.uniform(0,TAU);d=.55*np.sqrt(a.r.random());a.stone((.95+d*np.cos(q),.12+.42*max(0,1-d/.55)*a.r.uniform(.4,1),-.45+d*.8*np.sin(q)),a.r.uniform(.13,.22),(1,.85,1),8)
    for i,(x,y) in enumerate(((.35,.14),(.68,.14),(1.02,.14),(.52,.40),(.86,.40))):
        t=np.linspace(0,TAU*2.6,60);rr=.03+.105*t/t[-1];S=np.stack([x+rr*np.cos(t),y+rr*np.sin(t),0*t],-1);G=np.stack([S+V(0,0,z) for z in (.18,.40,.62,.84)],1);a.on("rawhide",("#a99078","#8c7460","#c2ab90")[i%3]).sheet(G,ao=np.clip(.35+.65*t/t[-1],.3,1)[:,None]*np.ones((60,4)),U=np.broadcast_to(np.cumsum(rr*.1)[:,None],(60,4)),V=np.tile([0,.22,.44,.66],(60,1)));a.on("gear");[a.bind((x,y,z),V(0,0,1),.142,2,.009) for z in (.32,.70)]
    [a.bone((-1.35+.2*i,.03+.05*(i%2),.42+.07*i),(-.85+.2*i,.05,.72-.05*i),.045) for i in range(4)];tusk(a,(1.5,.05,.55),(-.6,.25,.4),1.25,.10,.3,UP)
def weapon_rack(a,at=(0,0,0),yaw=0.,w=1.7,iron=True):
    c=np.array(at,float);K=lambda x,y,z:c+turn(V(x,y,z),yaw)
    for x in (-w/2,w/2):a.on("timber","#8f7a62").trunk(K(x,-.3,0),K(x,1.55,0),.075,.06,n=9,point=.10);a.pole(K(x,.05,-.42),K(x,1.15,.0),.045,.04,n=6)
    for y in (.45,1.28):a.on("timber","#8f7a62").pole(K(-w/2-.15,y,.06),K(w/2+.15,y,.06),.042,.038,n=7);a.on("gear");[a.bind(K(x,y,.03),turn(V(1,0,0),yaw),.085,3,.012) for x in (-w/2,w/2)]
    for i in range(5):
        x=-w/2+.22+i*(w-.44)/4;h=(2.15,1.75,2.3,1.6,2.0)[i];b=K(x,.02,.30);t=K(x+.04*(i%2),h,-.02);a.on("timber","#9d8567").pole(b,t,.024,.021,n=6,bend=.006);a.on("gear");d=nrm(t-b);s=turn(V(1,0,0),yaw)
        if i%2==0:L=np.linspace(0,1,8);W=.075*np.array([.35,.9,1,.86,.66,.44,.22,.0]);P=[];[P.append([t+d*(.42*q)+s*x_*wd+np.cross(d,s)*y_*.018*(1-q*.6) for x_,y_ in ((-1,0),(0,1),(1,0),(0,-1),(-1,0))]) for q,wd in zip(L,W)];a.pc.grid(np.array(P),code=METAL if iron else BONE);a.bind(t,d,.03,3,.010)
        else:
            for sg in ((1,-1) if i==1 else (1,)):
                e=np.linspace(0,1,7);P=[[t-d*.12+s*sg*(.03+.30*q)+d*(k*(.07+.17*q**1.5))+np.cross(d,s)*(z*.022*(1-q)) for k,z in ((-1,0),(0,1),(1,0),(0,-1),(-1,0))] for q in e];a.pc.grid(np.array(P),code=METAL if iron else BONE)
            a.bind(t-d*.12,d,.034,4,.010)
def orc_craft(a,tier):
    """Workshop: a knapping floor of the nomads, later a smithy with bellows."""
    T="#8f7a62"
    for x in (-1.6,1.6):
        for z,h in ((-1.0,2.55),(.85,2.20)):a.on("timber",T).trunk((x,-.4,z),(x,h,z),.095,.08,n=10,point=.14);a.on("gear").bind((x,h-.2,z),UP,.098,3,.016)
    a.awning((-1.9,2.45,-1.2),(1.9,2.45,-1.2),(1.9,2.05,1.15),(-1.9,2.05,1.15),.15,tint="#b49e88" if tier else "#c9b49a",fur=14)
    weapon_rack(a,(.55,0,-.92),0,1.7,tier>0)
    if not tier:
        a.stone((-.72,.20,-.25),.46,(1.1,.62,.9),12,9,14);[a.stone((-.72+.7*np.cos(i*.8),.03,-.25+.62*np.sin(i*.8)),.06+.03*(i%3),(1,.6,1),6) for i in range(8)];a.rug((-.70,.02,-.25),1.0,.72,"rawhide","#8c7662",False);[a.bone((-1.2+.12*i,.06,.45),(-1.0+.12*i,.08,.75),.03) for i in range(4)];a.sack((1.15,0,-.35),.26,.5)
    else:
        for i in range(15):q=i/15*TAU;[a.stone((-.80+.50*np.cos(q+y),.12+y*.7,-.38+.44*np.sin(q+y)),.17,(1,.8,1),8) for y in (0.,.28,.56)]
        a.on("mudplaster","#5b4636").pc.grid(np.array([[V(-.80+r_*np.cos(q),y,-.38+r_*.9*np.sin(q)) for q in ring(18)] for r_,y in ((.60,0),(.56,.35),(.48,.62),(.36,.66),(.30,.52))]));a.on("glow","#ff7a2a");th=ring(16);G=np.array([[V(-.80+r_*np.cos(q),.545+.02*np.sin(q*5+r_*30),-.38+r_*.9*np.sin(q)) for q in th] for r_ in (.31,.16,0.)]);a.sheet(G);a.face(-1,UP);a.on("gear")
        # bellows and anvil
        y=np.linspace(0,1,9);P=np.stack([np.stack([-1.52+.20*np.cos(q)*(1-.35*u_)*(1+.12*(i%2)),.34+.13*np.sin(q)*(1+.12*(i%2)),-1.02+u_*.62+0*q],-1) for i,u_ in enumerate(y) for q in [ring(12)]]);a.pc.grid(P,code=LEATHER);a.on("timber",T).plank((-1.72,.48,-.98),(-1.72+.4,.48,-.98),.10,.04);a.on("gear").tub([(-1.50,.34,-.42),(-1.22,.40,-.40)],.035,METAL,7)
        a.on("timber","#6f5c49").trunk((.10,-.1,.18),(.10,.52,.18),.24,.22,n=16);a.on("gear");P=[[V(.10+x*s_,y_,.18+z*s2) for x,z in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))] for y_,s_,s2 in ((.52,.17,.11),(.58,.15,.10),(.64,.12,.085),(.70,.13,.09),(.76,.24,.11),(.86,.25,.115),(.86,0,0))];a.pc.grid(np.array(P),code=METAL);tusk(a,(.33,.80,.18),(1,.05,0),.24,.06,.0,UP,METAL)
        a.barrel((1.20,0,.10),.28,.62,open_=True);a.wheel((1.12,.52,-.42),.30,(0,.0,1),0);a.stone((1.12,.52,-.42),.27,(1,1,.28),14,8,14)
    a.horned((0,2.32,1.18),.34,(0,-.15,1),1.5)
def orc_water(a):
    """Skins on a tripod, a trough hewn from one trunk, leather buckets."""
    top=V(-.62,1.95,-.15)
    for q in (.3,2.4,4.5):a.on("timber","#97816a").pole((-.62+.72*np.cos(q),-.2,-.15+.62*np.sin(q)),top+V(-.10*np.cos(q),.22,-.10*np.sin(q)),.040,.030,n=7)
    a.on("gear").bind(top,UP,.075,4,.016);[(a.rope(top,(-.62+.16*np.cos(q),1.42,-.15+.16*np.sin(q)),.009),a.on("hide",t),a.ball((-.62+.16*np.cos(q),1.10,-.15+.16*np.sin(q)),.21,0,(.8,1.5,.72),14),a.on("gear")) for q,t in ((.5,"#7d5a40"),(2.7,"#94704f"),(4.6,"#6b4c37"))]
    th=np.linspace(np.pi,TAU,11);x=np.linspace(-.72,.72,9);O=np.stack([np.stack([x*0+.55+q,.34+.27*np.sin(t)*np.ones(9),.30*np.cos(t)*np.ones(9)+.05],-1) for q in (0,) for t in th]);O[...,0]=.55+x[None]*1.0;a.on("timber","#6f5c49").sheet(O,ao=.8);I=O.copy();I[...,1]=np.maximum(I[...,1]+.055,.14);I[...,2]=.05+(I[...,2]-.05)*.80;a.sheet(I,ao=.55)
    for sx in (-1,1):e=O[:,0 if sx<0 else -1];c=e.mean(0);a.sheet(np.stack([e,np.broadcast_to(V(c[0],.34,c[2]),e.shape)]),ao=.8)
    w=np.array([[V(.55+x_,.275,.05+z_) for x_ in (-.70,0,.70)] for z_ in (-.24,0,.24)]);a.on("cloth","#5d7480").sheet(w);a.face(-1,UP);[a.stone((.55+s_*.55,.05,.05+z_),.12,(1,.8,1)) for s_ in (-1,1) for z_ in (-.25,.25)]
    for x_,z_ in ((-.15,.55),(.28,.62)):a.on("gear").rod([(0,.0),(0,.13),(.30,.165),(.31,.15),(.10,.13),(.10,0)],LEATHER,16,axis=lambda P,x_=x_,z_=z_:V(x_,.02,z_)+P[...,[0,2,1]]);t=np.linspace(0,np.pi,11);a.tub(np.stack([x_+.155*np.cos(t),.31+.16*np.sin(t),0*t+z_],-1),.010,CORD,5)
def orc_fire(a):
    """The common hearth: a ring of boulders, charred logs, a cauldron on three poles."""
    for i in range(13):q=i/13*TAU+.1;a.stone((1.06*np.cos(q),.10,1.06*np.sin(q)),a.r.uniform(.20,.30),(1,.78,1),9,7,11)
    for i in range(6):q=i/6*TAU;a.on("timber","#2c2420").trunk((.78*np.cos(q),.10,.78*np.sin(q)),(.10*np.cos(q+.5),.30,.10*np.sin(q+.5)),.095,.075,n=9,cut="#1c1714")
    th=ring(20);G=np.array([[V(r_*np.cos(q),.05+.05*(1-r_/.9)+.02*np.sin(q*5+r_*9),r_*np.sin(q)) for q in th] for r_ in (.95,.6,.3,0.)]);a.on("mudplaster","#2e2824").sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP);a.on("gear")
    top=V(0,2.95,0)
    for q in (.55,2.64,4.74):a.on("timber","#7d674f").trunk((1.42*np.cos(q),-.25,1.42*np.sin(q)),top+V(-.24*np.cos(q),.42,-.24*np.sin(q)),.065,.05,n=9,point=.0)
    a.on("gear").bind(top,UP,.12,5,.024);t=np.linspace(0,1,26)[:,None];c=top*(1-t)+V(0,1.62,0)*t;a.tub(c+np.c_[.020*np.sin(t*70),0*t,.020*np.cos(t*70)],.012,METAL,5)
    a.pot((0,.74,0),.46,.58,feet=False);a.tub([(.10,1.05,.10),(.52,1.75,.30)],.018,WOOD,6)
def orc_seat(a):
    a.on("timber","#8a745c").trunk((-.65,.22,0),(.65,.22,0),.28,.275,n=26,ridge=.05);a.rug((0,.478,.0),.55,.24,"hide","#8c6a4a",y=.035);a.on("gear")
    for x in (-.42,.42):a.stone((x,.02,.30),.10,(1.2,.7,1));a.stone((x,.02,-.30),.11,(1.2,.7,1))
def orc_wood(a):
    for row in range(3):
        for i in range(4-row):z=(i-(3-row)*.5)*.34;y=.16+row*.28;a.on("timber",("#8a745c","#7d6650","#96806a")[(i+row)%3]).trunk((-.85+a.r.uniform(-.06,.06),y,z),(.85+a.r.uniform(-.06,.06),y,z+a.r.uniform(-.02,.02)),.16,.15,n=15,ridge=.09)
    for x in (-.6,.6):
        for z in (-.80,.80):a.on("timber","#8a745c").pole((x,-.3,z),(x,.95,z*1.04),.04,.032,n=7)
    a.on("gear")
def orc_block(a):
    """Chopping block with an axe left in it."""
    a.on("timber","#7d6650").trunk((0,-.05,0),(0,.60,0),.34,.33,n=22,ridge=.06);a.on("timber","#a98f70").pole((.02,.62,-.04),(.40,1.24,.30),.022,.020,n=7);d=nrm(V(.38,.62,.34));s=nrm(np.cross(d,V(-.6,0,.7)));e=np.linspace(0,1,6);a.on("gear").pc.grid(np.array([[V(.03,.68,-.03)+V(-.10,-.13,-.08)*q+d*(k*(.05+.05*q))+s*(z*.022*(1-q)) for k,z in ((-1,0),(0,1),(1,0),(0,-1),(-1,0))] for q in e]),code=METAL);[a.on("timber","#b99a74").plank((.42*np.cos(q),.03,.42*np.sin(q)),(.62*np.cos(q+.3),.05,.62*np.sin(q+.3)),.09,.03) for q in (.7,1.9,3.0,4.4,5.3)];a.on("gear")
def orc_totem(a):
    """A clan pole: carved face over face, tusks, skulls and streaming hides."""
    H=4.6;y=np.linspace(-.5,H,60);n=30;th=ring(n);r=.30-.018*y;f=np.exp(-((np.cos(th)<-9)*1.));P=[]
    for h_,rr in zip(y,r):
        g=np.ones(n+1);u=(h_-.35)%1.42/1.42;front=np.clip(np.sin(th),0,1)
        if .35<h_<4.2:
            brow=np.exp(-((u-.74)/.055)**2);nose=np.exp(-((u-.52)/.14)**2)*np.exp(-((th-np.pi/2)/.20)**2);mouth=np.exp(-((u-.24)/.055)**2)*(np.abs(th-np.pi/2)<.75);eye=sum(np.exp(-((u-.60)/.050)**2-((th-np.pi/2-q)/.17)**2) for q in (.42,-.42));chin=np.exp(-((u-.10)/.06)**2);g=g+front*(.20*brow+.42*nose-.34*mouth-.30*eye+.16*chin)-.10*np.exp(-((u-.97)/.03)**2)
        P.append(np.stack([rr*g*np.cos(th),0*th+h_,rr*g*np.sin(th)],-1))
    a.on("timber","#8a6f55").pc.grid(np.array(P),ao=np.clip(np.array([.55+1.5*(np.linalg.norm(q[:,[0,2]],axis=1)/max(rr,.05)-.72) for q,rr in zip(P,r)]),.3,1));a.on("gear")
    for k in range(3):
        b=.35+1.42*k;rr=.30-.018*b
        for sx in (1,-1):tusk(a,(sx*.13,b+.30,rr*.92),(sx*.25,.65,.75),.26,.030,.3,UP);tusk(a,(sx*rr*.9,b+.98,.02),(sx,.55,0),(.95,.70,.55)[k],(.10,.08,.06)[k],.35,UP)
        a.on("cloth",RED).sheet(np.stack([np.stack([(rr+.012)*np.cos(th),0*th+b+1.36+z,(rr+.012)*np.sin(th)],-1) for z in (.05,-.05)]));a.on("gear").bind((0,b+1.40,0),UP,rr+.02,2,.016)
    a.horned((0,H+.10,.05),.62,(0,-.12,1),1.8)
    for q in (.4,1.7,2.9,4.2,5.4):s_=np.linspace(0,1,7)[:,None];c=V(.24*np.cos(q),3.92,.24*np.sin(q));w=nrm(V(-np.sin(q),0,np.cos(q)))*.055;L=c+V(.30*np.cos(q),-1.0,.30*np.sin(q))*s_+V(0,-.30,0)*s_**2;a.on("cloth",("#7a2f20","#b7a182")[int(q)%2]).sheet(np.stack([L-w*(1-.3*s_),L+w*(1-.3*s_)],1))
    a.on("gear");[a.stone((.62*np.cos(q),.06,.62*np.sin(q)),.23,(1,.8,1),9) for q in np.arange(9)/9*TAU];a.horned((.42,.32,.62),.26,(.2,-.1,1),0);a.horned((-.45,.30,.58),.24,(-.3,-.1,1),1.2)
def orc_hideframe(a):
    """A skin laced into a frame to be scraped."""
    for x in (-1.1,1.1):a.on("timber","#97816a").trunk((x,-.35,.0),(x*.96,2.25,-.12),.065,.055,n=9);a.pole((x*.95,-.1,-.85),(x*.95,1.75,-.10),.042,.036,n=7)
    for y in (.32,2.05):a.on("timber","#97816a").pole((-1.3,y,.03-.055*y),(1.3,y,.03-.055*y),.045,.04,n=7)
    n=33;t=ring(n-1);k=1+.16*np.cos(4*t+.8)+.07*np.sin(3*t)+.05*np.cos(9*t);q=np.linspace(1,0,7)[:,None];X=.80*q*k*np.cos(t);Y=1.18+.70*q*k*np.sin(t);G=np.stack([X,Y,.045-.055*Y+.02*np.sin(X*6)*q],-1);a.on("rawhide","#d9c8b2").sheet(G,U=X,V=-Y,ao=np.linspace(.82,1,7)[:,None]*np.ones((7,n)));a.on("gear")
    for i in range(0,n-1,2):
        c=G[0,i];o=V(np.sign(c[0])*1.07,c[1],.03-.055*c[1]) if abs(c[0])/1.1>abs(c[1]-1.18)/.88 else V(c[0],2.02 if c[1]>1.18 else .35,.03-.055*(2.02 if c[1]>1.18 else .35));a.rope(c,o,.008)
def orc_drum(a):
    """A war drum on a frame of horns."""
    f=lambda P:V(0,1.02,0)+np.stack([P[...,0],P[...,1]*.94+P[...,2]*.34,P[...,2]*.94-P[...,1]*.34],-1);n=30;th=ring(n);z=np.linspace(-.34,.34,7);R=.72*(1-.16*(z/.34)**2);P=np.stack([R[:,None]*np.cos(th),R[:,None]*np.sin(th),z[:,None]*np.ones(n+1)],-1);a.on("timber","#8a4a34").pc.grid(f(P),U=np.broadcast_to(th*.7,(7,n+1)),V=np.broadcast_to(z[:,None],(7,n+1)))
    for s_ in (1,-1):
        G=np.stack([np.stack([.72*.84*q*np.cos(th),.72*.84*q*np.sin(th),0*th+s_*(.352+.012*(1-q))],-1) for q in (1.03,.9,.5,0)]);a.on("rawhide","#e6d8c4").sheet(f(G),U=G[...,0],V=G[...,1]);a.face(-1,f(V(0,0,s_)[None])[0]-V(0,1.02,0))
    a.on("gear")
    for i in range(15):q=i/15*TAU;e=lambda q,z_:f(np.array([[.635*np.cos(q),.635*np.sin(q),z_]]))[0];m_=f(np.array([[.735*np.cos(q+.1),.735*np.sin(q+.1),0]]))[0];a.tub([e(q,.35),m_,e(q+.21,-.35)],.011,CORD,5)
    for sx in (1,-1):
        for zz in (.42,-.42):a.on("timber","#7d674f").trunk((sx*.95,-.25,zz),(sx*.70,1.25,zz*.25),.07,.055,n=9)
        a.on("gear");tusk(a,(sx*.72,1.20,0),(sx*.6,.8,0),.75,.075,.4,UP);a.tub([(sx*.93,.35,.40),(sx*.93,.35,-.40)],.04,WOOD,7)
    for x in (.35,.48):a.tub([(x,.03,.62),(x+.35,.05,.95)],.020,WOOD,6);a.ball((x+.36,.055,.96),.055,LEATHER,(1,1,1),9)
def orc_dummy(a):
    """A training post dressed like an enemy."""
    a.on("timber","#8a745c").trunk((0,-.5,0),(0,2.0,0),.09,.075,n=11);a.pole((-.68,1.52,0),(.68,1.58,0),.055,.045,n=8);th=ring(16);y=np.linspace(.72,1.68,9);R=np.array([.20,.30,.335,.34,.33,.33,.31,.22,.07]);P=np.stack([np.stack([r_*1.05*np.cos(th),0*th+h_,r_*.78*np.sin(th)],-1) for r_,h_ in zip(R,y)]);a.on("thatch","#d9c79a").pc.grid(P,U=np.broadcast_to(th*.33,P.shape[:2]),V=np.broadcast_to(-y[:,None],P.shape[:2]));a.on("gear")
    for yy in (.86,1.12,1.40):a.bind((0,yy,0),UP,.33 if yy>1 else .31,2,.013)
    a.tufts(P[0],.20,60,(0,-1,0),lambda c:nrm(V(c[0],0,c[2]))*.4,CORD,.010,.25);a.on("cloth","#b49e7c");a.ball((0,1.90,0),.20,0,(.92,1.12,.95),14);a.on("gear").bind((0,1.73,0),UP,.11,2,.012);[a.tufts(np.array([[sx*.66,1.56,-.03],[sx*.74,1.56,.03]]),.16,16,(sx*1,-.3,0),None,CORD,.009,.35) for sx in (1,-1)]
    f=lambda P:V(0,1.93,0)+P[...,[0,2,1]];a.rod([(.0,.225),(.05,.222),(.14,.19),(.21,.12),(.24,.0)],METAL,18,axis=f);a.target((-.52,1.30,.20),(-.25,0,1),.36,"#6b7a86")
    for q in ((.12,1.35,.27),(-.10,1.10,.28),(.18,1.02,.25)):a.on("timber","#b99a74").pole(q,np.array(q)+V(.10,.18,.62),.011,.010,n=5,bend=0);a.on("gear").tufts(np.array([np.array(q)+V(.085,.155,.50),np.array(q)+V(.10,.18,.60)]),.05,10,(0,1,0),None,TUFT,.008,.5)
def orc_palisade(a,v=0):
    """Three metres of sharpened trunks leaning outwards."""
    n=11
    for i in range(n):
        x=-1.5+3.0*(i+.5)/n;h=1.95+.32*np.sin(i*2.1+v*3)+a.r.uniform(-.1,.1);a.on("timber",("#8a745c","#7d6650","#96806a","#6f5c49")[(i*3+v)%4]).trunk((x,-.55,a.r.uniform(-.03,.03)),(x+a.r.uniform(-.05,.05),h,.16+a.r.uniform(-.03,.03)),.148,.128,n=11,ridge=.09,point=.34)
    for y in (.62,1.45):a.on("timber","#8a745c").pole((-1.62,y,-.14+.08*y),(1.62,y+.03,-.14+.08*y),.055,.05,n=7);a.on("gear");[a.bind((-1.5+3.0*(i+.5)/n,y,-.02+.08*y),V(1,.0,0),.16,1,.016) for i in range(1,n,3)]
    for x in (-1.0,.9):a.on("timber","#7d6650").pole((x,-.3,-1.15),(x,1.55,-.06),.065,.055,n=8)
    a.on("gear")
    if v==1:a.horned((-.55,2.05,.30),.36,(0,-.2,1),1.3)
    if v==2:a.horned((.85,2.0,.32),.30,(.1,-.2,1),0);a.target((-.55,1.05,.34),(0,.1,1),.40,"#8f4a34")
    for i in range(6):a.stone((-1.4+.56*i+a.r.uniform(-.1,.1),.02,.26+a.r.uniform(0,.15)),a.r.uniform(.12,.22),(1,.7,1),8)
def orc_bones(a):
    for i in range(17):q=a.r.uniform(0,TAU);d=.72*np.sqrt(a.r.random());c=V(d*np.cos(q),.05+.16*(1-d/.72)*a.r.uniform(.4,1.6),d*np.sin(q));w=nrm(a.r.normal(0,1,3)*[1,.22,1]);l=a.r.uniform(.28,.62);a.bone(c-w*l/2,c+w*l/2,a.r.uniform(.028,.045))
    a.horned((.18,.34,.18),.36,(.4,-.2,1),1.6);a.horned((-.36,.18,.30),.27,(-.6,-.1,1),0);a.horned((.02,.20,-.42),.30,(.1,-.1,-1),1.2)
    for i in range(6):t=np.linspace(0,1,9);x=-.62+.15*i;a.tub(np.stack([x+0*t,.03+.44*np.sin(t*2.7)*np.ones(9),.46+.36*np.cos(t*2.7)],-1),.020*(1-.4*t),BONE,6)
def orc_shrine(a):
    """The stone in the sacred grove: marked, garlanded, with gifts at its foot."""
    a.lump((0,.95,0),(.46,1.45,.36),5,22,.12)
    f=lambda x,y:V(x,y,.40-.10*(y-.9)**2+.02);a.claws(f,.75,1.65,.62,.045,RED);t=ring(24);a.tub(np.stack([.50*np.cos(t),1.85+.03*np.sin(3*t),.40*np.sin(t)],-1),.022,CORD,6);[tusk(a,(.50*np.cos(q),1.84,.41*np.sin(q)),(np.cos(q)*.2,-1,np.sin(q)*.2),.17,.024,.2) for q in np.linspace(.4,2.7,7)]
    for i,q in enumerate(np.arange(8)/8*TAU):a.stone((1.15*np.cos(q),.10,1.05*np.sin(q)),.20+.05*(i%3),(1,.95,1),9)
    a.pot((.42,.02,.72),.15,.18,feet=False,handle=False,soup="#7a2f20",code=LEATHER);a.pot((-.46,.02,.68),.13,.15,feet=False,handle=False,soup="#a98a4a",code=LEATHER);a.horned((0,.20,.82),.27,(0,-.1,1),1.7)
    for sx in (1,-1):a.on("timber","#97816a").pole((sx*.92,-.3,-.25),(sx*.98,2.4,-.28),.038,.030,n=7);s_=np.linspace(0,1,7)[:,None];L=V(sx*.98,2.28,-.28)+V(sx*.45,-.85,.12)*s_;a.on("cloth",("#7a2f20","#c9b48e")[int(sx>0)]).sheet(np.stack([L-V(0,.07,0)*(1-.3*s_),L+V(0,.07,0)*(1-.3*s_)],1));a.on("gear")
def orc_tower(a):
    """A lookout on four legs, reached by a ladder."""
    H=3.6
    for x in (-1,1):
        for z in (-1,1):a.on("timber","#8a745c").trunk((x*1.25,-.5,z*1.25),(x*.95,H+1.95,z*.95),.12,.095,n=11,point=.18)
    for z in (-1,1):a.on("timber","#8f7a62").pole((-1.20,.35,z*1.21),(1.05,H-.4,z*1.02),.05,.045,n=7);a.pole((1.20,.35,z*1.21),(-1.05,H-.4,z*1.02),.05,.045,n=7)
    for x in (-1,1):a.on("timber","#8f7a62").pole((x*1.21,.35,-1.20),(x*1.02,H-.4,1.05),.05,.045,n=7);a.trunk((x*1.03,H-.10,-1.45),(x*1.03,H-.10,1.45),.09,.085,n=10)
    for i in range(9):a.on("timber",("#9d8567","#8a745c")[i%2]).plank((-1.45,H+.03,-1.28+.32*i),(1.45,H+.03+a.r.uniform(-.02,.02),-1.28+.32*i),.30,.05)
    for z in (-1,1):a.on("timber","#8f7a62").pole((-1.25,H+.95,z*1.0),(1.25,H+.95,z*1.0),.045,.04,n=7);a.awning((-1.10,H+.92,z*1.06),(1.10,H+.92,z*1.06),(1.12,H+.10,z*1.10),(-1.12,H+.10,z*1.10),.03,tint="#a8917a",tie=False)
    a.on("timber","#8f7a62").pole((1.0,H+.95,-1.25),(1.0,H+.95,1.25),.045,.04,n=7);a.awning((1.06,H+.92,-1.0),(1.06,H+.92,1.0),(1.10,H+.10,1.05),(1.10,H+.10,-1.05),.03,tint="#97806a",tie=False)
    a.awning((-1.35,H+2.15,-1.35),(1.35,H+2.15,-1.35),(1.35,H+1.80,1.35),(-1.35,H+1.80,1.35),.12,tint="#cbb69c",fur=14)
    a.ladder((-1.95,-.1,.25),(-1.02,H+.35,.10),.52,11);a.horned((0,H+.95,1.22),.42,(0,-.15,1),1.6);a.on("gear");tusk(a,(.55,H+.10,-.6),(.2,1,.5),.75,.07,.5,UP)
    banner(a,(1.55,0,-1.35),H+3.0,.70,1.5)
def orc_gate(a):
    for sx in (1,-1):great_tusk(a,sx*1.65,0,3.7,.21,.9);a.on("timber","#7d674f").trunk((sx*2.15,-.5,-.15),(sx*2.10,3.45,-.10),.15,.13,n=13,point=.24);a.on("gear").bind((sx*2.11,2.7,-.11),UP,.16,4,.022);a.flag((sx*2.15-.32,2.55,.09),(sx*2.15+.32,2.55,.09),1.35)
    a.on("timber","#7d674f").trunk((-2.5,3.05,-.12),(2.5,3.10,-.10),.13,.12,n=12);a.on("gear").horned((0,3.30,.05),.62,(0,-.15,1),1.8);trophies(a,3.02,.05,0,6,.42)
def kettle(a,s=1.,tint="#6d5a2e",dark=True):
    """A squat kettle on three stones over embers, low enough to stir standing."""
    for q in (.5,2.6,4.7):a.stone((.36*s*np.cos(q),.10*s,.36*s*np.sin(q)),.17*s,(1,1.05,1),9)
    for i in range(5):q=i*1.3;a.on("timber","#2c2420").trunk((.42*s*np.cos(q),.05,.42*s*np.sin(q)),(.05*np.cos(q),.13*s,.05*np.sin(q)),.045*s,.035*s,n=8,cut="#1c1714")
    a.on("glow","#ff6a1a");a.dots([(.12*s*np.cos(q),.10*s,.12*s*np.sin(q)) for q in (.2,1.6,3.,4.4,5.6)],UP,.05*s,0);a.on("gear").pot((0,.24*s,0),.40*s,.50*s,feet=False,soup=tint);[a.on("mudplaster",tint).ball((x*s,.655*s,z*s),r*s,0,(1,.55,1),8) for x,z,r in ((.10,.08,.05),(-.12,-.05,.04),(.02,-.16,.035))];a.on("gear")
def tub(a,s=1.,cloth=("#8a3a26","#b59a78")):
    """A sawn-off cask of water, a flat stone to beat the washing on, a basket of what is still to be done."""
    a.barrel((0,.0,-.44*s),.42*s,.40*s,open_=True);th=ring(24);q=np.linspace(1,0,4)[:,None];G=np.stack([.385*s*q*np.cos(th),.31*s+0*q*th,-.44*s+.385*s*q*np.sin(th)],-1);a.on("mudplaster","#4a5c5c").sheet(G);a.face(-1,UP);a.on("gear")
    a.stone((0,.02*s,.10*s),.30*s,(1.25,.42,.85),5,7,11);a.stone((-.42*s,.03*s,-.02*s),.10*s,(1.1,.7,1.));a.stone((.40*s,.02*s,.18*s),.08*s,(1,.7,1.2))
    n=12;u,v=np.meshgrid(np.linspace(-1,1,n),np.linspace(-1,1,n));G=np.stack([u*.24*s+.02*s*np.sin(v*5),.150*s-.05*s*np.clip(u*u*1.1+v*v*.8-.35,0,2)+.012*s*np.sin(u*8+v*3),.10*s+v*.19*s+.02*s*np.sin(u*4)],-1);a.on("cloth",cloth[0]).sheet(G);a.face(-1,UP)
    # one piece hangs over the rim
    t=np.linspace(0,1,12);w=np.linspace(-1,1,8);G=np.array([np.stack([.30*s+w*.13*s*(1-.1*q),np.full(8,.42*s-max(0,q-.30)*.46*s-abs(q-.30)*.02*s),-.38*s+(q-.35)*.62*s*(q<.42)+.045*s*(q>=.42)+.008*s*np.sin(w*5+q*6)],-1) for q in t]);a.on("cloth",cloth[1]).sheet(G);a.on("gear")
    n=18;th=ring(n);z=np.linspace(0,1,6);R=(.20+.07*z)*s;P=np.stack([.70*s+R[:,None]*np.cos(th),(.30*s*z)[:,None]*np.ones(n+1),-.22*s+R[:,None]*np.sin(th)],-1);a.on("wattle","#b0956a").sheet(P);a.on("cloth",cloth[0]).ball((.70*s,.28*s,-.22*s),.20*s,0,(1.1,.55,1.1),12);a.on("cloth",cloth[1]).ball((.62*s,.34*s,-.16*s),.12*s,0,(1.2,.6,1.),10);a.on("gear")
def quern(a,s=1.):
    """A saddle quern: a dished stone on a hide, meal at its end, grain waiting in a pot."""
    a.rug((0,0,-.10*s),.72*s,.62*s,"rawhide","#a58a68",False,.012);a.stone((0,.05*s,-.05*s),.30*s,(.78,.46,1.35),4,8,13);a.stone((0,.0*s,-.36*s),.13*s,(1.1,.8,.8));
    a.on("mudplaster","#d8c79a");a.ball((0,.055*s,-.62*s),.17*s,0,(1.15,.42,.8),12);a.ball((.0,.185*s,-.10*s),.09*s,0,(1.2,.16,2.0),10);a.on("gear")
    a.pot((.52*s,0,-.42*s),.17*s,.26*s,feet=False,handle=False,soup="#c9ad6a",code=LEATHER);a.sack((-.56*s,0,-.40*s),.20*s,.44*s,tint="#a58a62");a.on("mudplaster","#c9ad6a").ball((-.34*s,.02*s,-.18*s),.055*s,0,(1.4,.4,1.),8);a.on("gear")
def orc_net(a):
    """Fish and herbs drying on a long line between forked poles."""
    for x in (-1.7,0,1.7):a.on("timber","#97816a").pole((x,-.3,0),(x*.99,1.95,0),.05,.04,n=7)
    for y in (1.35,1.88):a.on("timber","#97816a").pole((-1.9,y,0),(1.9,y+.02,0),.030,.027,n=6)
    for y in (1.35,1.88):
        for i in range(12):
            x=-1.6+i*.29;l=.34;s_=np.linspace(0,1,6);w=.055*np.sin(np.clip(s_*.9+.1,0,1)*np.pi)**.7;P=np.stack([np.stack([x+w*np.cos(q),y-.06-l*s_,w*.45*np.sin(q)],-1) for q in ring(6)],1);a.on("hide",("#b3a288","#8f7f6c")[i%2]).pc.grid(P);a.on("gear").rope((x,y+.01,0),(x,y-.08,0),.006)
LIST={"orc_tub":lambda a:tub(a,1.12),"orc_quern":lambda a:quern(a,1.12),"orc_tent_1":lambda a:tent(a,0),"orc_tent_2":lambda a:tent(a,1),"orc_tent_3":lambda a:tent(a,2),"orc_hall_tent":hall_tent,
 "orc_lodge_1":lambda a:lodge(a,0),"orc_lodge_2":lambda a:lodge(a,1),"orc_lodge_3":lambda a:lodge(a,2),"orc_lodge_iron_1":lambda a:lodge(a,0,1),"orc_lodge_iron_2":lambda a:lodge(a,1,1),"orc_lodge_iron_3":lambda a:lodge(a,2,1),
 "orc_hall_bronze":lambda a:clan_hall(a,0),"orc_hall_iron":lambda a:clan_hall(a,1),"orc_food":orc_food,"orc_materials":orc_materials,"orc_craft_stone":lambda a:orc_craft(a,0),"orc_craft_metal":lambda a:orc_craft(a,1),"orc_water":orc_water,
 "orc_fire":orc_fire,"orc_seat":orc_seat,"orc_wood":orc_wood,"orc_block":orc_block,"orc_totem":orc_totem,"orc_hideframe":orc_hideframe,"orc_drum":orc_drum,"orc_dummy":orc_dummy,"orc_palisade_1":lambda a:orc_palisade(a,0),"orc_palisade_2":lambda a:orc_palisade(a,1),"orc_palisade_3":lambda a:orc_palisade(a,2),"orc_bones":orc_bones,"orc_shrine":orc_shrine,"orc_tower":orc_tower,"orc_gate":orc_gate,"orc_dryline":orc_net,"orc_kettle":kettle,"orc_banner":lambda a:banner(a,(0,0,0),4.2,.85,1.8)}
