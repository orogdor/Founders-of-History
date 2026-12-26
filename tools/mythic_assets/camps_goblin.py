"""Warrens and stilt villages of the goblins: everything is found, stolen, bent and used again."""
from campkit import *
from camps_orc import horned,kettle,tub,quern
SCRAP=("#d8b88c","#b99468","#c9a77e","#9c7c5a","#e2cba4","#a58a6c")
PAINT=("#8fa9ad","#b3705a","#a9b083","#c9a45c","#7f8f9c")
def scrap(a):
    """A board from somewhere: raw wood mostly, now and then a painted one."""
    k=a.r.random();a.on("paletimber",PAINT[a.r.integers(5)] if k<.20 else SCRAP[a.r.integers(6)]) if k<.62 else a.on("timber",("#a88b6c","#8c7258","#bfa283")[a.r.integers(3)])
def nails(a,q,way,s=.009):
    a.dots(q,way,s)
def hoarding(a,p,q,h0,h1,out,door=None,hole=None,lean=.03,t=.032,foot=-.25):
    """Upright boards of all widths from p to q; `door` and `hole` are gaps: (from, to, height) and (from, to, low, high) in metres."""
    p,q=np.array(p,float),np.array(q,float);L=np.linalg.norm(q-p);d=(q-p)/L;out=np.array(out,float);x=0.;tops=[]
    while x<L-.03:
        w=min(a.r.uniform(.13,.27),L-x);c=x+w/2;h=np.interp(c,[0,L],[h0,h1])+a.r.uniform(-.10,.13);b=foot;l=a.r.normal(0,lean);o=out*a.r.uniform(0,.026);x+=w+.006
        if door and door[0]<c<door[1]:b=door[2]+a.r.uniform(-.03,.05)
        if h-b<.08:continue
        scrap(a);cut=[(b,h)]
        if hole and hole[0]<c<hole[1]:cut=[(b,hole[2]+a.r.uniform(-.03,.03)),(hole[3]+a.r.uniform(-.03,.03),h)]
        for y0,y1 in cut:
            if y1-y0>.05:a.plank(p+d*c+UP*y0+o,p+d*(c+l*(y1-y0))+UP*y1+o,w,t,out)
        a.on("gear");nails(a,[p+d*(c+s)+UP*(b+.12 if b>0 else .22)+o+out*t*.55 for s in (-w*.25,w*.25)]+[p+d*(c+s+l*h)+UP*(h-.18)+o+out*t*.55 for s in (-w*.25,w*.25)],out);tops.append(h)
    for y in (.38,.80):
        if door:
            for s0,s1 in ((0,door[0]-.02),(door[1]+.02,L)):
                if s1-s0>.15:scrap(a);a.plank(p+d*s0+UP*(h0*y)+out*.05,p+d*s1+UP*(h1*y+a.r.uniform(-.07,.07))+out*.05,.11,.026,out)
        else:scrap(a);a.plank(p+UP*(h0*y)+out*.05,q+UP*(h1*y+a.r.uniform(-.07,.07))+out*.05,.11,.026,out)
    a.on("gear")
def lantern(a,c,s=1.,hook=.0):
    """c is the ring it hangs from."""
    c=np.array(c,float);f=lambda P:c+P[...,[0,2,1]]*s
    if hook:a.rope(c,c+UP*hook,.008)
    a.rod([(-.075,.0),(-.075,.050),(-.090,.075),(-.10,.075),(-.10,.066)],METAL,8,axis=f);a.rod([(-.27,.066),(-.27,.080),(-.295,.080),(-.295,0)],METAL,8,axis=f);a.on("glow","#ffb347");a.rod([(-.265,.0),(-.265,.050),(-.20,.060),(-.12,.045),(-.105,.0)],0,10,axis=f);a.on("gear");t=np.linspace(0,TAU,13);a.tub(c+np.stack([.030*np.cos(t),-.045+.030*np.sin(t),0*t],-1)*s,.0055*s,METAL,5)
    for i in range(4):q=i/4*TAU+.4;a.tub([c+V(.068*np.cos(q),-.10,.068*np.sin(q))*s,c+V(.068*np.cos(q),-.275,.068*np.sin(q))*s],.006*s,METAL,5)
def pipe(a,p,h,r=.085,bend=.28,yaw=.6):
    """A stove pipe with a kink and a hat."""
    p=np.array(p,float);d=V(np.cos(yaw),0,np.sin(yaw))*bend;c=[p-UP*.3,p+UP*h*.42,p+UP*h*.50+d*.35,p+UP*h*.62+d,p+UP*h+d*1.08];a.tub(c,r,METAL,14,smooth_=.6,m=26)
    for q in (.05,.40,.68,.95):y=h*q;b=p+UP*y+d*np.interp(q,[0,.42,.62,1],[0,0,1,1.08]);a.rod([(-.02,r*.9),(-.02,r*1.14),(.02,r*1.14),(.02,r*.9)],METAL,14,axis=lambda P,b=b:b+P[...,[0,2,1]])
    top=p+UP*(h+.02)+d*1.08;a.rod([(.10,r*1.9),(.105,r*1.9),(.24,.012),(.24,0)],METAL,14,axis=lambda P:top+P[...,[0,2,1]]);[a.tub([top+V(r*np.cos(q),-.04,r*np.sin(q)),top+V(r*1.5*np.cos(q),.13,r*1.5*np.sin(q))],.008,METAL,5) for q in (.3,2.4,4.5)];return top
def mushroom(a,c,r,tint="#b3573a",h=None):
    c=np.array(c,float);h=h or r*1.35;w=V(a.r.uniform(-.2,.2)*r,0,a.r.uniform(-.2,.2)*r);t=np.linspace(0,1,5)[:,None];a.on("cloth","#e8dcc0").tub(c-UP*.03+(UP*(h+.03)+w)*t,np.array([.30,.24,.20,.19,.22])*r,0,8);th=ring(16);b=np.array([[.18,-.06],[.62,-.10],[.98,-.04],[1.,.06],[.82,.30],[.48,.50],[.16,.58],[0,.59]])*r;a.on("cloth",tint).pc.grid(np.array([np.stack([c[0]+w[0]+q*np.cos(th),0*th+c[1]+h+y,c[2]+w[2]+q*np.sin(th)],-1) for q,y in b]),ao=np.array([.4,.55,.8,1,1,1,1,1])[:,None]);a.on("cloth","#efe4cb")
    for i in range(7):q=a.r.uniform(0,TAU);k=a.r.uniform(.25,.85);a.dots([c+w+V(k*r*np.cos(q),h+r*(.575-.52*k**2.3),k*r*np.sin(q))],(k*np.cos(q),1,k*np.sin(q)),r*a.r.uniform(.07,.13),0)
    a.on("gear")
