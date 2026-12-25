"""python3 tools/mythic_assets/gear.py <out dir> [names]: weapons, shields and staves of orcs, goblins and trolls.
Weapon space as in tools/heritage/attire/arms.py: +Z to the point, -Y the cutting side, origin in the grip. True size."""
import sys,os
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,os.path.join(HERE,"..","heritage","attire"))
from arms import *
def nrm(v):return v/np.linalg.norm(v)
def tusk(a,base,way,l,r,bow=.18,up=(0,0,1),code=BONE,n=8):
    """A horn, tusk or spike growing from base."""
    d=nrm(np.array(way,float));u=np.array(up,float);u=u-d*(u@d);u=nrm(u) if np.linalg.norm(u)>1e-6 else nrm(np.cross(d,[.3,.7,.2]));t=np.linspace(0,1,9)[:,None]
    p=np.array(base,float)+d*(t*l)+u*(bow*l*t**2);a.tub(p,r*np.clip(1-t[:,0]**1.5,.04,1),code,n)
def rock(a,c,r,s=(1,1,1),cuts=16,code=STONE,flat=.80,noise=.016):
    """A boulder with broken faces."""
    m,n=22,34;v=np.linspace(-PI/2,PI/2,m);h=np.arange(n+1)/n*TAU;P=np.stack([np.cos(v)[:,None]*np.cos(h),np.cos(v)[:,None]*np.sin(h),np.sin(v)[:,None]*np.ones(n+1)],-1)
    for _ in range(cuts):
        d=nrm(a.r.normal(0,1,3));o=a.r.uniform(flat-.08,flat+.13);k=np.maximum(0,P@d-o);P=P-k[...,None]*d
    g=1+a.r.normal(0,noise,P.shape[:2]);g[:,-1]=g[:,0];g[0]=g[0,0];g[-1]=g[-1,0];a.pc.grid(np.array(c)+P*g[...,None]*r*np.array(s),code=code)
def log(a,z0,z1,r0,r1,ridge=.09,bend=.02,n=30,code=WOOD,k=None):
    """A barked trunk: long ridges, knots, a slight bend."""
    m=max(16,int((z1-z0)/.035));z=np.linspace(z0,z1,m);u=(z-z0)/(z1-z0);r=np.interp(u,[0,1],[r0,r1]) if k is None else np.interp(u,*k);t=np.arange(n+1)/n*TAU;q=a.r.uniform(0,TAU,5);knots=[(a.r.uniform(.12,.9),a.r.uniform(0,TAU),a.r.uniform(.12,.30)) for _ in range(5)]
    g=1+ridge*(np.sin(t[None]*7+q[0]+1.3*np.sin(u[:,None]*5+q[1]))*.5+np.sin(t[None]*12+q[2]+1.1*np.sin(u[:,None]*9))*.35+np.sin(t[None]*3+q[3]+u[:,None]*3)*.6)
    for ku,kt,kh in knots:d=np.angle(np.exp(1j*(t-kt)));g=g+kh*np.exp(-((u[:,None]-ku)*(z1-z0)/(r0*1.0))**2*3-(d[None]/.42)**2)
    g[:,-1]=g[:,0];bx=bend*np.sin(u*PI*1.1+q[4]);by=bend*.7*np.sin(u*PI*1.7);P=np.stack([r[:,None]*g*np.cos(t)+bx[:,None],r[:,None]*g*np.sin(t)+by[:,None],np.broadcast_to(z[:,None],g.shape)],-1)
    P=np.concatenate([P[:1].mean(1,keepdims=True).repeat(n+1,1),P,P[-1:].mean(1,keepdims=True).repeat(n+1,1)]);a.pc.grid(P,U=np.broadcast_to(np.arange(n+1)/n*max(r0,r1)*TAU,P.shape[:2]),code=code,ao=np.concatenate([np.full((1,n+1),.7),np.clip(.62+2.2*(g-.86),.4,1),np.full((1,n+1),.7)]))
    return lambda q:np.array([np.interp(q,z,bx),np.interp(q,z,by),q])
def crook(a,z0,z1,r0,r1,bend=.012,code=WOOD,knob=.10,n=14):
    """A haft cut from a branch: not quite straight, with knots."""
    m=max(14,int((z1-z0)/.03));z=np.linspace(z0,z1,m);u=(z-z0)/(z1-z0);q=a.r.uniform(0,TAU,3);r=np.interp(u,[0,1],[r0,r1])*(1+.04*np.sin(z*31+q[0])+knob*np.exp(-((u-a.r.uniform(.2,.4))/.03)**2)+knob*np.exp(-((u-a.r.uniform(.55,.8))/.03)**2));f=np.minimum(1,abs(z)/.16)
    P=[(z0-.004,0,0)]+[(zz,rr,bend*np.sin(zz*4.1+q[1])*ff) for zz,rr,ff in zip(z,r,f)]+[(z1+.004,0,bend*np.sin(z1*4.1+q[1]))];a.rod(P,code,n,wob=.0015);return lambda s:bend*np.sin(s*4.1+q[1])*min(1,abs(s)/.16)
def lash(a,z0,z1,r,code=CORD,y=0.,w=.010,t=.006):a.wrap(z0,z1,r,code,w,t,True,y)
def along(a,k0,path):
    """Bindings follow the bend of the haft they sit on."""
    for p in a.pc.parts[k0:]:q=np.array([path(z) for z in p["P"][...,2].ravel()]).reshape(p["P"].shape);p["P"]=p["P"]+q*[1,1,0]
