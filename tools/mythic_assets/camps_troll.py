"""Dens of the trolls: heaved boulders, a fallen giant of a tree, and the leavings of large meals."""
from campkit import *
from camps_orc import horned
BARK=("#8a745c","#7d6a55","#96836c")
def root(a,c,r,tint="#7d6a55",n=10):
    """A root or bare branch along the points c."""
    c=np.array(c,float);k=np.linspace(0,1,len(c));t=np.linspace(0,1,max(9,len(c)*4));p=np.stack([np.interp(t,k,c[:,i]) for i in range(3)],-1);p=gf(np.concatenate([2*p[:1]-p[4:0:-1],p,2*p[-1:]-p[-2:-6:-1]]),(1.6,0))[4:-4];g=np.linspace(0,1,len(t));rr=r*(1-g**1.3*.88)*(1+.10*np.sin(g*17+a.r.uniform(0,6)));a.on("timber",tint).tub(p,rr,WOOD,n);a.on("gear");return p
def ribs(a,c,s,n=5,step=.55,yaw=0.):
    """The rib cage of something very large."""
    c=np.array(c,float);K=lambda x,y,z:c+turn(V(x,y,z)*s,yaw)
    for i in range(n):
        h=1+.10*np.sin(i*1.3);z=(i-(n-1)/2)*step
        for sx in (1,-1):t=np.linspace(0,1,15);q=np.stack([K(sx*(.10+1.15*np.sin(u_*2.55)**.9),(2.25-2.45*u_**1.25)*h+.1,z+.25*u_) for u_ in t]);a.tub(q,np.interp(t,[0,.2,.8,1],[.075,.095,.075,.03])*s,BONE,8);a.pc.parts[-1]["ao"]=np.linspace(1,.55,a.pc.parts[-1]["P"].shape[0])[:,None]*np.ones(a.pc.parts[-1]["P"].shape[1])
        a.ball(K(0,2.32*h,z),.17*s,BONE,(1.1,.8,.9),10);tusk(a,K(0,2.38*h,z),(0,1,-.4),.42*s,.055*s,.1,UP)
    a.tub([K(0,2.28*(1+.10*np.sin(u_*1.3)),(u_-(n-1)/2)*step) for u_ in np.linspace(-.7,n-.3,n+4)],.10*s,BONE,8)
def curtain(a,p,q,drop,share=.45,tint="#a58d76",fur=True):
    """A heavy patchwork hide hung from a beam and pushed aside."""
    p,q=np.array(p,float),np.array(q,float);x=np.linspace(0,1,17);y=np.linspace(0,1,17);o=nrm(np.cross(q-p,UP));G=p+(q-p)*(x[None,:,None]*share)-UP*(y[:,None]*drop)[...,None]+o*(.13*np.sin(x*20)[None]*(.4+.6*y[:,None])+.18*y[:,None]**2)[...,None];G[-1,:,1]+=.10*np.sin(x*9)+.05*np.sin(x*31);w=np.linalg.norm(q-p)*share*1.8;a.on("rawhide",tint).sheet(G,ao=np.clip(.78+.22*np.sin(x*20)[None]*np.ones((17,1)),.4,1),U=x[None]*w+0*y[:,None],V=y[:,None]*drop+0*x[None]);a.on("gear")
    if fur:a.tufts(G[-1],.24,50,(0,-1,0),None,TUFT,.022,.3)
    [a.bind(p+(q-p)*share*k,q-p,.16,2,.016) for k in np.linspace(.04,.96,5)]
def bedding(a,c,r,z=1.):
    a.floor(r,"hide","#4a3a2e",y=.05,c=(c[0],c[2]),z=z)
    for i in range(3):q=i*2.1+.4;a.rug((c[0]+r*.42*np.cos(q),.10,c[2]+r*.42*np.sin(q)),r*.45,r*.36,("rawhide","hide","rawhide")[i],("#8c7662","#6d5442","#a08a74")[i],y=.14)