def mound(a,c,s,seed,cutz=None,flat=.0,tint="#d9dcae"):
    """Turf heaped over a burrow. Returns its surface as a function of angle and rise."""
    r=np.random.default_rng(seed);n=52;m=18;th=ring(n);u=np.linspace(0,1,m);k=r.uniform(0,TAU,6);c=np.array(c,float)
    def f(t,x,push=0.):t,x=np.asarray(t,float),np.asarray(x,float);g=1+.05*np.sin(2*t+k[0])+.045*np.sin(3*t+k[1])+.022*np.sin(7*t+k[2]);q=np.cos(x*np.pi/2)**.72;y=np.sin(x*np.pi/2)**.86;y=y*(1+.06*np.sin(t+k[3])*np.cos(x*np.pi/2));return c+np.stack([(s[0]*g*q+push*q)*np.sin(t),(s[1]+push)*y,(s[2]*g*q+push*q)*np.cos(t)],-1)
    T,X=np.meshgrid(th,u[::-1]);P=f(T,X);P[-1,:,1]-=.30;nn=gf(r.normal(0,1,(m,n+1)),(1.5,1.5),mode=("nearest","wrap"));nn/=nn.std();nn[:,-1]=nn[:,0];P=P+(P-c)*(.010*nn)[...,None]
    if cutz is not None:P[...,2]=np.minimum(P[...,2],cutz+.05*np.sin(P[...,0]*5))
    L=np.hypot(s[0],s[1]);D_=np.concatenate([np.zeros((1,n+1)),np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=2),0)]);a.on("turf",tint).pc.grid(P,U=D_*np.sin(T),V=D_*np.cos(T),ao=np.clip(.70+.30*X**.5+.07*nn,.45,1))
    # long grass and roots at the rim and over the front
    a.on("gear");E=f(th,np.zeros(n+1)+.03);E=E[(E[:,2]<(cutz if cutz is not None else 9)-.05)];a.pc.name="gear";was=a.pc;a.tufts(E,.20,150,(0,.55,0),lambda q:nrm((q-c)*[1,0,1])*.55,CORD,.010,.35);return f
def round_door(a,c,r,out=(0,0,1),ajar=.0,tint=None):
    """A door cut from a barrel head or a cart: boards within an iron tyre."""
    c=np.array(c,float);o=nrm(np.array(out,float));x=nrm(np.cross(UP,o));n=7
    for i in range(n):
        q=-r+(i+.5)*2*r/n;h=np.sqrt(max(r*r-q*q,.01))*.97;scrap(a) if tint is None else a.on("paletimber",tint);a.plank(c+x*q-UP*h,c+x*q+UP*h,2*r/n*.95,.045,o)
    a.on("gear");t=ring(30)[:,None];a.tub(c+x*np.cos(t)*r+UP*np.sin(t)*r+o*.012,.034,METAL,7);a.on("timber","#7d6650").plank(c-x*r*.88+UP*.16+o*.04,c+x*r*.88+UP*.10+o*.04,.10,.035,o);a.plank(c-x*r*.88-UP*.18+o*.04,c+x*r*.88-UP*.22+o*.04,.10,.035,o);a.on("gear");nails(a,[c+x*k*r+UP*(.15 if s_>0 else -.20)+o*.065 for k in (-.7,-.35,0,.35,.7) for s_ in (1,-1)],o,.013);a.ball(c+x*r*.62-UP*.02+o*.08,.040,METAL,(1,1,1),10);y=np.linspace(0,TAU,15);a.tub(c+x*(r*.62)[...,None]*1+o*.075-UP*.09+np.stack([.05*np.cos(y),.05*np.sin(y),0*y],-1),.010,METAL,6) if False else None
def frame(a,c,w,h,out=(0,0,1),z=.06):
    """Crooked door frame."""
    c=np.array(c,float);o=nrm(np.array(out,float));x=nrm(np.cross(UP,o))
    for s_ in (1,-1):a.on("timber","#8f755a").trunk(c+x*s_*w/2-UP*.3+o*z,c+x*s_*(w/2-.03)+UP*(h+.05*s_)+o*(z+.03),.075,.065,n=9)
    a.trunk(c-x*(w/2+.20)+UP*(h+.02)+o*(z+.03),c+x*(w/2+.17)+UP*(h+.10)+o*(z+.03),.080,.07,n=9);a.on("gear");[a.bind(c+x*s_*(w/2-.02)+UP*h+o*(z+.03),UP,.095,2,.012) for s_ in (1,-1)]
def junk(a,c,items,spread=.5):
    """Odds and ends leaning about."""
    c=np.array(c,float)
    for i,k in enumerate(items):
        p=c+V(a.r.uniform(-spread,spread),0,a.r.uniform(-spread*.6,spread*.6))
        if k=="barrel":a.barrel(p,.22,.52,tint="#b8936a")
        elif k=="keg":a.barrel(p+UP*.17,.16,.36,way=V(a.r.uniform(-1,1),0,1),tint="#c9a77c")
        elif k=="crate":a.crate(p,(.46,.34,.38),a.r.uniform(-.6,.6),"#c9a77e")
        elif k=="sack":a.sack(p,.18,.40,("#bda47a","#9c8a68","#c9b48e")[a.r.integers(3)],a.r.uniform(-.2,.2))
        elif k=="wheel":a.wheel(p+UP*.42,.40,(.25,.30,1),7)
        elif k=="pot":a.pot(p,.17,.22,feet=True,soup=None)
        elif k=="shield":a.target(p+UP*.36,(a.r.uniform(-.3,.3),.45,1),.34,PAINT[a.r.integers(5)])
        elif k=="helm":a.rod([(0,.135),(.03,.137),(.10,.125),(.17,.075),(.19,0)],METAL,16,axis=lambda P,p=p:p+P[...,[0,2,1]])
        elif k=="shroom":mushroom(a,p,a.r.uniform(.08,.17),("#b3573a","#c98a4a","#a88f6a")[a.r.integers(3)])