def limbwrap(a,half,bend,recurve,reflex,y0,y1,r,code,w):
    """Binding on a bow limb, at the limb's own depth."""
    k0=len(a.pc.parts);ywrap(a,y0,y1,r,code,w);u=abs(y0+y1)/2/half;z=-bend*u**2+recurve*max(0,(u-.72)/.28)**2+reflex*np.exp(-(u/.16)**2)
    for p in a.pc.parts[k0:]:p["P"]=p["P"]+[0,0,z]
def skull(a,c,s,look=(0,-1,0),up=(0,0,1),horns=0.,beak=False):
    """A beast's skull; look = muzzle."""
    f=nrm(np.array(look,float));u=np.array(up,float);u=nrm(u-f*(u@f));x=np.cross(u,f);M=np.stack([x,u,f],-1);c=np.array(c,float);k0=len(a.pc.parts)
    a.ball((0,0,0),s*.50,BONE,(.86,.80,.98),18);a.ball((0,-.10*s,.62*s),s*.27,BONE,(.88,.66,1.45),14);a.ball((0,.10*s,.34*s),s*.30,BONE,(1.05,.62,1.1),14);a.ball((0,-.36*s,.42*s),s*.20,BONE,(1.2,.34,2.3),12)
    for q in (1,-1):
        a.ball((q*.25*s,.07*s,.36*s),s*.155,LEATHER,(1,1,1),12);a.ball((q*.31*s,-.10*s,.25*s),s*.13,BONE,(.6,.5,1.7),10);a.ball((q*.075*s,-.05*s,.98*s),s*.060,LEATHER,(1,1,1),8);tusk(a,(q*.155*s,-.20*s,.86*s),(q*.1,-1,.15),s*.30,s*.055,.2,(0,0,1))
        for i in range(4):tusk(a,(q*(.19+.02*i)*s,-.20*s,(.74-.12*i)*s),(0,-1,0),s*.12,s*.032,.0)
        if horns:tusk(a,(q*.34*s,.26*s,-.02*s),(q*1,.35,-.2),s*horns,s*.15,.42,(0,1,.35),n=10)
    for p in a.pc.parts[k0:]:p["P"]=p["P"]@M.T+c
def feather(a,at,way,l,w=.020,code=CLOTH,n=6):
    d=nrm(np.array(way,float));s=nrm(np.cross(d,[.2,.9,.4]));t=np.linspace(0,1,n);e=np.linspace(-1,1,5);wd=w*np.sin(np.clip(t*.92+.08,0,1)*PI)**.6;c=np.array(at,float)+d*(t[:,None]*l)+np.array([0,0,-1])*(t[:,None]**2*l*.18);G=c[:,None]+s*(e[None]*wd[:,None])[...,None]+np.cross(d,s)*(-(e[None]**2)*wd[:,None]*.35)[...,None]
    p=a.pc.grid(G,code=code);p["orient"]=False;a.tub([c[0],c[-2]],.0016,BONE,5)
def tassel(a,at,l=.16,n=26,code=FUR,r=.010):
    at=np.array(at,float);a.ball(at,r*1.1,LEATHER,(1,1,1.2),8)
    for _ in range(n):t=a.r.uniform(0,TAU);d=np.array([np.cos(t),np.sin(t),0])*a.r.uniform(.2,1);k=np.linspace(0,1,5)[:,None];a.tub(at+d*r*.6+k*[0,0,-l*a.r.uniform(.7,1.05)]+d*k*l*.16,[.0022,.0022,.0019,.0014,.0004],code,4)
def edgehead(a,spine,edge,back,th,code=METAL,notch=0.,m=26):
    """A broad blade given as (z,y) lines from the back to the edge."""
    s=np.linspace(0,1,m);L=[]
    for l in (back,spine,edge):l=np.array(l,float);q=np.r_[0,np.cumsum(np.linalg.norm(np.diff(l,axis=0),axis=1))];L.append(np.stack([np.interp(s*q[-1],q,l[:,k]) for k in (0,1)],-1))
    if notch:L[2][:,1]+=notch*np.clip(a.r.normal(0,1,m)-.6,0,2)
    a.head(L,th,code,m)
# ------------------------------------------------------------------ orcs (2.25 m; fists half as large again as a man's)
def orc_club(a):
    """Thigh bone set with boar tusks."""
    a.rod([(-.30,0),(-.29,.030),(-.265,.042),(-.24,.036),(-.20,.027),(.10,.025),(.42,.030),(.60,.044),(.70,.064),(.76,.070),(.82,.050),(.84,0)],BONE,18,wob=.004,rough=.02)
    for s in (1,-1):a.ball((0,s*.036,.79),.052,BONE,(1,.9,1),14)
    for i in range(7):t=i*2.4;z=.44+i*.050;r=np.interp(z,[.42,.6,.76],[.026,.040,.064]);tusk(a,(r*np.cos(t),r*np.sin(t),z),(np.cos(t),np.sin(t),.25),.105,.0125,.25)
    lash(a,.40,.47,.031);lash(a,.58,.66,.047);a.wrap(-.19,.13,.027,LEATHER,.020,.004);tassel(a,(.0,.03,-.25),.17)
