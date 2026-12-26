"""python3 tools/mythic_assets/toolbox.py assets/mythic/tools [names]
Hand tools and work pieces of the camps, in the common body space of scripts/mythic_work_art.gd (an orc of about two metres):
the origin is where the hand or the pivot is, +Y runs from the little finger to the thumb."""
import zlib
from campkit import *
from camps_orc import horned
WOODY="#c9a77c";DARK="#8a6d50"
def handle(a,y0,y1,r=.026,bend=.008,wrap=True,tint=WOODY):
    """A shaft along Y with a leather grip about the origin."""
    c=a.on("timber",tint).pole((0,y0,0),(0,y1,0),r*1.05,r*.92,n=9,bend=bend);a.on("gear")
    if wrap:
        t=np.linspace(-.13,.13,46);n=9;a.tub(np.stack([(r+.004)*np.cos(t*150),t,(r+.004)*np.sin(t*150)],-1),.010,LEATHER,5)
    return c
def slab(a,out,h,mat="gear",code=METAL,mid=None,bevel=.45):
    """A flat piece with thin edges: outline in XY, thickness 2h along Z."""
    p=np.array(out,float);n=len(p);c=p.mean(0) if mid is None else np.array(mid,float);k=np.linspace(0,1,9*n+1)*n;i=np.minimum(k.astype(int),n-1);f=(k-i)[:,None];o=p[i]*(1-f)+p[(i+1)%n]*f;rows=[]
    for q,z in ((0,h),(.45,h),(.78,h*.8),(1.,h*.10),(1.,-h*.10),(.78,-h*.8),(.45,-h),(0,-h)):w=c+(o-c)*q;rows.append(np.concatenate([w,np.full((len(w),1),z)],1))
    a.on(mat);a.pc.grid(np.array(rows),code=code,ao=np.array([.92,.92,.97,1.,1.,.97,.92,.92])[:,None]*np.ones((1,len(o))));a.on("gear")
def blade(a):
    slab(a,[(-.052,.09),(.030,.09),(.050,.40),(.062,.66),(.030,.82),(-.020,.90),(-.046,.70),(-.052,.40)],.013);a.rod([(-.02,0),(-.02,.050),(.0,.056),(.02,.050),(.02,0)],METAL,10,sq=.6,axis=lambda P:V(0,.085,0)+P[...,[0,2,1]]);handle(a,-.17,.08,.021,0,False,DARK);t=np.linspace(-.15,.06,40);a.tub(np.stack([.025*np.cos(t*190),t,.025*np.sin(t*190)],-1),.0085,LEATHER,5);a.ball((0,-.185,0),.030,BONE,(1,1.1,1),9)
def whetstone(a):a.on("rock");rock(a,(0,0,0),1.,(.052,.034,.125),9,0);a.on("gear")
def scraper(a):
    a.on("timber",WOODY).pole((-.33,0,0),(.33,0,0),.034,.031,n=9,bend=.004);a.on("gear");[a.bind((s*.255,0,0),V(1,0,0),.037,5,.012,LEATHER) for s in (1,-1)]
    x=np.linspace(-.17,.17,15);e=-.045-.075*np.sqrt(np.clip(1-(x/.18)**2,0,1));G=np.stack([np.stack([x,0*x-.01,0*x+.030],-1),np.stack([x,e*.6,0*x+.052],-1),np.stack([x,e,0*x+.075],-1),np.stack([x,e*.6,0*x+.040],-1),np.stack([x,0*x-.01,0*x+.012],-1)]);a.pc.grid(G,code=BONE,ao=np.array([.8,.95,1,.85,.7])[:,None])
def find(a):
    a.rod([(-.012,0),(-.012,.088),(0,.096),(.012,.088),(.012,.070),(.004,.062),(.004,0)],METAL,22,axis=lambda P:P[...,[0,2,1]]);a.on("cloth","#2f7f78");a.ball((0,.016,0),.044,0,(1,.55,1),9);a.on("gear");[a.ball((.074*np.cos(q),.012,.074*np.sin(q)),.012,METAL,(1,.7,1),6) for q in np.arange(7)/7*TAU];t=np.linspace(0,TAU,15);a.tub(np.stack([.020*np.cos(t),0*t,-.112+.020*np.sin(t)],-1),.006,METAL,5)