def burrow(a,v):
    """A home dug under turf, its front boarded with whatever was at hand."""
    sx,sy,sz=((1.95,1.95,1.75),(1.85,2.15,1.65),(2.05,1.80,1.80))[v];fz=.95;f=mound(a,(0,0,-.25),(sx,sy,sz),31+v,fz-.10)
    w=1.32;d0=(.55,.95,.72)[v];hoarding(a,(-w,0,fz),(w,0,fz),1.18,1.30,(0,0,1),(d0,d0+.98,1.36),((1.85,2.25,.78,1.08) if v!=1 else (.30,.66,.75,1.05)))
    # the gable above follows the hill
    for i in range(11):x=-1.15+i*.23;h=1.28+.56*np.sqrt(max(0,1-(x/1.30)**2));scrap(a);a.plank((x,1.16,fz+.01),(x+a.r.normal(0,.02),h+a.r.uniform(-.04,.06),fz+.02),.20,.030,(0,0,1))
    a.on("gear");c=V(-w+d0+.49,.70,fz+.07);round_door(a,c,.55 if v!=1 else .52,tint=("#a9b083",None,"#8fa9ad")[v]);frame(a,(c[0],0,fz),1.12,1.38);wx=(.72 if v!=1 else -.84);a.on("glow","#ffb04a");a.sheet([[(wx-.17,1.06,fz-.03),(wx+.17,1.06,fz-.03)],[(wx-.17,.78,fz-.03),(wx+.17,.78,fz-.03)]]);a.face(-1,(0,0,1));a.on("gear");a.tub([(wx,.74,fz+.03),(wx,1.10,fz+.03)],.012,METAL,5);a.tub([(wx-.2,.92,fz+.03),(wx+.2,.92,fz+.03)],.012,METAL,5)
    # a crooked porch roof of shingles and an old shield
    y0=1.62;G=np.array([[V(x,y0+.04*np.sin(x*3+v)-.30*u_,fz-.05+.72*u_) for x in np.linspace(c[0]-.85,c[0]+.85,9)] for u_ in np.linspace(0,1,6)]);a.on("shingle","#c9b79c").sheet(G,V=np.linspace(0,.78,6)[:,None]*np.ones((6,9)));a.sheet(G-UP*.03,ao=.4);a.face(-2,UP);a.face(-1,(0,-1,0))
    for s_ in (1,-1):a.on("timber","#8f755a").pole((c[0]+s_*.80,-.25,fz+.62),(c[0]+s_*.76,1.36,fz+.60),.045,.038,n=7)
    a.on("gear");lantern(a,(c[0]+.74,1.30,fz+.66));pipe(a,f(2.6+v,.62),1.05,.080,.24,v*2.)
    junk(a,(-1.55 if v!=1 else 1.5,0,.95),(("barrel","sack","shroom","helm"),("crate","shield","sack"),("wheel","keg","shroom","shroom"))[v],.28);junk(a,(1.70,0,-.1),(("shroom","shroom"),("barrel",),("sack","shroom"))[v],.2)
    # planks and a wheel on the hill, washing between two sticks
    p=f(1.1,.42,.02);a.on("timber","#8c7258").plank(p+V(-.4,.05,.1),p+V(.45,-.12,-.35),.22,.03,(.6,.8,.2));a.on("gear")
    if v==2:a.wheel(f(5.0,.45,.06),.42,(np.sin(5.0),.9,np.cos(5.0)),8)
    if v==1:q0,q1=f(4.4,.55,.0),f(5.7,.35,.0);[a.on("timber","#a58a6c").pole(q,q+UP*1.0,.025,.02,n=6) for q in (q0,q1)];a.on("gear").rope(q0+UP*.95,q1+UP*.95,.007,.08);[a.awning(m_+V(-.12,0,0),m_+V(.12,0,0),m_+V(.14,-.36,.03),m_+V(-.14,-.38,.03),.0,"cloth",t_,5,6,tie=False) for m_,t_ in ((q0*.65+q1*.35+UP*.88,"#8fa9ad"),(q0*.35+q1*.65+UP*.88,"#c9a45c"))]
    for i in range(7):t_=(-.55+i*.18)*1.0+np.pi*.0;a.stone((np.sin(t_*2.)*(sx+.1),.03,fz+.12+.05*np.cos(i*2)) if abs(np.sin(t_*2.)*(sx+.1))>.9 and abs(np.sin(t_*2.)*(sx+.1)-c[0])>.7 else (-1.5+i*.12,.02,fz+.35),.11,(1,.7,1))
def burrow_hall(a):
    """The big warren: three hills, a crooked tower of planks, a gate from two cart wheels."""
    f1=mound(a,(0,0,-.7),(2.75,2.65,2.25),41,.85);f2=mound(a,(-2.05,0,-1.1),(1.55,1.65,1.6),42);f3=mound(a,(2.15,0,-1.0),(1.45,1.45,1.55),43);fz=.98
    hoarding(a,(-1.95,0,fz),(1.95,0,fz),1.55,1.70,(0,0,1),(1.32,2.62,1.72),(.45,.95,.95,1.30));[(scrap(a),a.plank((x,1.52,fz+.01),(x,1.68+.80*np.sqrt(max(0,1-(x/1.95)**2))+a.r.uniform(-.05,.06),fz+.02),.215,.032,(0,0,1))) for x in np.linspace(-1.75,1.75,16)];a.on("gear")
    round_door(a,(0,.80,fz+.08),.68,tint="#b3705a");frame(a,(0,0,fz),1.42,1.72)
    for s_ in (1,-1):a.wheel((s_*1.32,.95,fz+.18),.62,(s_*.12,.0,1),9);a.on("timber","#8f755a").trunk((s_*1.95,-.35,fz+.85),(s_*1.85,2.35,fz+.78),.10,.08,n=10);a.on("gear");lantern(a,(s_*1.62,2.05,fz+.80),1.15,.12)
    G=np.array([[V(x,2.42+.10*np.sin(x*1.7)-.42*u_,fz-.05+1.05*u_) for x in np.linspace(-2.2,2.2,17)] for u_ in np.linspace(0,1,8)]);a.on("shingle","#c9b79c").sheet(G,V=np.linspace(0,1.15,8)[:,None]*np.ones((8,17)));a.sheet(G-UP*.035,ao=.4);a.face(-2,UP);a.face(-1,(0,-1,0));a.on("timber","#8f755a").trunk((-2.1,2.05,fz+.78),(2.1,2.12,fz+.78),.075,.07,n=9);a.on("gear")
    # the lookout: a box of boards on the middle hill
    b=V(.55,2.35,-1.05);w=.62
    for s_,t_ in ((1,1),(1,-1),(-1,1),(-1,-1)):a.on("timber","#8f755a").trunk(b+V(s_*w,-.9,t_*w),b+V(s_*w*.86+.08,1.75,t_*w*.86),.065,.05,n=9)
    for o,p_,q_ in (((0,0,1),(-w,.0,w),(w,.0,w)),((1,0,0),(w,0,w),(w,0,-w)),((-1,0,0),(-w,0,-w),(-w,0,w)),((0,0,-1),(w,0,-w),(-w,0,-w))):hoarding(a,b+V(*p_)*[1,1,1]-UP*.0,b+V(*q_),.85,.90,o,foot=-.5)
    ap=b+V(.08,2.55,0);R_=np.array([b+V(x*.92,1.62+.05*np.sin(x*5),z*.92) for x,z in ((-1,1),(0,1.12),(1,1),(1.12,0),(1,-1),(0,-1.12),(-1,-1),(-1.12,0),(-1,1))]);a.on("oldreed","#cfc7a4").sheet(np.stack([ap+(R_-ap)*q-UP*.10*np.sin(q*np.pi) for q in np.linspace(.02,1.06,7)]),U=np.broadcast_to(np.arange(9)*.55,(7,9)),V=np.linspace(0,1.3,7)[:,None]*np.ones((7,9)));a.on("gear");a.tufts(R_*1.0+(R_-ap)*.05,.14,120,(0,-1,0),None,CORD,.010,.35)
    lantern(a,b+V(.05,1.45,.55),1.1);a.on("timber","#a58a6c").pole(ap-UP*.3,ap+UP*1.25,.028,.02,n=6);t=np.linspace(0,1,9)[:,None];y=np.linspace(-1,1,5)[None];F=ap+UP*1.12+np.stack([.95*t+0*y,-.02+.30*y*(1-t*.8)-.10*t+.05*np.sin(t*7),.10*np.sin(t*6)+0*y],-1);a.on("cloth","#8f4632").sheet(F);a.on("gear")
    pipe(a,f2(2.2,.75),1.2,.10,.30,2.5);pipe(a,f3(1.4,.70),.95,.075,.2,.3);junk(a,(-2.55,0,.75),("barrel","crate","sack","helm","shroom"),.42);junk(a,(2.6,0,.8),("shield","barrel","keg","sack","shroom"),.42);round_door(a,(-2.05,.52,.42),.42,(-.15,0,1));round_door(a,(2.2,.48,.44),.38,(.15,0,1),tint="#a9b083")
    [mushroom(a,f1(t_,x_,-.02),r_,c_) for t_,x_,r_,c_ in ((4.9,.40,.22,"#b3573a"),(5.2,.32,.15,"#b3573a"),(1.0,.45,.17,"#c98a4a"),(1.35,.36,.11,"#c98a4a"))]