def orc_axe_stone(a):
    y=crook(a,-.34,.98,.022,.025,.010);z=np.linspace(.60,.92,20);k0=len(a.pc.parts);edgehead(a,[(.68,-.02),(.75,-.03),(.84,-.02)],[(.585,-.235),(.66,-.300),(.76,-.322),(.87,-.300),(.955,-.225)],[(.70,.095),(.76,.115),(.83,.095)],[.034,.062,.004],STONE,.0,30)
    for p in a.pc.parts[k0:]:p["P"]=p["P"]+a.r.normal(0,.0016,p["P"].shape)
    a.ball((0,0,.765),.042,WOOD,(1,1,1.6),12);lash(a,.655,.725,.040,LEATHER);lash(a,.815,.885,.038,LEATHER)
    for s in (1,-1):a.tub([(s*.034,.04,.69),(s*.046,-.05,.765),(s*.034,.04,.85)],.0055,CORD,m=12,smooth_=1)
    a.wrap(-.22,.16,.0235,LEATHER,.020,.004);tassel(a,(0,.03,.62),.20,34);[feather(a,(0,.03,.62),(.3*k,.5,-1),.20,.022) for k in (-1,0,1)]
def orc_spear_stone(a):
    crook(a,-1.02,1.42,.022,.018,.010);leafpoint(a,1.38,1.84,.062,.026,[.25,.60,.92,1,.96,.80,.55,.28,.02],STONE,rough=.0022);lash(a,1.30,1.47,.0205);a.tuft(1.30,.019,.15,70);a.wrap(-.12,.20,.0225,LEATHER,.020,.004);[tusk(a,(.02*np.cos(t),.02*np.sin(t),1.27),(np.cos(t),np.sin(t),-1.2),.10,.009,.2) for t in (0,2.1,4.2)]
def orc_maul_stone(a):
    y=crook(a,-.40,1.02,.025,.028,.008);rock(a,(0,-.01,.90),.150,(.86,1.30,.92),18);lash(a,.70,.78,.034,LEATHER,.0,.014,.009)
    for q in (-.07,.0,.07):a.tub([(.0+q*.2,-.02+q,.76),(.135,-.01+q,.84),(.138,-.01+q,.96),(.0,-.0+q,1.055),(-.138,-.01+q,.96),(-.135,-.01+q,.84),(.0+q*.2,-.02+q,.76)],.0085,LEATHER,8,1.2,44)
    a.wrap(-.28,.18,.027,LEATHER,.022,.0045);tassel(a,(0,.035,.70),.18)
def orc_cleaver(a,iron=False):
    a.rod([(-.215,0),(-.21,.018),(-.195,.030),(-.175,.030),(-.16,.020)],BONE if not iron else METAL,16);a.rod([(-.17,.019),(-.05,.022),(.06,.020),(.10,.024)],WOOD,16,sq=1.2);a.wrap(-.16,.095,.0215,LEATHER,.017,.0035)
    edgehead(a,[(.10,.004),(.35,.006),(.62,.012),(.82,.016)],[(.10,-.030),(.22,-.062),(.42,-.098),(.62,-.130),(.77,-.140),(.86,-.085)],[(.10,.026),(.34,.036),(.62,.052),(.80,.062),(.90,.040)] if not iron else [(.10,.026),(.34,.038),(.56,.044),(.60,.100),(.64,.050),(.80,.062),(.95,.055)],[.012,.013,.0010],METAL,.010,34)
    a.rod([(.085,.022),(.088,.034),(.108,.034),(.112,.024)],METAL,16,sq=1.5);[a.ball((s*.0065,.012,z),.0095,METAL,(.6,1,1),10) for s in (1,-1) for z in (.16,.24)]
    if iron:[a.ball((0,.018+.010*k,.46+.16*k),.017,LEATHER,(.5,1,1),12) for k in (0,1)]
    tassel(a,(0,.02,-.215),.13,22)
def orc_axe_bronze(a):
    a.shaft(-.34,1.00,.023,.024);a.rod([(.70,.028),(.705,.034),(.72,.031),(.90,.031),(.915,.034),(.92,.028)],METAL,18);s=np.linspace(-1,1,21)
    for sg in (1,-1):a.head([np.stack([.81+.060*s,sg*(0*s-.020)],-1),np.stack([.81+.050*s,sg*(0*s-.085)],-1),np.stack([.81+.085*s,sg*(0*s-.150)],-1),np.stack([.81+.185*s,sg*(-.232+.062*s**2)],-1)],[.034,.018,.011,.0010],m=24)
    a.wrap(-.24,.20,.0238,LEATHER,.020,.004);[a.wrap(z,z+.05,.0245,CORD,.008,.004) for z in (.34,.56)];tassel(a,(0,.03,.66),.20,36);a.rod([(-.36,0),(-.355,.022),(-.335,.027),(-.32,.024)],METAL)
def orc_spear_bronze(a):
    a.shaft(-1.02,1.34,.022,.019);a.rod([(-1.20,0),(-1.19,.005),(-1.02,.025),(-.94,.025),(-.94,.020)],METAL);socket(a,1.24,1.52,.0245,.0135);leafpoint(a,1.46,1.92,.066,.021,[.30,.80,1,.96,.82,.62,.40,.20,.01],fuller=-.6);a.tuft(1.24,.021,.15,64);a.wrap(-.12,.20,.0225,LEATHER,.020,.004)