def den_rock(a):
    """Boulders heaved into a cave, turf and a dead tree on top."""
    for c,s,k in (((-3.35,1.35,-2.5),(1.65,2.9,1.9),1),((3.30,1.45,-2.6),(1.75,3.1,2.0),2),((-4.65,.55,-1.2),(1.25,1.45,1.25),3),((4.75,.45,-1.35),(1.15,1.25,1.3),4),((-2.9,1.6,-5.0),(2.0,3.0,1.9),5),((3.0,1.5,-5.1),(2.0,2.9,1.9),6),((0,1.5,-6.4),(3.2,3.1,1.6),7),((.15,4.55,-3.35),(4.35,1.05,2.75),8),((-1.6,5.45,-4.1),(2.3,.85,1.7),9),((2.1,5.20,-4.6),(1.7,.75,1.4),10),((5.6,.2,-3.2),(1.0,.8,1.1),11),((-5.5,.25,-3.3),(1.2,.9,1.3),12)):a.lump(c,s,k,24,.18)
    a.lump((.35,5.05,-4.0),(3.85,.72,2.35),20,16,.10,"turf");a.on("gear")
    a.on("turf","#c9cf9e")
    for x,z,s,t in ((-4.3,-2.4,2.6,.0),(4.4,-2.7,2.5,.0)):pass
    a.on("gear");p=np.array([[x,4.62+.25*np.cos(x*.6)-.05*abs(x),-.95-.10*np.cos(x)] for x in np.linspace(-3.6,3.7,22)]);a.tufts(p,.55,150,(0,-.9,.15),(0,0,.7),CORD,.016,.35)
    # roots hang over the mouth, a dead tree stands on the capstone
    for x,l in ((-2.3,1.3),(-1.5,.8),(-.4,1.1),(.7,.7),(1.7,1.4),(2.5,1.0)):root(a,[(x,4.9,-1.6),(x+.1,4.55,-.75),(x+.05,4.2-l*.4,-.55),(x+.18*np.sin(x*5),4.1-l,-.60)],.075)
    t=root(a,[(1.2,4.7,-4.2),(1.05,6.4,-4.1),(1.35,7.9,-4.2),(1.1,9.2,-4.0)],.36,"#a8998a",14)
    for i,(y,d,l) in enumerate(((6.3,(-1,.8,.2),1.7),(6.9,(1,.7,.3),1.9),(7.6,(-.7,.9,-.5),1.3),(8.1,(.8,.8,.2),1.1),(7.2,(.1,.8,1),1.2))):b=t[np.argmin(abs(t[:,1]-y))];d=nrm(V(*d));e=b+d*l;root(a,[b,b+d*l*.45-UP*.05,e],.13,"#a8998a",8);root(a,[b+d*l*.5,b+d*l*.75+V(.2,.35,.1),b+d*l*.9+V(.35,.75,.1)],.05,"#a8998a",6);root(a,[b+d*l*.6,b+d*l*.8+V(-.25,.25,-.1),b+d*l*1.0+V(-.4,.6,-.1)],.045,"#a8998a",6)
    # beam, curtain, skull
    a.on("timber",BARK[0]).trunk((-2.55,3.42,-.95),(2.65,3.55,-.90),.24,.21,n=20);a.on("gear");curtain(a,(-2.25,3.40,-.80),(2.30,3.50,-.78),3.1,.42);a.horned((.75,3.55,-.55),.95,(.05,-.2,1),1.5)
    for x,l in ((1.55,.55),(1.85,.75),(2.15,.5)):a.rope((x,3.45,-.68),(x,3.45-l,-.66),.014);a.bone((x-.16,3.40-l,-.66),(x+.16,3.42-l,-.66),.045)
    bedding(a,(0,0,-3.2),2.3)
    # leaning trunks and a rib porch
    for p_,q_,r_ in (((-3.0,-.4,.35),(-2.2,4.1,-1.05),.20),((3.25,-.4,.30),(2.35,4.2,-1.05),.22),((4.2,-.4,.4),(3.3,3.2,-1.2),.15)):a.on("timber",BARK[1]).trunk(p_,q_,r_,r_*.82,n=16)
    a.on("gear")
    for i in range(16):q=np.pi*(i/15);a.stone((4.6*np.cos(q)*(1 if abs(np.cos(q))>.5 else 1.0),.05,-.2+1.0*np.sin(q)) if abs(np.cos(q))>.55 else (4.9*np.sign(np.cos(q)+.01),.05,-.5-.35*i),a.r.uniform(.18,.42),(1,.75,1),9,7,11)