def deck(a,x0,x1,z0,z1,y,n=None):
    n=n or int((z1-z0)/.19);[(scrap(a),a.plank((x0-a.r.uniform(0,.14),y+a.r.uniform(-.012,.012),z0+(i+.5)*(z1-z0)/n),(x1+a.r.uniform(0,.14),y+a.r.uniform(-.012,.012),z0+(i+.5)*(z1-z0)/n),(z1-z0)/n*.93,.045,UP)) for i in range(n)];a.on("gear")
def reedroof(a,x0,x1,yr,yl,yrr,z0,z1,over=.28,mat="oldreed",tint="#d6cdac",sag=.10):
    """A saddle roof of reeds, ridge along z, both sides of their own length."""
    n=15;m=9;z=np.linspace(z0-over,z1+over,n);xm=(x0+x1)/2+.08;dip=sag*np.sin(np.linspace(0,1,n)*np.pi);wob=.03*np.sin(z*3.1)
    for s_,xe,ye in ((-1,x0-over,yl),(1,x1+over,yrr)):
        q=np.linspace(0,1,m)[:,None];G=np.stack([xm+(xe-xm)*q+wob[None]*q,yr-dip[None]+(ye-yr)*q**.92+.02*np.sin(z*7)[None]*q,z[None]+0*q],-1);L=np.hypot(xe-xm,ye-yr);a.on(mat,tint).sheet(G,U=z[None]+0*q,V=q*L+0*z[None],ao=np.clip(.9+.1*q+0*z[None],.4,1));a.face(-1,V(s_*.6,1,0));U_=G.copy();U_[...,1]-=.09;a.sheet(U_,U=z[None]+0*q,V=q*L+0*z[None],ao=.42);a.face(-1,V(0,-1,0));a.on("gear");a.tufts(G[-1]-UP*.03,.15,int(60*(z1-z0)),(s_*.5,-1,0),None,CORD,.011,.28)
        for zz in (0,-1):a.on(mat,tint).sheet(np.stack([G[:,zz],U_[:,zz]],1),ao=.6);a.on("gear");a.tufts(G[:,zz]-UP*.04,.10,int(26*L),(0,-.6,0),(0,0,1 if zz else -1),CORD,.010,.3)
    p0,p1=V(xm,yr+.05,z0-over-.05),V(xm,yr+.05,z1+over+.05);a.on("timber","#8f755a").pole(p0,p1,.055,.05,n=8);[a.pole((xm-.42,yr-.38,zz),(xm+.16,yr+.32,zz),.032,.028,n=6) for zz in np.linspace(z0+.1,z1-.1,4)];[a.pole((xm+.42,yr-.38,zz+.03),(xm-.16,yr+.32,zz+.03),.032,.028,n=6) for zz in np.linspace(z0+.1,z1-.1,4)];a.on("gear")
def stilt(a,v,big=False):
    """A hut on crooked legs over wet ground: boards, reeds, ropes and a ladder."""
    y=(1.45,1.62,1.30)[v]+.25*big;X=(1.38,1.28,1.45)[v]*(1.45 if big else 1);Z0,Z1=-1.35*(1.2 if big else 1),.72;zf=Z1+.78;h=1.55+.25*big
    for x in np.linspace(-X,X,3 if not big else 4):
        for z in (Z0,-.25,zf-.05):k=a.r.normal(0,.10,2);a.on("timber",("#8f755a","#a58a6c")[a.r.integers(2)]).trunk((x*1.10+k[0],-.75,z*1.08+k[1]),(x,y+(1.05 if z>.9 and abs(x)>X*.9 else .02),z),.090,.072,n=9,ridge=.10)
    for s_ in (1,-1):a.on("timber","#a58a6c").pole((s_*X*1.08,.15,Z0),(s_*X*.98,y-.15,zf),.042,.036,n=6);a.pole((s_*X,y-.10,Z0-.12),(s_*X,y-.10,zf+.12),.060,.055,n=8)
    a.pole((-X*1.05,.25,Z0),(X,y-.2,Z0),.042,.036,n=6);a.pole((X*1.05,.30,Z0),(-X,y-.2,Z0),.042,.036,n=6);a.on("gear");deck(a,-X-.10,X+.10,Z0-.12,zf+.05,y)
    dx=(.25,-.30,.05)[v]*(1.6 if big else 1);L=2*X
    q=V(0,y+.02,0);hoarding(a,q+V(-X,0,Z1),q+V(X,0,Z1),h,h+.12,(0,0,1),(X+dx-.40,X+dx+.40,1.36),((.25,.62,.70,1.02) if dx>0 else (L-.68,L-.28,.70,1.02)),foot=0.);hoarding(a,q+V(X,0,Z1),q+V(X,0,Z0),h+.05,h,(1,0,0),None,(.7,1.1,.75,1.05),foot=0.);hoarding(a,q+V(X,0,Z0),q+V(-X,0,Z0),h,h,(0,0,-1),foot=0.);hoarding(a,q+V(-X,0,Z0),q+V(-X,0,Z1),h,h+.05,(-1,0,0),None,(.6,1.0,.75,1.05),foot=0.)
    yr=y+h+(.95,1.10,.85)[v]+.35*big
    for z,o in ((Z1,1),(Z0,-1)):
        for x in np.linspace(-X+.12,X-.12,int(L/.24)):t_=yr-(yr-(y+h))*abs(x-.08)/(X)-.08;(scrap(a),a.plank((x,y+h-.10,z+o*.02),(x,max(t_,y+h),z+o*.02),.225,.028,(0,0,o))) if t_>y+h-.05 else None
    a.on("gear");reedroof(a,-X,X,yr,y+h-.02,y+h+.03,Z0,Z1+.12,.34,("oldreed","thatch","oldreed")[v],("#d9d0b0","#c9b78e","#cbbfa0")[v])
    # patches: hides, a door leaf, an old sail
    a.on("glow","#ffb04a");wx=(-X+.43) if dx>0 else (X-.48);a.sheet([[(wx-.17,y+1.04,Z1-.03),(wx+.17,y+1.04,Z1-.03)],[(wx-.17,y+.72,Z1-.03),(wx+.17,y+.72,Z1-.03)]]);a.face(-1,(0,0,1));a.on("gear");a.tub([(wx,y+.68,Z1+.05),(wx,y+1.08,Z1+.05)],.012,METAL,5)
    frame(a,(dx,y,Z1),.90,1.38);b=V(dx-.40,y,Z1+.04);way=nrm(V(-.55,0,.9)) ;[(scrap(a),a.plank(b+way*(.10+.19*i)+UP*.04,b+way*(.10+.19*i)+UP*1.30,.185,.035,(.9,0,.55))) for i in range(4)];a.on("gear")
    a.ladder((dx+.05,-.12,zf+.62),(dx+.05,y+.40,zf+.02),.50,8+2*big,.036,"#b99a74")
    # rail of rope, lanterns, things hung out
    for s_ in (1,-1):
        for yy in (.45,.85):a.rope((s_*X,y+yy,Z1),(s_*X,y+yy,zf-.05),.012,.04);a.rope((s_*X,y+yy,zf-.05),(dx+s_*.36,y+yy-.05,zf-.03),.012,.05)
        a.on("timber","#a58a6c").pole((dx+s_*.36,y-.1,zf-.03),(dx+s_*.36,y+.95,zf-.03),.035,.03,n=6);a.on("gear")
    lantern(a,(-X-.02,y+1.0,zf+.02),1.05);lantern(a,(dx+.55,y+h-.02,Z1+.22),.95,.10);pipe(a,(X*.45,y+h+.45,Z0+.45),1.15,.075,.22,1.)
    junk(a,(X*.62 if dx<=0.1 else -X*.55,y+.03,zf-.42),(("sack","keg"),("barrel",),("crate","pot"))[v],.14);junk(a,(-X*.55,0,-.35),(("barrel","shroom","wheel"),("crate","keg","shroom"),("sack","barrel","shroom"))[v],.42)
    for i in range(5+3*big):x=-X+.3+i*.30;P=np.stack([np.stack([.045*np.sin(np.clip(u_*.9+.1,0,1)*np.pi)**.7*np.cos(ring(6))+x,0*ring(6)+y-.16-.30*u_,.022*np.sin(ring(6))+zf+.10],-1) for u_ in np.linspace(0,1,6)]);a.on("hide",("#b9a88e","#93826c")[i%2]).pc.grid(P);a.on("gear").rope((x,y-.05,zf+.10),(x,y-.17,zf+.10),.006)
    a.awning((X+.03,y+h*.98,-.9),(X+.03,y+h*.98,.15),(X+.95,y+.75,.20),(X+.95,y+.70,-.95),.10,"cloth",("#c9b48e","#8fa9ad","#b98a6a")[v],fur=0);[a.on("timber","#a58a6c").pole((X+.98,-.4,z),(X+.95,y+.78,z),.038,.032,n=6) for z in (-.95,.20)];a.on("gear")