def orc_axe_iron(a):
    a.shaft(-.36,1.04,.023,.024);a.rod([(.70,.028),(.71,.034),(.92,.034),(.94,.026)],METAL,8);s=np.linspace(0,1,18)
    a.head([np.stack([.74+.14*s,0*s-.018],-1),np.stack([.725+.15*s,0*s-.085],-1),np.stack([.60+.33*s,-.170-.010*np.sin(s*PI)],-1),np.stack([.49+.52*s,-.238-.052*np.sin(s*PI)],-1)],[.040,.020,.012,.0010],m=26)
    a.head([[(.76,.018),(.88,.018)],[(.79,.08),(.86,.085)],[(.755,.170),(.775,.180)]],[.036,.022,.002],m=10);a.blade([(.94,.014,-.014,.022),(1.16,.0008,-.0008,.003)],fuller=-.7);[tusk(a,(s_*.030,-.0,z),(s_,0,.2),.050,.010,.1,code=METAL) for s_ in (1,-1) for z in (.765,.86)]
    a.wrap(-.26,.20,.0238,LEATHER,.020,.004);a.rod([(-.38,0),(-.375,.024),(-.35,.030),(-.33,.025)],METAL,8);tassel(a,(0,.03,.66),.20,36)
def orc_maul_iron(a):
    a.shaft(-.42,1.00,.026,.027);t=np.arange(17)/16*TAU;sq=lambda v:np.sign(v)*abs(v)**.42;P=[]
    for y,k in ((-.20,0),(-.20,.86),(-.185,1),(-.13,1),(-.12,.90),(.12,.90),(.13,1),(.185,1),(.20,.86),(.20,0)):P.append(np.stack([k*.092*sq(np.cos(t)),np.full(17,y),.88+k*.105*sq(np.sin(t))],-1))
    a.pc.grid(np.array(P),code=METAL)
    for y in (-.20,.20):[tusk(a,(x,y,.88+z),(0,np.sign(y),0),.075,.016,.0,code=METAL) for x,z in ((.045,.05),(-.045,.05),(.045,-.05),(-.045,-.05),(0,0))]
    a.wrap(-.30,.20,.0270,LEATHER,.022,.0045);a.rod([(.72,.028),(.73,.036),(.77,.036),(.78,.028)],METAL,16);a.rod([(-.45,0),(-.445,.026),(-.42,.034),(-.40,.028)],METAL,16);a.rivet([(s*.093,y,.88+z) for s in (1,-1) for y in (-.155,.155) for z in (-.06,.06)],None,.011)
def orc_glaive(a):
    a.shaft(-1.06,1.08,.022,.021);a.rod([(-1.20,0),(-1.19,.006),(-1.06,.025),(-.98,.025),(-.98,.020)],METAL);langets(a,.70,1.02,.022);a.rod([(.98,.024),(.985,.030),(1.12,.028),(1.14,.018)],METAL,14)
    edgehead(a,[(1.10,.002),(1.35,.006),(1.62,.028),(1.86,.075)],[(1.10,-.022),(1.24,-.070),(1.46,-.098),(1.70,-.060),(1.92,.052)],[(1.10,.022),(1.30,.030),(1.38,.090),(1.44,.040),(1.70,.062),(1.95,.110)],[.012,.013,.0010],METAL,.007,34);a.tuft(1.0,.024,.16,60);a.wrap(-.14,.22,.0222,LEATHER,.020,.004)
def orc_great_axe(a,code=METAL):
    """The chief's: two-handed, with trophies."""
    a.shaft(-.62,1.24,.025,.027);s=np.linspace(-1,1,25)
    if code==STONE:
        for sg in (1,-1):
            k0=len(a.pc.parts);a.head([np.stack([1.0+.080*s,sg*(0*s-.022)],-1),np.stack([1.0+.105*s,sg*(0*s-.13)],-1),np.stack([1.0+.205*s,sg*(-.265+.070*s**2)],-1)],[.070,.046,.003],STONE,28)
            for p in a.pc.parts[k0:]:p["P"]=p["P"]+a.r.normal(0,.0020,p["P"].shape)
        lash(a,.885,.955,.036,LEATHER,.0,.014,.009);lash(a,1.045,1.115,.036,LEATHER,.0,.014,.009)
    else:
        a.rod([(.87,.030),(.88,.040),(.90,.036),(1.10,.036),(1.12,.040),(1.13,.028)],METAL,18)
        for sg in (1,-1):a.head([np.stack([1.0+.078*s,sg*(0*s-.024)],-1),np.stack([1.0+.070*s,sg*(0*s-.10)],-1),np.stack([1.0+.130*s,sg*(0*s-.185)],-1),np.stack([1.0+.255*s,sg*(-.295+.085*s**2)],-1)],[.046,.022,.013,.0012],m=30)
        a.blade([(1.13,.016,-.016,.026),(1.40,.0008,-.0008,.003)],fuller=-.7)
    skull(a,(0,.0,1.30) if code==STONE else (.05,0,.80),.15,(0,-1,-.15) if code==STONE else (1,0,-.3),horns=.9 if code==STONE else 0.);a.wrap(-.50,.02,.0255,LEATHER,.022,.0045);a.wrap(.12,.42,.0262,LEATHER,.022,.0045)
    for q in (.0,2.1,4.2):tassel(a,(.034*np.cos(q),.034*np.sin(q),.80),.24,24)
    a.rod([(-.66,0),(-.65,.026),(-.62,.034),(-.59,.027)],METAL if code!=STONE else BONE,14)