def den_root(a):
    """The hollow under a storm-felled giant: its root plate is the gate."""
    a.on("timber",BARK[1]).trunk((0,2.05,-2.2),(.6,2.35,-10.2),1.72,1.32,ridge=.10,n=44,cut="#8a745c");a.on("gear")
    # root plate: earth and roots round a gap
    n=60;m=9;th=ring(n);r=np.random.default_rng(8);k=r.uniform(0,TAU,4);R=2.95+.30*np.sin(3*th+k[0])+.22*np.sin(5*th+k[1])+.12*np.sin(9*th+k[2]);q=np.linspace(1,0,m)[:,None];
    def plate(t,q_,s):RR=2.95+.30*np.sin(3*t+k[0])+.22*np.sin(5*t+k[1])+.12*np.sin(9*t+k[2]);return np.stack([RR*q_*np.cos(t),2.35+RR*q_*np.sin(t)*.97,-1.75+s*(.62*(1-q_**4)+.10*np.sin(7*t+q_*6))],-1)
    G=plate(th[None]+0*q,q+0*th[None],1.);gap=((np.abs(G[...,0]-.05)<1.05)&(G[...,1]<2.75));a.on("daub","#7a644e").sheet(G,ao=np.clip(.6+.3*q+.1*np.sin(th*11)[None],.35,1));p=a.pc.parts[-1];f=p["f"];g=gap.ravel();p["f"]=f[~g[f].any(1)];a.face(-1,(0,0,1));B=plate(th[None]+0*q,q+0*th[None],-1.1);a.sheet(B,ao=.6);a.face(-1,(0,0,-1));a.on("gear")
    for i in range(30):
        t=i/30*TAU+r.uniform(-.09,.09);sn=np.sin(t)
        if sn<-.35 and abs(np.cos(t))<.62:continue
        q0=r.uniform(.55,.80);c0=plate(np.array(t),np.array(q0),1.)-V(0,0,.30);c1=plate(np.array(t),np.array(.98),1.);d=nrm(V(np.cos(t),sn,0));side=V(-sn,np.cos(t),0)*r.choice((-1,1));l=r.uniform(.55,1.55)*(1.15 if sn>0 else .8);w_=r.uniform(.12,.25)
        P=[c0,(c0+c1)/2+V(0,0,.30),c1+V(0,0,.12),c1+d*l*.45+side*l*.10+V(0,0,r.uniform(-.1,.35)),c1+d*l*.80+side*l*.38+V(0,-.10,r.uniform(-.1,.5)),c1+d*l*.95+side*l*.80+V(0,-.30,r.uniform(0,.6))];root(a,P,w_,BARK[i%3],10)
        for _ in range(2):g=r.uniform(.35,.8);b=np.array(P[3])*(1-g)+np.array(P[4])*g;e=nrm(d*r.uniform(.2,.9)-side*r.uniform(.2,1.)+V(0,-.35,r.uniform(-.3,.6)));m_=l*r.uniform(.30,.55);root(a,[b,b+e*m_*.5+V(0,.05,0),b+e*m_+V(0,-.12,.05)],w_*.42,BARK[(i+1)%3],7)
    for i in range(9):t=r.uniform(.3,2.9);c0=plate(np.array(t),np.array(.75),1.);root(a,[c0+V(0,0,.1),c0+V(.1,-.35,.35),c0+V(r.uniform(-.2,.2),-.9,.30),c0+V(r.uniform(-.3,.3),-1.4,.35)],.05,BARK[1],6)
    # turf along the trunk, boulders wedged at its sides
    u=np.linspace(0,1,15);x=np.linspace(-1.15,1.15,15);T=np.stack([np.stack([.6*u_+0+(1.76-.40*u_)*np.sin(x),2.05+.30*u_+(1.79-.40*u_)*np.cos(x),0*x-2.35-7.4*u_],-1) for u_ in u]);T[...,1]+=.05*np.sin(T[...,0]*5)*np.cos(T[...,2]*3);a.on("turf","#cfd4a4").sheet(T,U=T[...,0],V=T[...,2]);a.face(-1,UP);a.on("gear");[a.tufts(T[:,j],.35,90,(0,-.8,0),(0,.0,.0),CORD,.014,.4) for j in (0,-1)]
    for c,s,kk in (((-2.6,.6,-2.9),(1.3,1.5,1.4),31),((2.7,.6,-3.1),(1.4,1.6,1.5),32),((-2.5,.5,-5.3),(1.5,1.3,1.6),33),((2.9,.5,-5.8),(1.4,1.2,1.5),34),((-2.3,.4,-8.0),(1.3,1.1,1.4),35),((3.0,.4,-8.4),(1.2,1.0,1.3),36),((3.9,.25,-1.2),(.9,.8,.9),37),((-3.9,.3,-1.0),(1.0,.9,1.0),38)):a.lump(c,s,kk,20,.18)
    a.on("timber",BARK[0]).trunk((-1.35,-.4,-.95),(-1.20,3.05,-1.0),.21,.18,n=16);a.trunk((1.45,-.4,-.95),(1.30,3.10,-1.0),.22,.19,n=16);a.trunk((-1.75,3.02,-.92),(1.85,3.12,-.92),.20,.18,n=16);a.on("gear");curtain(a,(-1.15,2.98,-.74),(1.25,3.05,-.74),2.75,.40);a.horned((0,3.32,-.62),.80,(0,-.2,1),1.6);bedding(a,(0,0,-2.6),1.65)
    b=[(-1.0,3.6,-5.2),(.9,3.8,-6.6),(.2,3.7,-8.3)]
    for i,c in enumerate(b):d=nrm(V(*((-.7,1,.2),(.8,1,-.1),(-.2,1,-.3))[i]));c=np.array(c);root(a,[c-d*.5,c+d*.9,c+d*2.1+V(.2,.2,.3)],.30,"#a8998a",12);root(a,[c+d*.9,c+d*1.5+V(.5,.2,.3),c+d*2.0+V(1.0,.6,.4)],.12,"#a8998a",8);root(a,[c+d*1.2,c+d*1.8+V(-.4,.3,-.3),c+d*2.3+V(-.9,.6,-.3)],.10,"#a8998a",8)