def shot(a):a.stone((0,0,0),.112,(1,.92,1.12),10,8,11)
def pebble(a):a.stone((0,0,0),.05,(1,.8,1.1),6,5,7)
def axe(a):
    """A felling axe; the edge looks along +X."""
    handle(a,-.62,.64,.028);Y=.49
    slab(a,[(-.055,Y-.045),(.03,Y-.055),(.14,Y-.075),(.285,Y-.185),(.325,Y-.02),(.300,Y+.13),(.15,Y+.07),(.03,Y+.055),(-.055,Y+.045)],.028,mid=(.06,Y));a.rod([(-.055,.0),(-.055,.040),(.055,.040),(.055,0)],METAL,12,axis=lambda P:V(0,Y,0)+P[...,[0,2,1]]);a.bind((0,Y-.10,0),UP,.032,5,.010,LEATHER);a.bind((0,Y+.085,0),UP,.030,3,.010,LEATHER)
def maul(a):
    """The stone breaker of a troll: a boulder lashed into a split trunk."""
    c=a.on("timber",DARK).pole((0,-.62,0),(0,.52,0),.050,.066,n=11,bend=.01,knots=.10);a.on("gear");t=np.linspace(-.20,.14,50);a.tub(np.stack([.056*np.cos(t*110),t,.056*np.sin(t*110)],-1),.014,LEATHER,5);a.lump((0,.66,0),(.215,.28,.205),3,12,.12)
    for y,w in ((.54,.205),(.66,.222),(.78,.205)):a.bind((0,y,0),UP,w,2,.018,LEATHER)
    for q in (0,np.pi/2,np.pi,np.pi*1.5):a.tub([(.055*np.cos(q),.38,.055*np.sin(q)),(.215*np.cos(q),.52,.205*np.sin(q)),(.225*np.cos(q),.68,.215*np.sin(q)),(.12*np.cos(q),.92,.11*np.sin(q)),(0,.95,0)],.017,LEATHER,6,m=12)
def hammer(a):
    handle(a,-.35,.40,.026);Y=.35;f=lambda P:V(0,Y,0)+P[...,[2,1,0]]*[1,1,-1]
    a.rod([(-.155,0),(-.155,.050),(-.145,.062),(-.075,.066),(-.045,.052),(.045,.052),(.075,.066),(.15,.060),(.165,.045),(.165,0)],METAL,14,sq=1.05,axis=f);a.bind((0,Y-.075,0),UP,.030,3,.010,LEATHER)
def anvil(a):
    """Stump, anvil and a glowing bar; stands on the ground half a pace in front."""
    a.on("timber","#8a745c").trunk((0,-.05,.94),(0,.70,.94),.31,.275,n=22,ridge=.05);a.on("gear");a.bind((0,.60,.94),UP,.292,2,.022,METAL)
    P=[[V(x*s1+dx,y,.94+z*s2) for x,z in ((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))] for y,s1,s2,dx in ((.70,.20,.13,0),(.735,.18,.12,0),(.765,.13,.085,0),(.80,.15,.095,0),(.835,.26,.135,0),(.895,.27,.14,0),(.895,0,0,0))];a.pc.grid(np.array(P),code=METAL);tusk(a,(.25,.86,.94),(1,.04,0),.24,.062,.0,UP,METAL);a.on("glow","#ff7a2a").plank((-.10,.918,.94),(.22,.918,.94),.055,.030);a.on("gear").plank((.22,.918,.94),(.42,.93,.94),.045,.026,UP,0.,METAL);a.tub([(.40,.93,.94),(.62,.965,.99)],.017,WOOD,6)
def logs(a):
    for i in range(6):q=i*TAU/6;l=.43+.03*np.cos(i*2);y,z=.120*np.sin(q),.120*np.cos(q);a.on("timber",("#8a745c","#a58a6c","#7d6650")[i%3]).trunk((-l,y,z),(l,y,z),.066,.060,n=11,ridge=.09)
    a.trunk((-.45,0,0),(.45,0,0),.062,.058,n=11,ridge=.09);a.on("gear");[a.bind((x,0,0),V(1,0,0),.196,3,.013) for x in (-.27,.27)]