def orc_great_axe_stone(a):orc_great_axe(a,STONE)
def orc_staff(a):
    """Shaman's staff: horned skull, feathers, teeth on cords."""
    crook(a,-1.02,1.10,.024,.028,.018,knob=.2)
    for q in (.0,1.9,3.9):tusk(a,(.02*np.cos(q),.02*np.sin(q),1.06),(np.cos(q)*.8,np.sin(q)*.8,1.),.26,.015,.30,(-np.cos(q),-np.sin(q),0),WOOD)
    skull(a,(0,.01,1.24),.21,(0,-1,-.12),horns=1.35);lash(a,.98,1.12,.030)
    for i,q in enumerate(np.linspace(0,TAU,8)[:-1]):feather(a,(.03*np.cos(q),.03*np.sin(q),1.02),(np.cos(q)*.55,np.sin(q)*.55,-1),.26,.026)
    for i in range(6):q=i*1.05;z=.86-.012*i;a.tub([(.026*np.cos(q),.026*np.sin(q),z),(.05*np.cos(q),.05*np.sin(q),z-.07),(.055*np.cos(q),.055*np.sin(q),z-.13)],.0025,CORD,5,1,8);tusk(a,(.055*np.cos(q),.055*np.sin(q),z-.12),(0,0,-1),.055,.009,.2,(1,0,0))
    a.wrap(-.14,.22,.0258,LEATHER,.022,.004);a.wrap(.70,.84,.027,CORD,.010,.005)
def orc_bow(a):limbs(a,.98,.24,.10,.0165,.0085,.0230,.0105,BONE,BONE,.03);limbwrap(a,.98,.24,.10,.03,-.085,.085,.0235,LEATHER,.016);[limbwrap(a,.98,.24,.10,.03,y,y+.05,.0215,CORD,.007) for y in (-.46,-.24,.19,.41)]
def orc_throw_stone(a):rock(a,(0,0,.03),.088,(1,.92,1.08),14)
def orc_knife(a):
    a.rod([(-.13,0),(-.125,.018),(-.105,.024),(-.08,.017),(.03,.017),(.045,.021)],BONE,14,sq=1.2);a.wrap(-.075,.03,.0178,LEATHER,.013);edgehead(a,[(.045,0),(.16,.002),(.30,.006)],[(.045,-.022),(.15,-.040),(.27,-.036),(.345,.004)],[(.045,.018),(.18,.022),(.35,.010)],[.009,.010,.0008],METAL,.004,20)
def slashes(a,z,s=1.):
    """The clan mark: three claw cuts."""
    for k in (-1,0,1):
        y=np.linspace(-.13,.13,13)*s;x=(k*.062+.022*np.cos(y/s*9))*s+.10*y;w=.0125*s*np.sqrt(np.clip(1-(y/(.132*s))**2,0,1));P=np.stack([np.stack([x+q*w,y+0*x,np.array([z(xx,yy) for xx,yy in zip(x,y)])+.003],-1) for q in (-1,-.4,.4,1)],1);p=a.pc.grid(P,code=CLOTH);p["orient"]=False
        if np.cross(P[2,0]-P[1,0],P[1,1]-P[1,0])[2]<0:p["f"]=p["f"][:,::-1]
def rim_tusks(a,out,z,n=9,l=.085,r=.012,code=BONE):
    for q in np.linspace(0,TAU,n+1)[:-1]:x,y=out(q);tusk(a,(x*.97,y*.97,z(x,y)-.004),(x,y,.12),l,r,.12,(0,0,1),code)
def orc_shield_hide(a):
    """Raw hide laced to a bent frame."""
    def out(t):r=1+.035*np.sin(3*t+.6)+.03*np.sin(5*t);return .42*r*np.cos(t),.56*r*np.sin(t)
    c=lambda x,y:.085*(1-(x/.46)**2)+.030*(1-(y/.60)**2);board(a,out,c,rimcode=WOOD,face=STONE,rimr=.017,thick=.012,rings=10,n=60);slashes(a,c,1.25)
    for q in np.linspace(0,TAU,27)[:-1]:
        x,y=out(q);x2,y2=out(q+.07);a.tub([(x*.92,y*.92,float(c(x*.92,y*.92))+.006),(x*1.045,y*1.045,float(c(x,y))+.012),(x2*1.03,y2*1.03,float(c(x2,y2))-.02),(x2*.93,y2*.93,float(c(x2*.93,y2*.93))+.004)],.0042,LEATHER,6,1,12)
    for s in (-1,1):skull(a,(0,s*.0+.40,float(c(0,.40))+.03),.10,(0,-.5,1),(0,1,.3)) if s>0 else None
def orc_shield_wood(a,metal=False):
    """Thick planks, studs and tusks round the rim."""
    def out(t):r=1+.010*np.sin(5*t+.4)+.006*np.sin(11*t);return .46*r*np.cos(t),.50*r*np.sin(t)
    c=lambda x,y:.040*(1-(x/.5)**2-(y/.55)**2);board(a,out,c,rimcode=METAL if metal else LEATHER,face=WOOD,rimr=.016,thick=.024,boss=(.095,.080) if metal else None,rings=9,n=60);slashes(a,lambda x,y:float(c(np.array(x),np.array(y)))+.004,1.15) if not metal else None
    for y in (-.22,.22):
        x=np.linspace(-.40,.40,21);G=np.stack([np.stack([x,y+q+0*x,.060*(1-(x/.5)**2-(y/.55)**2)+.014-abs(q)*.12],-1) for q in (-.030,-.024,0,.024,.030)],1);p=a.pc.grid(G,code=METAL if metal else LEATHER);p["orient"]=False
        if np.cross(G[2,0]-G[1,0],G[1,1]-G[1,0])[2]<0:p["f"]=p["f"][:,::-1]
        for q in np.linspace(-.36,.36,7):a.ball((q,y,.060*(1-(q/.5)**2-(y/.55)**2)+.018),.0145,METAL,(1,1,.7),10)
    rim_tusks(a,lambda q:out(np.array(q)),lambda x,y:.02,11,.095,.0135,METAL if metal else BONE)
    if metal:tusk(a,(0,0,.11),(0,0,1),.14,.028,.0,code=METAL)