def troll_fire(a):
    for i in range(11):q=i/11*TAU+.1;a.stone((1.38*np.cos(q),.14,1.38*np.sin(q)),a.r.uniform(.30,.42),(1,.82,1),10,8,13)
    for i in range(5):q=i/5*TAU;a.on("timber","#2c2420").trunk((1.0*np.cos(q),.14,1.0*np.sin(q)),(.12*np.cos(q+.5),.42,.12*np.sin(q+.5)),.145,.12,n=11,cut="#1c1714")
    th=ring(20);G=np.array([[V(r_*np.cos(q),.06+.06*(1-r_/1.2)+.03*np.sin(q*5+r_*9),r_*np.sin(q)) for q in th] for r_ in (1.24,.8,.4,0.)]);a.on("mudplaster","#2e2824").sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP)
    # a whole ox on the spit
    for s_ in (1,-1):a.on("timber",BARK[0]).trunk((s_*1.95,-.5,0),(s_*1.85,2.05,0),.13,.105,n=12);a.pole((s_*1.86,1.72,0),(s_*2.15,2.30,.05),.07,.05,n=7);a.pole((s_*1.86,1.72,0),(s_*1.60,2.28,-.05),.07,.05,n=7)
    a.on("timber",BARK[1]).pole((-2.55,2.02,0),(2.55,2.05,0),.070,.062,n=9,bend=.004);a.on("gear");a.tub([(2.50,2.05,0),(2.55,1.55,.02),(2.85,1.52,.05)],.045,WOOD,7)
    u=np.linspace(0,1,13);rr=np.array([.03,.20,.33,.40,.41,.38,.37,.40,.43,.40,.30,.18,.05])*1.05;P=np.stack([np.stack([0*ring(18)-1.0+2.0*u_,2.0+.04*np.sin(u_*7)+r_*1.10*np.sin(ring(18)),r_*np.cos(ring(18))],-1) for u_,r_ in zip(u,rr)]);a.on("hide","#8a4a30").pc.grid(P,ao=np.clip(.80+.2*np.sin(u*23)[:,None]*np.ones((1,19)),.4,1))
    for x in (-.62,.66):
        for z in (.26,-.26):a.tub([(x,1.80,z),(x+.10*np.sign(x),1.42,z*1.25),(x-.02,1.10,z*1.15)],[.15,.10,.055],0,9);a.on("gear").bone((x-.02,1.14,z*1.15),(x+.02,.92,z*1.1),.045);a.on("hide","#8a4a30")
    a.on("gear")