def pail(a):
    """Hangs from its handle at the origin."""
    n=22;th=ring(n);z=np.linspace(0,1,6);R=.142+.050*z;P=np.stack([R[:,None]*np.cos(th),(-.475+.335*z)[:,None]*np.ones(n+1),R[:,None]*np.sin(th)],-1);st=np.tile([1.,.84],n//2+1)[:n+1];a.on("timber",WOODY).pc.grid(P,U=np.broadcast_to(th*.17,P.shape[:2]),V=np.broadcast_to((z*.335)[:,None],P.shape[:2]),ao=st[None]*np.ones((6,1)));I=np.stack([np.stack([q*np.cos(th),0*th+y,q*np.sin(th)],-1) for q,y in ((.192,-.14),(.176,-.14),(.135,-.44),(0,-.44))]);a.sheet(I,ao=.55);a.face(-1,UP);a.on("gear")
    f=lambda P:P[...,[0,2,1]]
    for y in (-.225,-.415):r=.142+.050*(y+.475)/.335+.003;a.rod([(y-.014,r-.004),(y-.014,r+.007),(y+.014,r+.009),(y+.014,r-.004)],METAL,22,axis=f)
    t=np.linspace(0,np.pi,17);a.tub(np.stack([.188*np.cos(t),-.150+.150*np.sin(t)**.8,0*t],-1),.0095,METAL,6);a.on("timber",DARK).pole((-.075,0,0),(.075,0,0),.020,.020,n=8,bend=0);a.on("gear");[a.ball((s*.190,-.155,0),.018,METAL,(1,1,1),7) for s in (1,-1)]
def cog(a):
    n=14;k=n*4;t=np.arange(k+1)/k*TAU;R=np.where((np.arange(k+1)//2)%2,.245,.205);O=np.stack([np.cos(t)*R,0*t,np.sin(t)*R],-1);I=np.stack([np.cos(t)*.158,0*t,np.sin(t)*.158],-1);h=V(0,.024,0);a.pc.grid(np.stack([I-h,O-h*.8,O+h*.8,I+h,I-h]),code=METAL);a.pc.parts[-1]["orient"]=False;a.face(-1,(0,0,0));p=a.pc.parts[-1];P=p["P"].reshape(-1,3);f=p["f"];m=P[f].mean(1);nn=np.cross(P[f[:,1]]-P[f[:,0]],P[f[:,2]]-P[f[:,0]]);s=(nn*(m-m*[.80,0,.80])).sum();p["f"]=f if s>0 else f[:,::-1]
    a.rod([(-.055,0),(-.055,.034),(-.03,.058),(.03,.058),(.055,.034),(.055,0)],METAL,14,axis=lambda P:P[...,[0,2,1]])
    for i in range(5):q=i/5*TAU;a.tub([(.05*np.cos(q),0,.05*np.sin(q)),(.165*np.cos(q),0,.165*np.sin(q))],[.020,.015],METAL,7)
def loop(a):
    t=np.linspace(0,TAU,43);a.tub(np.stack([.28*np.cos(t),.010*np.sin(t*21),.28*np.sin(t)],-1),.017,CORD,6);a.bind((.279,0,0),V(0,0,1),.022,6,.010,LEATHER);a.rope((.28,0,.03),(.36,-.03,.16),.012)
def drum(a):
    n=26;th=ring(n);z=np.linspace(0,1,7);R=.255+.085*z;a.on("timber","#9c5a42").pc.grid(np.stack([R[:,None]*np.cos(th),(.02+.50*z)[:,None]*np.ones(n+1),R[:,None]*np.sin(th)],-1),U=np.broadcast_to(th*.3,(7,n+1)),V=np.broadcast_to((z*.5)[:,None],(7,n+1)))
    G=np.stack([np.stack([q*np.cos(th),0*th+.548-.012*(q/.36)**6,q*np.sin(th)],-1) for q in (.362,.33,.2,0)]);a.on("rawhide","#ece0cc").sheet(G,U=G[...,0],V=G[...,2]);a.face(-1,UP);G=np.stack([np.stack([.358*np.cos(th),0*th+y+.012*np.sin(th*9)*(y<.5),.358*np.sin(th)],-1) for y in (.538,.47)]);a.sheet(G,ao=.9,U=np.broadcast_to(th*.35,(2,n+1)),V=np.array([[0.],[.07]])*np.ones((1,n+1)));a.on("gear");a.tub(np.stack([.364*np.cos(th),0*th+.505,.364*np.sin(th)],-1),.013,CORD,6);a.tub(np.stack([.268*np.cos(th),0*th+.055,.268*np.sin(th)],-1),.014,CORD,6)
    for i in range(13):q=i/13*TAU;e=.5*TAU/13;a.tub([(.362*np.cos(q),.495,.362*np.sin(q)),(.272*np.cos(q+e),.06,.272*np.sin(q+e)),(.362*np.cos(q+2*e),.495,.362*np.sin(q+2*e))],.008,CORD,5)
    [tusk(a,(.352*np.cos(q),.44,.352*np.sin(q)),(np.cos(q)*.5,-1,np.sin(q)*.5),.13,.020,.3) for q in (.4,1.3,2.2)]
def drumstick(a):a.on("timber",WOODY).pole((0,-.12,0),(0,.29,0),.017,.014,n=7,bend=.004);a.on("gear");a.ball((0,.31,0),.046,LEATHER,(1,1.1,1),10);a.bind((0,.265,0),UP,.019,3,.007)
def bowl(a):
    n=26;th=ring(n);prof=[(0,-.165),(.10,-.165),(.18,-.125),(.235,-.055),(.262,.0),(.250,.006),(.215,-.05),(.16,-.095),(0,-.105)];a.on("timber",DARK).pc.grid(np.stack([np.stack([r*np.cos(th),0*th+y,r*np.sin(th)],-1) for r,y in prof]),U=np.broadcast_to(th*.25,(9,n+1)),V=np.linspace(0,.6,9)[:,None]*np.ones((9,n+1)),ao=np.array([.6,.7,.85,.95,1,1,.8,.6,.5])[:,None]);a.pc.parts[-1]["swap"]=False;a.on("gear")
    for i in range(7):q=i*2.4;d=.05+.018*i;a.on("hide",("#8a4a32","#a5613f","#6d3a28")[i%3]);a.ball((d*np.cos(q),-.02+.015*np.sin(i),d*np.sin(q)),.066,0,(1.2,.8,.85),9)
    a.on("gear");a.bone((-.07,.0,-.02),(.17,.10,.07),.020)
def bite(a):a.on("hide","#8a4a32");a.ball((0,0,0),.072,0,(1.15,.85,.9),10);a.on("gear");a.bone((-.03,0,0),(-.13,.02,.01),.017)
def bench(a):
    for x in (-.55,.55):
        for z in (.60,1.0):a.on("timber","#8a745c").pole((x*1.12,-.05,.80+(z-.80)*1.25),(x,.80,z),.045,.040,n=8)
    for z in (.67,.93):a.on("timber",WOODY).plank((-.72,.84,z),(.72,.85,z),.25,.10)
    a.on("timber",DARK).trunk((.32,.965,.28),(.32,.965,1.20),.078,.072,n=13,ridge=.05);a.on("gear");a.bind((.32,.93,.98),V(0,0,1),.095,2,.012);[a.on("paletimber","#e2cba4").plank((x,.905,z),(x+.10,.907,z+.03),.03,.012) for x,z in ((-.5,.7),(-.35,.95),(-.1,.6))];a.on("gear")
def saw(a):
    """Blade along +Z from the hand."""
    n=22;z=np.linspace(.06,.90,n);w=.150-.055*(z-.06)/.84;teeth=np.where(np.arange(n)%2,.0,-.024);G=np.stack([np.stack([0*z+x,y,z],-1) for x,y in ((0,w*.5+.0*z),(.006,w*.45+0*z),(.006,-w*.42+0*z),(0,-w*.5+teeth),(-.006,-w*.42+0*z),(-.006,w*.45+0*z),(0,w*.5+0*z))],1);a.pc.grid(G,code=METAL,ao=np.array([1,1,.9,1,.9,1,1])[None]);t=np.linspace(0,TAU,17);a.on("timber",DARK).tub(np.stack([0*t,.045+.085*np.sin(t),.0+.060*np.cos(t)],-1),.022,WOOD,8);a.on("gear");a.dots([(.010,.02,.10),(.010,-.03,.14)],(1,0,0),.010)
def sprig(a):
    """A sapling with its ball of earth."""
    c=a.on("timber",DARK).pole((0,-.02,0),(.02,.46,.01),.015,.006,n=7,bend=.05);a.on("mudplaster","#5b4636");a.ball((0,-.02,0),.075,0,(1.2,.6,1.2),9);r=a.r
    for i in range(17):
        q=i*2.399;h=.13+.021*i;b=V(np.interp(h,[0,.46],[0,.02]),h,0);d=nrm(V(np.cos(q),.55+.02*i,np.sin(q)));l=.155*(1.-.02*i);s=nrm(np.cross(d,UP));t=np.linspace(0,1,6);w=.034*np.sin(np.clip(t*.92+.06,0,1)*np.pi)**.8;m=b+d*(t[:,None]*l)-UP*(t[:,None]**2*.05);nrm_=nrm(np.cross(s,d));a.on("leaf",("#5d7d2c","#7a9a3a","#476624")[i%3]).sheet(np.stack([m-s*w[:,None]+nrm_*w[:,None]*.35,m,m+s*w[:,None]+nrm_*w[:,None]*.35],1),ao=np.array([1,.8,1])[None]*np.ones((6,1)))
    a.on("gear")
def basket(a):
    n=28;th=ring(n);R=[.135,.165,.195,.212,.222];Y=[0,.05,.13,.21,.275];a.on("wattle","#e9d6a8").pc.grid(np.stack([np.stack([r*np.cos(th),0*th+y,r*np.sin(th)],-1) for r,y in zip(R,Y)]),U=np.broadcast_to(th*.24,(5,n+1)),V=np.array(Y)[:,None]*np.ones((5,n+1)));G=np.stack([np.stack([r*np.cos(th),0*th+y,r*np.sin(th)],-1) for r,y in ((.215,.27),(.20,.24),(0,.23))]);a.sheet(G,ao=.5);a.face(-1,UP);a.on("gear");t=np.linspace(0,TAU,60);a.tub(np.stack([(.224+.006*np.sin(t*24))*np.cos(t),.278+.006*np.cos(t*24),(.224+.006*np.sin(t*24))*np.sin(t)],-1),.013,CORD,6)
    for i in range(26):q=i*2.4;d=.036*np.sqrt(i);a.on("cloth",("#8c2f28","#a33c2c","#6b2230")[i%3]);a.ball((d*np.cos(q),.262+.020*np.cos(i*1.7)+.025*(1-d/.19),d*np.sin(q)),.032,0,(1,.95,1),7)
    a.on("gear");t=np.linspace(0,np.pi,15);a.tub(np.stack([.216*np.cos(t),.27+.20*np.sin(t),0*t],-1),.012,CORD,6)
def fruit(a):a.on("cloth","#a33c2c");[a.ball(q,.030,0,(1,1,1),8) for q in ((0,0,0),(.045,.01,.01),(.02,.035,.02),(.015,-.005,.045))];a.on("gear")
def horn(a):
    """A war horn: mouthpiece at the origin, the bell forward and up."""
    t=np.linspace(0,1,24);an=t*1.05;p=np.zeros((24,3))
    for i in range(1,24):p[i]=p[i-1]+V(0,np.sin(an[i]),np.cos(an[i]))*.80/23
    r=.020+.018*t+.105*t**2.6;a.tub(p,r,BONE,18);a.pc.parts[-1]["ao"]=np.clip(np.linspace(.62,1.,a.pc.parts[-1]["P"].shape[0])[:,None]*np.ones(a.pc.parts[-1]["P"].shape[1]),.3,1);d=nrm(p[-1]-p[-2])
    a.pc.parts[-1]["P"]=a.pc.parts[-1]["P"][:-1];q=a.pc.parts[-1];[q.__setitem__(k,q[k][:-1]) for k in ("U","V","E","L","code","ao","wear")];R,C=q["P"].shape[:2];i=np.arange((R-1)*C).reshape(R-1,C)[:,:-1].ravel();q["f"]=np.stack([i,i+C,i+1,i+1,i+C,i+C+1],1).reshape(-1,3);n=18;th=ring(n);u=nrm(np.cross(d,V(1,0,0)));w=V(1,0,0);b=p[-1];a.on("hide","#2e221a").sheet(np.stack([b+(u*np.cos(th)[:,None]+w*np.sin(th)[:,None])*k*r[-1]-d*z for k,z in ((.98,0),(.6,.10),(0,.18))]),ao=.4);a.face(-1,d);a.on("gear")
    for k,w_ in ((3,.010),(11,.009),(22,.013)):a.bind(p[k],nrm(p[min(k+1,23)]-p[k-1]),r[k]+.004,3,w_,METAL if k==22 else LEATHER)
    a.rope(p[4],p[13]-V(0,.12,0),.008,.03);a.rope(p[13]-V(0,.12,0),p[18],.008,.02);a.tufts(np.stack([p[13]-V(.02,.12,0),p[13]-V(-.02,.12,0)]),.11,14,(0,-1,0),None,TUFT,.008,.2)
# ------------------------------------------------ held in one fist: the thumb at +Y
def bone(a):a.bone((0,-.16,0),(0,.36,0),.030);a.on("hide","#8a4a32");a.ball((0,.24,0),.062,0,(1,1.5,.9),10);a.on("gear")
def cup(a):
    t=np.linspace(0,1,14);an=.15+t*1.15;p=np.zeros((14,3));p[0]=V(-.02,-.16,0)
    for i in range(1,14):p[i]=p[i-1]+V(np.sin(an[i])*-.6,np.cos(an[i]),0)*.44/13
    p=p[::-1];p=p-p[0]+V(0,.085,0);r=np.linspace(.062,.010,14);a.tub(p,r,BONE,14);a.bind(p[1],p[2]-p[0],.063,2,.010,METAL);a.bind(p[8],p[9]-p[7],.034,2,.008,LEATHER)
def spit(a):
    a.on("timber",DARK).pole((0,-.42,0),(0,.95,0),.015,.011,n=6,bend=.004);a.on("hide","#8a4a32")
    for y,s in ((.44,.075),(.57,.085),(.70,.070)):a.ball((0,y,0),s,0,(1,.85,.9),10)
    a.on("gear")
def coin(a):a.rod([(-.004,0),(-.004,.045),(.004,.045),(.004,0)],METAL,16,axis=lambda P:V(0,.07,.02)+P[...,[0,2,1]]);a.rod([(-.004,0),(-.004,.040),(.004,.040),(.004,0)],METAL,16,axis=lambda P:V(.01,.080,.03)+P[...,[0,2,1]])
def stick(a):a.on("timber",WOODY).pole((0,-.20,0),(0,.62,0),.020,.013,n=7,bend=.02);a.on("gear");a.bind((0,.50,0),UP,.019,4,.007)
def sack(a):
    """Slung over the shoulder: hangs behind the fist."""
    b=Camp("t",5);b.sack((0,0,0),.27,.70,"#a88f6a",.10);a.merge(b,(0,-.66,-.10));a.on("gear");a.bone((.08,-.10,-.02),(.17,.10,.02),.018)
def ladle(a):
    a.on("timber",WOODY).pole((0,-.55,0),(0,1.05,0),.021,.018,n=7,bend=.006);n=14;th=ring(n);f=lambda P:V(0,1.09,.0)+P[...,[0,2,1]]*[1,1,1];a.rod([(-.05,0),(-.045,.05),(-.01,.085),(.035,.092),(.035,.082),(-.005,.074),(-.035,.04),(-.038,0)],0,n,axis=f);a.on("gear");a.bind((0,1.0,0),UP,.022,3,.008)
def torch(a):
    a.on("timber",DARK).pole((0,-.34,0),(0,.50,0),.024,.030,n=8,bend=.012);a.on("cloth","#4a3626");a.ball((0,.58,0),.070,0,(1,1.5,1),10);a.on("gear");[a.bind((0,y,0),UP,w,2,.012) for y,w in ((.49,.046),(.57,.071),(.66,.056))];a.on("glow","#ff8a2a");a.ball((0,.67,0),.052,0,(1,1.1,1),8);a.on("gear")
def meat(a):a.on("hide","#8a4a32");a.ball((0,.07,0),.075,0,(1,.9,1.2),10);a.on("gear");a.bone((0,-.08,0),(0,.04,0),.020)
def herbs(a):
    for i in range(11):q=i*2.4;d=nrm(V(.35*np.cos(q),1,.35*np.sin(q)));l=.30+.04*(i%3);t=np.linspace(0,1,5);s=nrm(np.cross(d,V(np.sin(q),.2,np.cos(q))));w=.016*np.sin(np.clip(t*.9+.08,0,1)*np.pi);m=V(0,-.02,0)+d*(t[:,None]*l);a.on("leaf",("#6d8a3a","#8a9a4a","#50702c")[i%3]).sheet(np.stack([m-s*w[:,None],m+s*w[:,None]],1))
    a.on("gear");a.bind((0,.02,0),UP,.026,4,.008)
def gnarled(a):
    """A child's stick sword."""
    a.on("timber",WOODY).pole((0,-.10,0),(0,.62,0),.018,.012,n=7,bend=.02);a.pole((-.10,.05,0),(.10,.06,0),.013,.012,n=6);a.on("gear");a.bind((0,.055,0),UP,.022,3,.008)
def rag(a):
    """A wet cloth, wrung and doubled, for the washing stone."""
    n=14;t=np.linspace(-1,1,n);th=ring(12);R=.050*(1-.55*np.abs(t)**2.2)*(1+.18*np.sin(t*9));P=np.stack([np.stack([.045*np.sin(q*4)+.02*np.sin(q*11)+0*th+r*np.cos(th)*1.5,-.035+.018*np.sin(q*7)+r*np.sin(th)*.8,q*.17+0*th],-1) for q,r in zip(t,R)]);a.on("cloth","#8a3a26").pc.grid(P);a.on("gear")
def grinder(a):
    """The upper stone of a saddle quern, held in both hands."""
    a.stone((.0,-.030,.0),.080,(2.4,.72,.95),4,7,12)
def cane(a):
    """An old one's stick: crooked, knobbed, a bone and a tuft at the grip."""
    a.on("timber",DARK).pole((0,-1.18,0),(.02,.34,0),.030,.026,n=9,bend=.035,knots=.16);a.on("gear");a.ball((.022,.38,0),.055,WOOD,(1,.9,1),12,.10);a.bind((.012,.18,0),UP,.031,6,.012,LEATHER);a.rope((.02,.24,.03),(.05,.06,.06),.006);a.bone((.05,.06,.06),(.055,-.04,.065),.010);a.on("timber",DARK).pole((.0,-.30,0),(.10,-.20,.03),.012,.007,n=6,bend=0);a.on("gear")
def poppet(a):
    """A doll of straw and rag."""
    a.on("cloth","#b9a06a");a.ball((0,.115,0),.036,0,(1,1.1,1),10);a.on("cloth","#7c3a26");n=12;th=ring(n);z=np.linspace(0,1,7);R=np.interp(z,[0,.2,.55,1],[.018,.026,.040,.062]);P=np.stack([R[:,None]*np.cos(th),(.085-.20*z)[:,None]*np.ones(n+1),R[:,None]*np.sin(th)*.8],-1);a.pc.grid(P[::-1]);a.on("cloth","#b9a06a").pole((-.085,.045,0),(.085,.055,.0),.012,.010,n=7,bend=0);a.on("gear");a.bind((0,.082,0),UP,.018,3,.007,CORD);a.dots([(.013,.122,.034),(-.013,.122,.034)],V(0,0,1),.006,LEATHER)
LIST={"rag":rag,"grinder":grinder,"cane":cane,"poppet":poppet,"blade":blade,"whetstone":whetstone,"scraper":scraper,"find":find,"shot":shot,"pebble":pebble,"axe":axe,"maul":maul,"hammer":hammer,"anvil":anvil,"logs":logs,"pail":pail,"cog":cog,"loop":loop,"drum":drum,"drumstick":drumstick,"bowl":bowl,"bite":bite,"bench":bench,"saw":saw,"sprig":sprig,"basket":basket,"fruit":fruit,"horn":horn,"bone":bone,"cup":cup,"spit":spit,"coin":coin,"stick":stick,"sack":sack,"ladle":ladle,"torch":torch,"meat":meat,"herbs":herbs,"toysword":gnarled,"boulder":lambda a:a.lump((0,0,0),(1,.96,1),7,18,.12)}
if __name__=="__main__":
    import traceback
    out=sys.argv[1];os.makedirs(out,exist_ok=True);tot=0
    for name,f in LIST.items():
        if sys.argv[2:] and not any(q==name for q in sys.argv[2:]):continue
        try:a=Camp("tool_"+name,zlib.crc32(name.encode())%9973);f(a);n=a.save(out);s=os.path.getsize(f"{out}/tool_{name}.glb");tot+=s;print(name,n,s//1024,"KB",[q for q,b in a.sets.items() if b.parts],flush=True)
        except Exception:print("FAILED",name);traceback.print_exc(limit=-3)
    print("total",tot//1024,"KB")