def orc_shield_iron(a):orc_shield_wood(a,True)
def orc_horn(a):
    t=np.linspace(0,1,22);p=np.stack([0*t,-.06+.30*np.sin(t*1.9)*.8,-.05+.46*t],-1);a.tub(p,.011+.045*t**1.6,BONE,14);a.wrap(-.03,.06,.020,LEATHER,.014,.003,y=-.04);a.rod([(.0,.012),(.01,.014),(.02,.012)],METAL,axis=lambda P:P[...,[0,2,1]]*[1,1,1]+[0,-.07,-.05])
# ------------------------------------------------------------------ goblins (1.3 m): whatever could be found, tied on with cord
def goblin_dagger(a):a.rod([(-.075,0),(-.072,.011),(-.02,.0125),(.028,.012),(.032,0)],BONE,12,sq=.85);a.wrap(-.06,.022,.0125,CORD,.0050,.0024);leafpoint(a,.022,.20,.021,.012,[.6,.9,1,.94,.80,.58,.30,.02],STONE,rough=.0012)
def goblin_blade(a):
    """The broken half of a townsman's sword."""
    a.rod([(-.085,0),(-.083,.011),(.03,.0115)],WOOD,12,sq=1.3);a.wrap(-.075,.03,.0128,CORD,.0055,.0026);a.wrap(.0,.035,.0145,LEATHER,.010);a.blade([(.03,.019,-.019,.009),(.20,.0185,-.0185,.0085),(.36,.018,-.018,.008),(.385,.018,-.004,.0075),(.40,.0165,.012,.006),(.415,.0155,.0145,.003)],fuller=.42,rough=.0008)
def goblin_spear(a):
    y=crook(a,-.62,.86,.0125,.0100,.016,knob=.22);a.blade([(.80,.010,-.010,.007),(.87,.018,-.022,.007),(.98,.014,-.024,.006),(1.07,.002,-.003,.003)],fuller=.1);lash(a,.79,.875,.0125,CORD,y(.83),.0065,.0032);[feather(a,(0,.008,.77),(.35*k,.3,-1),.11,.012) for k in (-1,1)];a.wrap(-.06,.10,.0130,CORD,.007,.0028)
def goblin_hook(a):
    y=crook(a,-.20,.50,.0125,.0125,.010,knob=.25);s=np.linspace(0,1,24);cz=.50+.115*np.sin(s*3.0);cy=.0-.150*(1-np.cos(s*3.0))*.62;c=np.stack([cz,cy],-1);d=np.gradient(c,axis=0);d/=np.linalg.norm(d,axis=1,keepdims=True);nn=np.stack([-d[:,1],d[:,0]],-1);w=np.interp(s,[0,.4,.8,1],[.014,.019,.013,.001])[:,None];a.head([c+nn*w,c,c-nn*w],[.006,.0065,.0006],m=24);lash(a,.42,.505,.0135,CORD,y(.46),.0065,.0032);a.wrap(-.10,.09,.0130,LEATHER,.011,.0025)
def goblin_club(a):
    a.rod([(-.13,0),(-.125,.012),(-.05,.0115),(.12,.014),(.26,.022),(.36,.030),(.42,.026),(.44,0)],WOOD,14,wob=.004,rough=.03)
    for i in range(10):t=i*2.4;z=.24+i*.018;r=np.interp(z,[.22,.36,.43],[.019,.029,.024]);tusk(a,(r*np.cos(t),r*np.sin(t),z),(np.cos(t),np.sin(t),.2),.048,.0052,.12,code=BONE if i%2 else METAL)
    a.wrap(-.10,.08,.0125,LEATHER,.012,.0025)
def goblin_bow(a):limbs(a,.46,.115,0,.0090,.0052,.0105,.0052,WOOD);limbwrap(a,.46,.115,0,0,-.045,.045,.0118,LEATHER,.010);limbwrap(a,.46,.115,0,0,.18,.24,.0102,CORD,.005);limbwrap(a,.46,.115,0,0,-.26,-.21,.0098,CORD,.005)
def goblin_shield(a):
    """A cask lid with a patch and a pot-lid boss."""
    r=.235;c=lambda x,y:.012*(1-(x*x+y*y)/(r*r));board(a,lambda t:(r*(1+.012*np.sin(4*t))*np.cos(t),r*np.sin(t)),c,rimcode=METAL,face=WOOD,rimr=.0065,thick=.014,boss=(.052,.034),rings=8,n=48)
    G=np.array([[(x,y,.020+.0015*np.sin(x*60+y*40)) for x in np.linspace(-.17,-.05,6)] for y in np.linspace(-.13,-.02,6)]);p=a.pc.grid(G+[0,0,.0],code=LEATHER);p["orient"]=False
    if np.cross(G[2,1]-G[1,1],G[1,2]-G[1,1])[2]<0:p["f"]=p["f"][:,::-1]
    for x,y in ((-.165,-.125),(-.055,-.125),(-.165,-.025),(-.055,-.025),(-.11,-.125),(-.11,-.025)):a.ball((x,y,.023),.0055,METAL,(1,1,.7),8)
    a.tub([(.10,.12,.018),(.13,.05,.020),(.10,-.02,.021),(.14,-.08,.018)],.0035,CORD,6,1,16)