def troll_seat(a):
    a.on("timber",BARK[0]).trunk((-.95,.32,0),(.95,.32,0),.42,.41,n=32,ridge=.055);a.on("gear");[a.stone((x,.04,z),.16,(1.2,.75,1),8) for x in (-.62,.62) for z in (-.42,.42)]
def troll_rocks(a):
    """Boulders and what is left of them."""
    for i in range(7):a.lump((np.sin(i*2.1)*1.05,.32+.34*(i%2),np.cos(i*1.7)*.85),(.62+.10*(i%3),.52,.66),50+i,13,.16)
    a.lump((0,.95,0),(.60,.48,.58),60,13,.16)
    for i in range(22):q=a.r.uniform(0,TAU);d=a.r.uniform(1.2,1.85);a.stone((d*np.cos(q),.03,d*np.sin(q)),a.r.uniform(.06,.17),(1,.7,1),7,5,7)
def troll_bones(a):
    for i in range(13):q=a.r.uniform(0,TAU);d=.95*np.sqrt(a.r.random());c=V(d*np.cos(q),.08+.24*(1-d/.95)*a.r.uniform(.4,1.6),d*np.sin(q));w=nrm(a.r.normal(0,1,3)*[1,.2,1]);l=a.r.uniform(.5,1.05);a.bone(c-w*l/2,c+w*l/2,a.r.uniform(.045,.075))
    a.horned((.10,.42,.25),.62,(.2,-.12,1),1.7);a.horned((-.60,.25,.35),.36,(-.5,-.1,1),1.3);a.horned((.55,.22,-.35),.40,(.8,-.1,.3),0)
def troll_pot(a):
    """A cauldron big enough for a sheep."""
    for q in (.5,2.6,4.7):a.lump((.72*np.cos(q),.18,.72*np.sin(q)),(.34,.34,.34),int(q*10),11,.15)
    a.pot((0,.42,0),.80,1.05,feet=False);[a.tub([(-.80*s_,1.30,0),(-.98*s_,1.22,0),(-.98*s_,1.02,0),(-.80*s_,.98,0)],.035,METAL,7) for s_ in (1,-1)];a.on("timber",BARK[2]).pole((.18,1.05,.12),(.95,2.35,.55),.05,.04,n=8);a.on("gear");a.bone((-.15,1.18,.25),(-.55,1.72,.40),.06);a.bone((.05,1.18,-.25),(.25,1.60,-.45),.05)