def stilt_hall(a):
    stilt(a,0,True);y=1.70
    # a smaller cabin of an old boat hull riding on the back
    b=Camp("t",77);stilt(b,2);a.merge(b,(-2.75,.55,-.75),-.45,.72)
    for s_ in (.28,-.28):a.rope((-2.05,y+.95,.6+s_),(-2.6,y+1.0,.15+s_),.014,.05)
    ap=V(.1,5.35,-.3);a.on("timber","#8f755a").trunk(ap-UP*1.6,ap+UP*.8,.06,.045,n=8);t=np.linspace(0,1,9)[:,None];q=np.linspace(-1,1,5)[None];a.on("cloth","#8f4632").sheet(ap+UP*.60+np.stack([1.05*t+0*q,.32*q*(1-t*.75)-.12*t+.05*np.sin(t*7),.12*np.sin(t*6)+0*q],-1));a.on("gear");horned(a,(.1,3.62,1.42),.34,(0,-.1,1),1.2);lantern(a,(1.75,3.1,1.2),1.2,.2)
def goblin_food(a):
    """Larder: shelves of jars, mushrooms on strings, a kettle on an iron stove."""
    for x in (-1.45,1.45):
        for z,h in ((-.85,1.95),(.80,1.62)):a.on("timber","#8f755a").trunk((x,-.35,z),(x*1.03,h,z),.065,.055,n=8)
    G=np.array([[V(x,2.02-.40*u_+.04*np.sin(x*4),-1.05+2.15*u_) for x in np.linspace(-1.75,1.75,13)] for u_ in np.linspace(0,1,8)]);a.on("bark","#d9d0bc").sheet(G,V=np.linspace(0,2.2,8)[:,None]*np.ones((8,13)));a.sheet(G-UP*.04,ao=.42);a.face(-2,UP);a.face(-1,(0,-1,0));a.on("gear");hoarding(a,(1.45,0,-.88),(-1.45,0,-.88),1.75,1.80,(0,0,-1))
    for y in (.55,1.02):scrap(a);a.plank((-1.35,y,-.62),(1.35,y+.02,-.62),.36,.035)
    a.on("gear")
    for i in range(11):x=-1.2+.24*i;y=(.57,1.05)[i%2];r_=a.r.uniform(.07,.11);h=a.r.uniform(.16,.26);a.on("daub",("#c98a5a","#a9917a","#d9c39a","#8c6a50")[a.r.integers(4)]).rod([(0,0),(0,r_*.7),(h*.4,r_),(h*.8,r_*.62),(h,r_*.72),(h,r_*.55)],0,12,axis=lambda P,x=x,y=y:V(x,y,-.62)+P[...,[0,2,1]]);a.on("gear")
    for i in range(5):
        x=-1.15+.55*i;a.rope((x,1.72,.35),(x+.03,.98,.36),.006)
        for k in range(4):a.on("cloth",("#b3573a","#c98a4a","#d9c9a4")[(i+k)%3]).ball((x+.01*k,1.60-.18*k,.35),.062,0,(1,.55,1),9)
        a.on("gear")
    a.rod([(0,.24),(.03,.26),(.42,.26),(.46,.28),(.50,.28),(.50,0)],METAL,16,axis=lambda P:V(-.92,.10,.28)+P[...,[0,2,1]]);[a.tub([(-.92+.2*np.cos(q),.14,.28+.2*np.sin(q)),(-.92+.24*np.cos(q),-.03,.28+.24*np.sin(q))],.022,METAL,6) for q in (.5,2.6,4.7)];a.on("glow","#ff8a3a");a.sheet([[(-1.02,.42,.545),(-.82,.42,.545)],[(-1.02,.26,.545),(-.82,.26,.545)]]);a.face(-1,(0,0,1));a.on("gear");a.pot((-.92,.60,.28),.21,.26,feet=False);pipe(a,(-1.10,.55,.10),1.75,.06,.0)
    junk(a,(.95,0,.15),("barrel","sack","sack","keg"),.32);lantern(a,(1.05,1.55,.72))