def goblin_shield_scrap(a):
    """Half of a broken townsman's shield, rope-mended."""
    r=.27
    def out(t):x=r*np.cos(t);y=r*np.sin(t);cut=.105+.020*np.sin(y*47)+.012*np.sin(y*19+1);return np.minimum(x,cut),y
    c=lambda x,y:.030*(1-(x*x+y*y)/(r*r));board(a,out,c,rimcode=LEATHER,face=STONE,rimr=.0062,thick=.011,n=120,rings=8);[a.tub([(.06,y,float(c(.06,y))+.004),(.115,y+.012,.016),(.085,y+.02,-.004)],.0036,CORD,6,1,10) for y in (-.16,-.09,-.02,.05,.12,.18)];a.ball((-.02,0,.035),.050,METAL,(1,1,.75),18);[a.ball((-.02+.066*np.cos(q),.066*np.sin(q),.031),.0052,METAL,(1,1,.7),8) for q in np.linspace(0,TAU,7)[:-1]]
def goblin_lantern(a):
    """A crooked pole with a stolen lamp."""
    y=crook(a,-.60,.82,.0130,.0110,.018,knob=.25);p=np.stack([0*np.linspace(0,1,12),y(.82)-.20*np.sin(np.linspace(0,1,12)*1.8),.80+.10*np.sin(np.linspace(0,1,12)*2.5)],-1);a.tub(p,np.linspace(.010,.006,12),WOOD,8);e=p[-1];a.tub([e,e-[0,0,.06]],.0022,CORD,5)
    k=e-[0,0,.06];a.rod([(0,0),(-.004,.012),(-.022,.036),(-.030,.040),(-.034,.034)],METAL,8,axis=lambda P:P+k);a.rod([(-.120,.034),(-.124,.040),(-.136,.040),(-.140,0)],METAL,8,axis=lambda P:P+k);[a.tub([k+[.034*np.cos(q),.034*np.sin(q),-.032],k+[.034*np.cos(q),.034*np.sin(q),-.122]],.0026,METAL,5) for q in np.linspace(0,TAU,7)[:-1]];a.ball(k-[0,0,.082],.021,STONE,(1,1,1.5),12)
    a.wrap(-.06,.10,.0136,CORD,.007,.0028);lash(a,.74,.80,.0118,CORD,y(.77),.006,.003)
def goblin_staff(a):
    """Tinker-shaman's staff: bird skull, flasks and trinkets."""
    y=crook(a,-.62,.80,.0135,.0125,.020,knob=.3);skull(a,(0,y(.8),.86),.095,(0,-1,-.1));[tusk(a,(0,y(.8)+.01,.80),(s*.8,.2,1),.15,.0075,.3,(-s,0,.3),WOOD) for s in (1,-1)]
    for i,q in enumerate((.4,2.2,4.1,5.4)):
        x=np.array([np.cos(q),np.sin(q),0]);z=.72-.05*i;a.tub([x*.012+[0,0,z],x*.045+[0,0,z-.02],x*.050+[0,0,z-.07]],.0020,CORD,5,1,8);k=x*.050+np.array([0,0,z-.09])
        if i%2:a.rod([(-.034,0),(-.032,.016),(-.012,.021),(.006,.012),(.012,.0065),(.022,.0068),(.024,0)],STONE,12,axis=lambda P,k=k:P+k)
        else:a.ball(k,.013,METAL,(1,1,1.2),10);a.ball(k-[0,0,.016],.004,METAL)
    [feather(a,(0,y(.7),.74),(.4*s,.35,-1),.13,.014) for s in (1,-1,.2)];a.wrap(-.06,.10,.0140,CORD,.007,.0028)
# ------------------------------------------------------------------ trolls (3.6 m)
def troll_trunk(a):
    """A young tree torn out with its roots."""
    c=log(a,-.55,1.62,.070,.118,k=([0,.18,.30,.55,.85,1],[.056,.060,.066,.092,.122,.150]),bend=.035)
    for i in range(11):q=i*2.399;b=c(1.52)+[.11*np.cos(q),.11*np.sin(q),a.r.uniform(-.03,.10)];d=np.array([np.cos(q),np.sin(q),a.r.uniform(.35,1.1)]);t=np.linspace(0,1,9)[:,None];l=a.r.uniform(.22,.42);w=nrm(np.cross(d,[0,0,1]));a.tub(b+nrm(d)*t*l+w*(np.sin(t*5+i)*.05*t)+[0,0,-.0]*t,(.040*(1-t[:,0])**.8+.006),WOOD,8)
    for z,q in ((.55,.6),(.86,3.2),(1.12,5.1),(.72,4.4)):tusk(a,c(z)+[.07*np.cos(q),.07*np.sin(q),0],(np.cos(q),np.sin(q),.35),.17,.026,.05,code=WOOD)
    k0=len(a.pc.parts);a.wrap(-.36,.30,.0665,LEATHER,.060,.010);along(a,k0,c);rock(a,c(1.60)+[.02,.01,.06],.105,(1,1,.8),12)