def troll_cairn(a):
    """Flat stones stacked by a patient hand, a skull on top."""
    y=-.1
    for i,r_ in enumerate((.72,.62,.66,.50,.54,.40,.42,.28)):h=.15+.05*(i%2);a.lump((a.r.uniform(-.06,.06),y+h,a.r.uniform(-.06,.06)),(r_,h,r_*.85),70+i,11,.12);y+=h*1.86
    a.horned((0,y+.16,.03),.42,(0,-.1,1),1.6)
    for q in (.4,2.2,4.1):a.on("timber",BARK[1]).pole((.55*np.cos(q),-.3,.55*np.sin(q)),(.75*np.cos(q),1.6,.75*np.sin(q)),.035,.025,n=6);a.on("gear");a.rope((.74*np.cos(q),1.5,.74*np.sin(q)),(.74*np.cos(q),1.0,.74*np.sin(q)),.010);a.bone((.74*np.cos(q)-.12,.95,.74*np.sin(q)),(.74*np.cos(q)+.12,.97,.74*np.sin(q)),.032)
def troll_trunks(a):
    """Whole trees pulled up and thrown on a heap."""
    for i,(y,z,l,r_) in enumerate(((.26,-.42,4.6,.27),(.24,.18,4.2,.25),(.22,.72,3.8,.22),(.68,-.10,4.4,.24),(.64,.45,3.6,.20),(1.06,.18,3.9,.21))):
        x=-l/2+a.r.uniform(-.2,.2);a.on("timber",BARK[i%3]).trunk((x,y,z),(x+l,y+a.r.uniform(-.03,.06),z+a.r.uniform(-.12,.12)),r_,r_*.62,n=16,ridge=.09)
        for k in range(6):q=k/6*TAU;root(a,[(x+.1,y,z),(x-.25,y+r_*1.3*np.sin(q),z+r_*1.3*np.cos(q)),(x-.55-.1*(k%2),y+r_*2.0*np.sin(q),z+r_*2.0*np.cos(q))],r_*.42,BARK[i%3],7)
    a.on("gear")
def troll_ribs(a):ribs(a,(0,0,0),1.35,6,.52);horned(a,(0,.75,2.35),1.05,(0,-.12,1),0)
def troll_clubs(a):
    """Clubs leaned against a fork, each a small tree."""
    for x in (-.8,.8):a.on("timber",BARK[0]).trunk((x,-.5,0),(x,1.45,0),.11,.09,n=11);a.pole((x,1.35,0),(x+.18,1.80,.05),.05,.035,n=6)
    a.pole((-1.05,1.42,.02),(1.05,1.45,.02),.075,.07,n=8)
    for i,x in enumerate((-.5,-.05,.45)):c=np.array([[x,.02,.75],[x+.03,.9,.38],[x+.05,1.75,.05],[x+.08,2.25,-.12]]);t=np.linspace(0,1,14);p=np.stack([np.interp(t,np.linspace(0,1,4),c[:,k]) for k in range(3)],-1);a.on("timber",BARK[i]).tub(p,np.interp(t,[0,.12,.35,1],[.17,.24,.15,.065])*(1+.08*np.sin(t*31)),WOOD,12);a.on("gear");[tusk(a,p[1+k%4]+V(.18*np.cos(k*2.4),0,.18*np.sin(k*2.4)),(np.cos(k*2.4),.1,np.sin(k*2.4)),.17,.035,.1,UP,(BONE,METAL)[i%2]) for k in range(8)]
LIST={"troll_den_rock":den_rock,"troll_den_root":den_root,"troll_fire":troll_fire,"troll_seat":troll_seat,"troll_rocks":troll_rocks,"troll_bones":troll_bones,"troll_pot":troll_pot,"troll_cairn":troll_cairn,"troll_trunks":troll_trunks,"troll_ribs":troll_ribs,"troll_clubs":troll_clubs}