def goblin_materials(a):
    """A stolen cart that never left again: loot under a patched cover."""
    y=.72
    for x in (-.95,.95):
        for z in (-.62,.62):a.wheel((x,.46,z*1.18),.46,(0,.03*np.sign(x),1),8) if not (x>0 and z>0) else a.wheel((1.55,.42,.95),.44,(.4,.35,1),8)
    a.barrel((.95,0,.60),.20,.52);a.on("timber","#8f755a").plank((-1.55,y-.08,-.42),(1.45,y-.08,-.42),.09,.10);a.plank((-1.55,y-.08,.42),(1.45,y-.08,.42),.09,.10);deck(a,-.62,.62,-1.45,1.35,y) if False else None
    for i in range(6):scrap(a);a.plank((-1.45,y,-.53+.21*i),(1.35,y,-.53+.21*i),.20,.04)
    a.on("gear");hoarding(a,(-1.45,y,.62),(1.35,y,.62),.42,.46,(0,.05,1),foot=0.);hoarding(a,(1.35,y,-.62),(-1.45,y,-.62),.42,.46,(0,.05,-1),foot=0.);hoarding(a,(-1.45,y,-.62),(-1.45,y,.62),.42,.42,(-1,0,0),foot=0.)
    for x in (-1.25,0,1.15):t=np.linspace(0,np.pi,15);a.on("timber","#a58a6c").tub(np.stack([x+0*t,y+.42+.95*np.sin(t),.64*np.cos(t)],-1),.026,WOOD,6)
    t=np.linspace(0,np.pi,15);x=np.linspace(-1.45,.55,13);G=np.stack([np.stack([x,0*x+y+.42+1.0*np.sin(q)-.05*np.sin((x+1.25)*2.5)**2,.69*np.cos(q)+.02*np.sin(x*9)],-1) for q in t]);a.on("cloth","#c6b48e").sheet(G,ao=.95);a.on("cloth","#8fa9ad").sheet(np.stack([np.stack([x[3:7],0*x[3:7]+y+.42+1.02*np.sin(q),0*x[3:7]+.71*np.cos(q)],-1) for q in t[3:7]]));a.on("cloth","#b3705a").sheet(np.stack([np.stack([x[8:12],0*x[8:12]+y+.42+1.02*np.sin(q),0*x[8:12]+.71*np.cos(q)],-1) for q in t[8:12]]));a.on("gear")
    [a.sack((q,y+.03,z),.20,.44,c_) for q,z,c_ in ((1.05,-.25,"#bda47a"),(.72,.22,"#9c8a68"))];a.crate((-.1,y+.02,.0),(.5,.36,.44),.2);a.target((.75,y+.62,-.55),(.2,.5,1),.30,"#8fa9ad");a.tub([(1.2,y+.1,.40),(1.55,y+1.35,.35)],.02,WOOD,6);a.rod([(0,.06),(.05,.10),(.06,.02),(.22,.02),(.23,.07),(.34,.10),(.34,.085),(.25,0)],METAL,12,axis=lambda P:V(.42,y+.03,-.30)+P[...,[0,2,1]])
    a.on("timber","#8f755a").pole((1.40,y-.12,-.25),(2.05,.12,-.35),.045,.04,n=7);a.pole((1.40,y-.12,.25),(2.05,.10,.30),.045,.04,n=7);a.on("gear");junk(a,(-1.45,0,1.0),("crate","helm","sack","pot"),.35);lantern(a,(1.18,y+1.32,.0))