def troll_hammer(a):
    """A boulder in a split trunk."""
    c=log(a,-.62,1.30,.060,.080,.06,.02);rock(a,(0,-.02,1.28),.285,(.86,1.22,.90),20)
    for sx in (1,-1):t=np.linspace(0,1,14)[:,None];a.tub(np.concatenate([[[sx*.045,0,.88]],[[sx*.17,-.01,1.05]],[[sx*.262,-.02,1.26]],[[sx*.17,-.01,1.50]],[[sx*.02,0,1.60]]]),.044,WOOD,10,1.5,26,flat=.8)
    for z,r in ((.90,.092),(.99,.115),(1.545,.115)):a.wrap(z,z+.06,r,CORD,.022,.012,True)
    k0=len(a.pc.parts);a.wrap(-.40,.32,.0665,LEATHER,.060,.010);along(a,k0,c)
def troll_bone(a):
    """The jaw of a giant beast."""
    t=np.linspace(0,1,40);z=-.40+1.75*t;y=.10*np.sin(t*2.4)-.10*np.clip(t-.55,0,1)**1.5;r=np.interp(t,[0,.05,.12,.30,.55,.80,.94,1],[0,.075,.058,.052,.066,.090,.105,0]);a.rod(list(zip(z,r,y)),BONE,18,sq=1.35,rough=.012)
    for i in range(9):q=.52+.052*i;k=int(q*39);tusk(a,(0,y[k]-r[k]*1.15,z[k]),(0,-1,.25),.17 if i in (0,8) else .115,.030,.10)
    k0=len(a.pc.parts);a.wrap(-.28,.28,.0640,LEATHER,.055,.010)
    for p in a.pc.parts[k0:]:p["P"]=p["P"]*[1,1.30,1]
    along(a,k0,lambda q:np.array([0,np.interp(q,z,y),0]));tassel(a,(0,.06,-.34),.30,40)
def troll_axe(a):
    """A slab of slate in a cleft log."""
    c=log(a,-.58,1.36,.058,.082,.07,.018);k0=len(a.pc.parts);edgehead(a,[(.86,-.03),(1.03,-.03),(1.20,-.03)],[(.66,-.50),(.86,-.60),(1.05,-.62),(1.24,-.56),(1.42,-.42)],[(.92,.20),(1.04,.24),(1.16,.19)],[.075,.105,.012],STONE,0.,34)
    for p in a.pc.parts[k0:]:p["P"]=p["P"]+a.r.normal(0,.0035,p["P"].shape)
    for z in (.80,1.22):a.wrap(z,z+.09,.098,CORD,.024,.013,True)
    for s in (1,-1):a.tub([(s*.075,.09,.86),(s*.098,-.08,1.04),(s*.075,.09,1.22)],.016,CORD,8,1.5,18)
    k0=len(a.pc.parts);a.wrap(-.40,.30,.0650,LEATHER,.060,.010);along(a,k0,c)
def troll_stone(a):rock(a,(0,0,.10),.235,(1,.94,1.02),18)
def troll_shield(a):
    """A stolen house door."""
    def out(t):p=lambda v:np.sign(v)*abs(v)**.11;return .50*p(np.cos(t)),.98*p(np.sin(t))
    c=lambda x,y:0*x;board(a,out,c,rimcode=WOOD,face=WOOD,rimr=.020,thick=.050,rings=7,n=96)
    for y in (-.62,.0,.62):
        x=np.linspace(-.46,.46,15);G=np.stack([np.stack([x,y+q+0*x+.02*x,.030-abs(q)*.14+0*x],-1) for q in (-.075,-.062,0,.062,.075)],1);p=a.pc.grid(G,code=WOOD);p["orient"]=False
        if np.cross(G[2,0]-G[1,0],G[1,1]-G[1,0])[2]<0:p["f"]=p["f"][:,::-1]
        for q in np.linspace(-.40,.40,6):a.ball((q,y+.02*q,.032),.017,METAL,(1,1,.6),10)
    a.tub([(.34,.12,.03),(.40,.10,.09),(.34,-.10,.09),(.34,-.12,.03)],.014,METAL,8,1.2,20);[a.tub([(x,.72,.02),(x*1.1,.99,.05),(x*.9,1.02,-.05)],.022,CORD,8,1,12) for x in (-.3,.3)]
ARMS=[orc_club,orc_axe_stone,orc_spear_stone,orc_maul_stone,orc_cleaver,lambda a:orc_cleaver(a,True),orc_axe_bronze,orc_spear_bronze,orc_axe_iron,orc_maul_iron,orc_glaive,orc_great_axe,orc_great_axe_stone,orc_staff,orc_bow,orc_throw_stone,orc_knife,orc_shield_hide,orc_shield_wood,orc_shield_iron,orc_horn,
 goblin_dagger,goblin_blade,goblin_spear,goblin_hook,goblin_club,goblin_bow,goblin_shield,goblin_shield_scrap,goblin_lantern,goblin_staff,troll_trunk,troll_hammer,troll_bone,troll_axe,troll_stone,troll_shield]
ARMS[5].__name__="orc_cleaver_iron"
if __name__=="__main__":
    import traceback
    out=sys.argv[1];os.makedirs(out,exist_ok=True)
    for i,f in enumerate(ARMS):
        if sys.argv[2:] and f.__name__ not in sys.argv[2:]:continue
        try:
            a=A(f.__name__,i+1);f(a);a.save(out);p=out+"/arm_"+f.__name__+".glb";os.replace(p,out+"/"+f.__name__+".glb");print(f.__name__,os.path.getsize(out+"/"+f.__name__+".glb")//1024,"KB")
        except Exception:print("FAILED",f.__name__);traceback.print_exc()