def goblin_craft(a):
    """The tinkerer's bench: a treadle wheel, gears, traps, half of a human helmet."""
    for x in (-1.5,1.5):
        for z,h in ((-.95,2.05),(.80,1.72)):a.on("timber","#8f755a").trunk((x,-.35,z),(x*1.02,h,z),.068,.055,n=8)
    a.awning((-1.7,2.10,-1.15),(1.7,2.10,-1.15),(1.7,1.70,1.05),(-1.7,1.70,1.05),.13,"cloth","#bfae8a");a.awning((-.7,2.09,-.7),(.5,2.09,-.7),(.45,1.86,.35),(-.75,1.86,.35),.07,"cloth","#8fa9ad",tie=False);hoarding(a,(1.5,0,-1.0),(-1.5,0,-1.0),1.70,1.80,(0,0,-1))
    for z in (-.62,-.36):scrap(a);a.plank((-1.35,.66,z),(.65,.68,z),.25,.05)
    for x in (-1.2,.5):
        for z in (-.70,-.28):a.on("timber","#8f755a").pole((x,-.05,z),(x,.66,z),.045,.04,n=6)
    a.on("gear")
    def gear_(c,r,ax,n=12):
        c=np.array(c,float);d=nrm(np.array(ax,float));u=nrm(np.cross(d,[.1,1,.05]));w=np.cross(d,u);k=n*4;t=np.arange(k+1)/k*TAU;R=r*np.where((np.arange(k+1)//2)%2,1.,.82);O=c+u*(np.cos(t)*R)[:,None]+w*(np.sin(t)*R)[:,None];h=r*.12;a.pc.grid(np.stack([c+0*O-d*h,O-d*h,O+d*h,c+0*O+d*h]),code=METAL);a.tub([c-d*r*.35,c+d*r*.35],r*.16,METAL,8)
    gear_((-.75,1.35,-.86),.26,(0,0,1));gear_((-.38,1.50,-.86),.16,(0,0,1),9);gear_((-.95,.74,-.40),.12,(0,1,.1),9);gear_((.15,.74,-.52),.09,(0,1,0),8);gear_((-1.05,1.66,-.86),.13,(0,0,1),9)
    a.wheel((1.05,.48,.0),.34,(0,0,1),7);a.stone((1.05,.48,.12),.25,(1,1,.25),13,8,14);[a.on("timber","#8f755a").pole((1.05+s_*.34,-.1,.06),(1.05+s_*.05,.55,.06),.032,.03,n=6) for s_ in (1,-1)];a.on("gear")
    for s_ in (1,-1):t=np.linspace(0,np.pi,9);a.tub(np.stack([-.35+.20*np.cos(t),.715+.0*t,-.42+s_*.17*np.sin(t)],-1),.012,METAL,5);[tusk(a,(-.35+.20*np.cos(q),.72,-.42+s_*.17*np.sin(q)),(0,1,-s_*.3),.07,.011,.0,(0,0,1),METAL) for q in t[1:-1]]
    a.rod([(0,.135),(.03,.137),(.10,.125),(.17,.075),(.19,0)],METAL,16,axis=lambda P:V(-.68,.70,-.55)+P[...,[0,2,1]]);[a.tub([(x,1.50,-.88),(x+.02,1.15,-.86)],.013,WOOD,5) or a.ball((x+.02,1.14,-.86),.035,METAL,(1,.8,.6),8) for x in (.25,.42,.60,.80)]
    junk(a,(-1.05,0,.35),("crate","keg","wheel"),.30);lantern(a,(-.1,1.72,-.30),1.0,.12);a.sack((.55,0,.45),.17,.36)
def goblin_water(a):
    """A tapped barrel on a rickety stand, buckets, a gutter of bark."""
    for x in (-.38,.38):
        for z in (-.34,.34):a.on("timber","#8f755a").pole((x*1.35,-.2,z*1.35),(x,.78,z),.040,.035,n=7)
    a.on("gear");[(scrap(a),a.plank((-.52,.80,-.40+.20*i),(.52,.80,-.40+.20*i),.19,.04)) for i in range(5)];a.on("gear");a.barrel((0,.83,0),.36,.82,open_=True,tint="#b8936a");th=ring(18);a.on("cloth","#5d7480").sheet(np.array([[V(q*np.cos(t),1.50,q*np.sin(t)) for t in th] for q in (.30,.15,0)]));a.face(-1,UP);a.on("gear");a.tub([(0,.98,.32),(0,.98,.50),(0,.93,.52)],.026,METAL,8);a.tub([(-.05,1.03,.44),(.05,1.03,.44)],.010,METAL,5)
    for x,z in ((.02,.62),(.52,.55),(-.50,.60)):f=lambda P,x=x,z=z:V(x,.0,z)+P[...,[0,2,1]];a.on("timber","#c9a77c").rod([(0,0),(0,.105),(.26,.135),(.26,.115),(.08,.10),(.08,0)],0,14,axis=f);a.on("gear");[a.rod([(y,r_),(y,r_+.008),(y+.025,r_+.010),(y+.025,r_)],METAL,14,axis=f) for y,r_ in ((.05,.110),(.20,.127))];t=np.linspace(0,np.pi,9);a.tub(np.stack([x+.125*np.cos(t),.25+.12*np.sin(t),0*t+z],-1),.008,CORD,5)
    [mushroom(a,q,r_) for q,r_ in (((-.62,0,-.30),.10),((-.74,0,-.16),.07),((.66,0,-.25),.09))]
def goblin_fire(a):
    for i in range(10):q=i/10*TAU;a.stone((.80*np.cos(q),.07,.80*np.sin(q)),a.r.uniform(.15,.22),(1,.8,1),9)
    for i in range(6):q=i/6*TAU;a.on("timber","#2c2420").trunk((.58*np.cos(q),.07,.58*np.sin(q)),(.08*np.cos(q+.5),.22,.08*np.sin(q+.5)),.055,.045,n=8,cut="#1c1714")
    th=ring(18);G=np.array([[V(r_*np.cos(q),.04+.04*(1-r_/.7)+.015*np.sin(q*5+r_*9),r_*np.sin(q)) for q in th] for r_ in (.72,.45,.2,0.)]);a.on("mudplaster","#2e2824").sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP)
    for s_ in (1,-1):a.on("timber","#8f755a").pole((s_*1.02,-.25,.0),(s_*.98,1.42,0),.045,.036,n=7);a.pole((s_*.98,1.22,0),(s_*1.16,1.52,.03),.028,.02,n=6);a.pole((s_*.98,1.22,0),(s_*.82,1.50,-.03),.028,.02,n=6)
    a.pole((-1.30,1.40,0),(1.30,1.42,0),.030,.027,n=7);a.on("gear");a.rope((-.05,1.41,0),(-.05,1.12,0),.008);a.pot((-.05,.62,0),.30,.36,feet=False);[a.rope((x,1.40,0),(x,1.22,0),.006) for x in (.42,.62)];[(a.on("hide",c_),a.ball((x,1.10,0),.075,0,(.7,1.6,.7),9),a.on("gear"),a.tub([(x,1.00,0),(x+.02,.86,.01)],.006,LEATHER,4)) for x,c_ in ((.42,"#8c5a40"),(.62,"#6d4634"))]
def goblin_seat(a):
    a.on("timber","#a58a6c").trunk((-.435,.11,0),(.435,.11,0),.127,.122,n=20,ridge=.05);a.on("gear")
    for x in (-.28,.28):a.stone((x,.0,.12),.06,(1.2,.7,1));a.stone((x,.0,-.12),.06,(1.2,.7,1))
def goblin_wood(a):
    for row in range(3):
        for i in range(5-row):z=(i-(4-row)*.5)*.24;y=.12+row*.20;a.on(*(("timber","#a58a6c") if (i+row)%3 else ("paletimber","#c9a77e"))).trunk((-.62+a.r.uniform(-.12,.12),y,z),(.62+a.r.uniform(-.12,.12),y,z+a.r.uniform(-.03,.03)),.115,.10,n=12,ridge=.09)
    for x in (-.45,.45):
        for z in (-.68,.68):a.on("timber","#8f755a").pole((x,-.25,z),(x,.72,z*1.05),.030,.025,n=6)
    a.on("timber","#8f755a").plank((-.8,.70,-.45),(.75,.72,-.38),.22,.03,(0,1,-.2));a.on("gear")
def goblin_block(a):
    a.on("timber","#8c7258").trunk((0,-.05,0),(0,.42,0),.23,.22,n=18,ridge=.06);a.on("timber","#b99a74").pole((.01,.44,-.02),(.28,.86,.20),.015,.014,n=6);d=nrm(V(.27,.42,.22));s=nrm(np.cross(d,V(-.6,0,.7)));a.on("gear").pc.grid(np.array([[V(.02,.48,-.02)+V(-.07,-.09,-.05)*q+d*(k*(.035+.035*q))+s*(z*.015*(1-q)) for k,z in ((-1,0),(0,1),(1,0),(0,-1),(-1,0))] for q in np.linspace(0,1,6)]),code=METAL)
def goblin_post(a):
    """A crooked lamp post with a warning board."""
    a.on("timber","#8f755a").trunk((0,-.4,0),(.10,1.95,0),.055,.040,n=8);a.pole((.09,1.85,0),(.55,2.02,.02),.026,.02,n=6);a.on("gear");lantern(a,(.52,1.88,.02),1.1,.10);scrap(a);a.plank((-.32,1.22,.06),(.40,1.32,.06),.22,.028,(0,0,1));a.on("gear");nails(a,[(-.02,1.27,.08),(.10,1.29,.08)],(0,0,1),.012);horned(a,(.09,2.02,.03),.17,(0,-.1,1),1.0);a.on("cloth","#b3573a").sheet([[(-.22,1.33,.078),(-.16,1.33,.078)],[(-.05,1.18,.078),(.01,1.18,.078)]]);a.sheet([[(-.05,1.34,.078),(.01,1.34,.078)],[(-.22,1.17,.078),(-.16,1.17,.078)]]);a.on("gear");[mushroom(a,(.16*np.cos(q),0,.16*np.sin(q)),.06) for q in (.3,1.4,3.)]
def goblin_trap(a):
    """Sharpened stakes and a sprung jaw under leaves."""
    for i in range(6):x=-.42+.17*i;a.on("timber","#a58a6c").trunk((x,-.3,.05*(i%2)),(x+a.r.uniform(-.05,.05),.42+.08*(i%3),.28+.05*(i%2)),.030,.026,n=7,point=.13)
    a.on("gear");t=np.linspace(0,TAU,25);a.tub(np.stack([.05+.24*np.cos(t),.05+0*t,-.32+.20*np.sin(t)],-1),.012,METAL,6);[tusk(a,(.05+.24*np.cos(q),.05,-.32+.20*np.sin(q)),(0,1,0),.09,.012,.0,(0,0,1),METAL) for q in np.arange(12)/12*TAU];a.tub([(.05,.05,-.52),(.05,.05,-.12)],.016,METAL,6);a.rope((.05,.05,-.10),(-.42,.12,.10),.008)
def goblin_loot(a):
    """The heap that is sorted and counted: sacks and crates."""
    for i in range(5):a.sack((np.sin(i*2.46)*.59,0,np.cos(i*2.46)*.38),.21,.47,("#bda47a","#8c6a4a","#c9b48e","#9c8a68","#a88f6a")[i],a.r.uniform(-.1,.1),"cloth" if i%2==0 else "hide")
    a.crate((.9,0,-.6),(.6,.45,.5),0.,"#c9a77e");a.crate((-.7,0,-.6),(.6,.45,.5),.6,"#b8936a");a.target((.95,.72,-.42),(.2,.5,1),.27,"#8fa9ad");a.rod([(0,.05),(.015,.085),(.03,.02),(.16,.02),(.17,.05),(.24,.075),(.24,.062),(.18,0)],METAL,12,axis=lambda P:V(-.62,.47,-.55)+P[...,[0,2,1]])
def goblin_junk(a):
    """A scrap heap."""
    P=mound(a,(0,-.05,0),(1.05,.50,.85),90,tint="#a89a74")
    a.wheel((-.45,.55,.1),.52,(.5,.6,.7),8);a.barrel((.42,.30,.25),.24,.6,way=(1,.35,.3),tint="#a58a6c");a.crate((.05,.38,-.35),(.52,.36,.4),.5,"#a58a6c");a.target((.25,.62,.42),(.1,.6,1),.34,"#b3705a");a.target((-.65,.42,.55),(-.4,.7,1),.28,"#8fa9ad");[a.on("timber","#8c7258").plank((x,.25,z),(x+.8*np.cos(q),.75,z+.8*np.sin(q)),.13,.03,(0,1,.3)) for x,z,q in ((-.5,-.4,.4),(.3,-.1,2.),(.0,.3,4.))];a.on("gear");a.rod([(0,.135),(.03,.137),(.10,.125),(.17,.075),(.19,0)],METAL,16,axis=lambda P:V(.0,.52,.45)+P[...,[0,2,1]]);a.pot((-.15,.50,-.05),.20,.25,soup=None);a.tub([(.5,.45,-.3),(1.05,1.25,-.55)],.018,WOOD,6);a.tub([(.62,.4,-.1),(.75,1.45,.05)],.016,METAL,6);[mushroom(a,q,r_) for q,r_ in (((-.95,.0,.35),.12),((.92,0,.45),.10),((.98,0,.30),.07))]
def goblin_tower(a):
    """A crow's nest lashed together from ladders, half a boat and a parasol of hide."""
    H=3.35;L=[]
    for i,q in enumerate((.6,2.7,4.8)):a.on("timber",("#8f755a","#a58a6c","#8c7258")[i]).trunk((1.05*np.cos(q),-.5,1.05*np.sin(q)),(.42*np.cos(q),H+.9,.42*np.sin(q)),.085,.06,n=9)
    for y in (.9,1.9,2.8):r_=np.interp(y,[-.5,H+.9],[1.05,.42]);a.on("gear");[(a.on("timber","#a58a6c"),a.pole((r_*np.cos(q),y,r_*np.sin(q)),(r_*np.cos(q+2.1),y+.12,r_*np.sin(q+2.1)),.036,.03,n=6),a.on("gear"),a.bind((r_*np.cos(q),y,r_*np.sin(q)),UP,.085,2,.012)) for q in (.6,2.7,4.8)]
    a.barrel((0,H-.05,0),.62,.86,open_=True,tint="#b8936a",n=22);top=V(.1,H+2.15,0);a.on("timber","#a58a6c").pole((.05,H,0),top,.035,.028,n=6);th=ring(9);R_=np.stack([top[0]+1.05*np.cos(th),0*th+top[1]-.42+.05*np.cos(th*4.5),top[2]+1.05*np.sin(th)],-1);a.on("cloth","#96503c").sheet(np.stack([top+(R_-top)*q+UP*.10*np.sin(q*np.pi) for q in np.linspace(.01,1,6)]));a.on("gear");a.tufts(R_,.10,60,(0,-1,0),None,CORD,.010,.3);[a.rope(top-UP*.25,R_[i]+UP*.02,.007) for i in range(0,9,2)]
    a.ladder((.15,-.1,1.55),(.05,H+.45,.62),.42,11,.030,"#b99a74");lantern(a,(.72,H+.95,.25),1.1);f=lambda P:V(-.55,H+1.05,.30)+P[...,[0,2,1]];a.rod([(-.02,.03),(.02,.10),(.12,.075),(.16,.03),(.18,0)],METAL,14,axis=f);a.rope((-.55,H+1.25,.30),(-.25,H+1.75,.12),.008)
def goblin_fence(a,v=0):
    """Two and a half metres of fence from whatever can stand."""
    x=-1.25
    while x<1.22:
        w=a.r.uniform(.10,.24);h=a.r.uniform(.75,1.35);scrap(a);l=a.r.normal(0,.05);a.plank((x+w/2,-.35,a.r.uniform(-.02,.02)),(x+w/2+l,h,a.r.uniform(-.03,.05)),w,.030,(0,0,1));x+=w+a.r.uniform(.01,.10)
    for y in (.35,.82):scrap(a);a.plank((-1.32,y,-.04),(1.32,y+a.r.uniform(-.1,.1),-.04),.10,.03,(0,0,1))
    a.on("gear")
    if v==0:a.wheel((.35,.50,.10),.46,(.08,.1,1),8);a.target((-.62,.72,.06),(0,.05,1),.28,"#8fa9ad")
    if v==1:horned(a,(-.55,1.30,.05),.20,(0,-.1,1),1.);a.target((.55,.62,.06),(0,.05,1),.30,"#b3705a");lantern(a,(1.1,1.12,.10),1.,.08)
def goblin_line(a):
    """Washing and patched sails between two poles."""
    for x in (-1.45,1.45):a.on("timber","#a58a6c").pole((x,-.35,0),(x*1.05,1.75,0),.042,.032,n=7)
    a.on("gear").rope((-1.5,1.68,0),(1.5,1.68,0),.009,.16)
    for i,(x,w,l,c_) in enumerate(((-1.05,.34,.62,"#8fa9ad"),(-.55,.26,.44,"#c9a45c"),(-.05,.42,.72,"#b3705a"),(.50,.28,.50,"#d9c9a4"),(.98,.36,.60,"#a9b083"))):y=1.68-4*.16*((x/3+.5)*(.5-x/3))-.01;G=np.array([[V(x+w*(u_-.5)*(1+.1*q),y-l*q-.02*np.sin(u_*9)*q,.05*np.sin(u_*6+q*3+i)*q) for u_ in np.linspace(0,1,8)] for q in np.linspace(0,1,8)]);G[-1,:,1]+=.05*a.r.random(8);a.on("cloth",c_).sheet(G);a.on("gear")
def goblin_shrooms(a):
    for i in range(9):q=i*2.4;d=.10+.07*i;mushroom(a,(d*np.cos(q),0,d*np.sin(q)),(.24,.17,.13,.20,.09,.12,.15,.08,.10)[i],("#b3573a","#c98a4a","#b3573a","#a88f6a")[i%4])
LIST={"goblin_tub":lambda a:tub(a,.66,("#6f8a8c","#c9a45c")),"goblin_quern":lambda a:quern(a,.66),"goblin_burrow_1":lambda a:burrow(a,0),"goblin_burrow_2":lambda a:burrow(a,1),"goblin_burrow_3":lambda a:burrow(a,2),"goblin_hall_burrow":burrow_hall,
 "goblin_stilt_1":lambda a:stilt(a,0),"goblin_stilt_2":lambda a:stilt(a,1),"goblin_stilt_3":lambda a:stilt(a,2),"goblin_hall_stilt":stilt_hall,
 "goblin_food":goblin_food,"goblin_materials":goblin_materials,"goblin_craft":goblin_craft,"goblin_water":goblin_water,"goblin_fire":goblin_fire,"goblin_seat":goblin_seat,"goblin_wood":goblin_wood,"goblin_block":goblin_block,"goblin_post":goblin_post,"goblin_trap":goblin_trap,"goblin_loot":goblin_loot,"goblin_junk":goblin_junk,"goblin_tower":goblin_tower,"goblin_fence_1":lambda a:goblin_fence(a,0),"goblin_fence_2":lambda a:goblin_fence(a,1),"goblin_line":goblin_line,"goblin_shrooms":goblin_shrooms,"goblin_kettle":lambda a:kettle(a,.72,"#5f7a35")}
