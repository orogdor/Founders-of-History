"""python3 tools/heritage/attire/arms.py <out dir>: weapons and shields. Weapon space: +Z to the point, -Y the cutting side, origin in the grip."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from loft import *
PI=np.pi;STONE,CLOTH,LEATHER,METAL,FUR,BONE,WOOD,CORD=range(8)
class Fake:pass
def raw(path,m):
    """Unskinned GLB."""
    j={"asset":{"version":"2.0","generator":"Founders of History attire"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":m["name"],"mesh":0}],"buffers":[],"bufferViews":[],"accessors":[],"meshes":[]};blob=bytearray()
    def acc(a,c,t,mm=False,n=False):
        while len(blob)%4:blob.append(0)
        j["bufferViews"].append({"buffer":0,"byteOffset":len(blob),"byteLength":a.nbytes});blob.extend(a.tobytes());d={"bufferView":len(j["bufferViews"])-1,"componentType":c,"count":len(a),"type":t}
        if mm:d["min"]=a.min(0).tolist();d["max"]=a.max(0).tolist()
        if n:d["normalized"]=True
        j["accessors"].append(d);return len(j["accessors"])-1
    at={"POSITION":acc(m["v"].astype(np.float32),5126,"VEC3",True),"NORMAL":acc(m["n"].astype(np.float32),5126,"VEC3"),"TEXCOORD_0":acc(m["uv"].astype(np.float32),5126,"VEC2"),"TEXCOORD_1":acc(m["uv2"].astype(np.float32),5126,"VEC2"),"COLOR_0":acc((np.clip(m["col"],0,1)*255+.5).astype(np.uint8),5121,"VEC4",n=True)};ix=acc(m["f"].astype(np.uint32).reshape(-1,1),5125,"SCALAR");j["meshes"]=[{"name":m["name"],"primitives":[{"attributes":at,"indices":ix}]}]
    while len(blob)%4:blob.append(0)
    j["buffers"]=[{"byteLength":len(blob)}];s=json.dumps(j,separators=(",",":")).encode();s+=b" "*(-len(s)%4);open(path,"wb").write(struct.pack("<III",0x46546C67,2,28+len(s)+len(blob))+struct.pack("<II",len(s),0x4E4F534A)+s+struct.pack("<II",len(blob),0x004E4942)+bytes(blob))
class A:
    def __init__(a,name,seed=1):a.name=name;a.pc=Piece(None,name);a.r=np.random.default_rng(seed)
    def rod(a,prof,code=WOOD,n=14,sq=1.,rot=0.,axis=None,ao=1.,wob=0.,rough=0.):
        """prof: (z, radius[, y offset])."""
        t=np.arange(n+1)/n*TAU+rot;P=[]
        for k,q in enumerate(prof):
            z,rr=q[0],q[1];y=q[2] if len(q)>2 else 0;g=1+rough*a.r.normal(0,1,n+1);g[-1]=g[0];P.append(np.stack([rr*np.cos(t)*g+wob*np.sin(z*9),rr*sq*np.sin(t)*g+y+wob*np.cos(z*7),np.full(n+1,z)],-1))
        P=np.array(P);
        if axis is not None:P=axis(P)
        p=a.pc.grid(P,U=np.broadcast_to(np.arange(n+1)/n*max(q[1] for q in prof)*TAU,P.shape[:2]),code=code,ao=ao);return p
    def shaft(a,z0,z1,r0,r1,code=WOOD,wob=.0012):
        z=np.linspace(z0,z1,max(8,int((z1-z0)/.05)));r=np.interp(z,[z0,z1],[r0,r1])*(1+.03*np.sin(z*23)+.02*np.sin(z*61));a.rod([(z0,0)]+list(zip(z,r))+[(z1,0)],code,wob=wob)
    def wrap(a,z0,z1,r,code=LEATHER,w=.012,t=.0028,cross=False,y=0.):
        """Spiral binding."""
        for sg in ((1,-1) if cross else (1,)):
            k=(z1-z0)/w;m=int(k*14)+2;s=np.linspace(0,1,m);th=s*k*TAU*sg;z=z0+(z1-z0)*s;c=np.stack([np.cos(th)*r,np.sin(th)*r+y,z],-1);n=np.stack([np.cos(th),np.sin(th),0*z],-1);tn=np.gradient(c,axis=0);tn/=np.linalg.norm(tn,axis=1,keepdims=True);sd=np.cross(tn,n);h=w*.54
            G=np.stack([c-sd*h-n*.0006,c-sd*h*.8+n*t*.8,c+n*t,c+sd*h*.8+n*t*.8,c+sd*h-n*.0006],1);p=a.pc.grid(G,code=code,ao=np.array([.45,.9,1,.9,.45])[None]);p["orient"]=False
            if (np.cross(G[1,2]-G[0,2],G[0,3]-G[0,1])*n[0]).sum()>0:p["f"]=p["f"][:,::-1]
    def blade(a,prof,code=METAL,fuller=0.,ridge=1.,edge=.0008,n=8,curve=None,rough=0.):
        """prof: (z, back y, edge y, thickness). Section with bevelled edges; back and edge may be equal for two edges."""
        rows=[];z=[q[0] for q in prof];zz=np.unique(np.concatenate([np.linspace(z[0],z[-1],max(20,int((z[-1]-z[0])/.02))),z]));Q=np.array(prof)
        us=np.array([-1,-.72,-.30,0,.30,.72,1.]);
        for q in zz:
            b,e,t=(np.interp(q,z,Q[:,k]) for k in (1,2,3));y=(b+e)/2+us*(b-e)/2;h=t/2*np.array([0,.62,1-fuller*.4,1-fuller,1-fuller*.4,.62,0])*(1 if ridge else 1)+edge/2
            if rough:y=y+a.r.normal(0,rough,7);h=h*(1+a.r.normal(0,.12,7))
            up=np.stack([h,y,np.full(7,q)],-1);dn=np.stack([-h[::-1],y[::-1],np.full(7,q)],-1);rows.append(np.concatenate([up,dn,up[:1]]))
        P=np.array(rows);
        if curve is not None:P=curve(P)
        P=np.concatenate([P[:1].mean(1,keepdims=True).repeat(15,1),P,P[-1:].mean(1,keepdims=True).repeat(15,1)]);w=np.concatenate([[1],np.zeros(len(P)-2),[1]]);p=a.pc.grid(P,code=code);return p
    def head(a,lines,th,code=METAL,m=16):
        """Axe or beak: polylines in (z,y) from the socket to the edge, with a thickness for each."""
        L=[];
        for l in lines:
            l=np.array(l,float);s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(l,axis=0),axis=1))];t=np.linspace(0,s[-1],m);q=np.stack([np.interp(t,s,l[:,k]) for k in range(2)],-1);
            if len(l)>2:q=gaussian_filter(np.concatenate([2*q[:1]-q[3:0:-1],q,2*q[-1:]-q[-2:-5:-1]]),(1.0,0))[3:-3]
            L.append(q)
        L=np.array(L);k=np.linspace(0,len(L)-1,len(L)*5);i=np.minimum(k.astype(int),len(L)-2);f=(k-i)[:,None,None];G=L[i]*(1-f)+L[i+1]*f;T=np.interp(k,range(len(L)),th)
        v=np.linspace(-1,1,m);sec=np.sqrt(np.clip(1-abs(v)**6,0,1));X=T[:,None]/2*(.25+.75*sec[None]);F=np.stack([X,G[...,1],G[...,0]],-1);B=F*[-1,1,1];C=np.concatenate([F,B[:,::-1],F[:,:1]],1);p=a.pc.grid(C,code=code);return p
    def ball(a,c,r,code=METAL,s=(1,1,1),n=16,rough=0.):
        t=np.linspace(-PI/2,PI/2,10);ph=np.arange(n+1)/n*TAU;P=np.stack([np.cos(t)[:,None]*np.cos(ph),np.cos(t)[:,None]*np.sin(ph),np.sin(t)[:,None]*np.ones(n+1)],-1)
        if rough:g=1+a.r.normal(0,rough,P.shape[:2]);g[:,-1]=g[:,0];g[0]=g[0,0];g[-1]=g[-1,0];P=P*g[...,None]
        a.pc.grid(np.array(c)+P*r*np.array(s),code=code)
    def tub(a,pts,r,code=METAL,n=8,smooth_=0,m=0,flat=1.,up=None):
        p=np.array(pts,float)
        if m:s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];t=np.linspace(0,s[-1],m);rr=np.interp(t,s,np.broadcast_to(r,(len(p),)));p=np.stack([np.interp(t,s,p[:,k]) for k in range(3)],-1);r=rr
        if smooth_:p=gaussian_filter(p,(smooth_,0),mode="nearest")
        tube(a.pc,p,r,n,code,flat=flat,up=up)
    def tuft(a,z,r,l=.09,n=60,code=FUR):
        for _ in range(n):
            t=a.r.uniform(0,TAU);d=np.array([np.cos(t),np.sin(t),0]);k=np.linspace(0,1,5);L=l*a.r.uniform(.6,1.1);c=np.array([0,0,z])+d*r+np.outer(k*L*.35,d)+np.outer(-k*L*.8*np.sign(.5),[0,0,1])+np.outer(np.sin(k*2)*.004,np.cross(d,[0,0,1]));sd=np.cross(d,[0,0,1])*.003;w=np.array([1,1,.9,.6,.1])[:,None];p=a.pc.grid(np.stack([c-sd*w,c+sd*w],1),code=code);p["orient"]=False
    def rivet(a,pts,d,r=.004,code=METAL):
        for p in pts:a.ball(p,r,code,(1,1,1),8)
    def save(a,out):
        s=Fake();s.b=Fake();s.b.nj=1;s.b.weights=lambda P,keep=None,**k:np.ones((len(P),1));a.pc.s=s;m=a.pc.mesh(a.name);m["col"][:,3]=1.;m["uv2"][:,0]=1.;raw("%s/arm_%s.glb"%(out,a.name),m);print(a.name,len(m["f"]))
def socket(a,z0,z1,r0,r1,code=METAL):a.rod([(z0,r0*.8),(z0,r0),(z0+.008,r0*1.10),(z0+.018,r0*1.02)]+[(z,np.interp(z,[z0,z1],[r0,r1])) for z in np.linspace(z0+.03,z1,8)]+[(z1,0)],code,16);a.ball((r0*.98,0,z0+.035),.0045)
def leafpoint(a,z0,z1,w,t,shape,code=METAL,**k):
    zz=np.linspace(0,1,len(shape));a.blade([(z0+(z1-z0)*q,w*s,-w*s,t*(1-.6*q**2)) for q,s in zip(zz,shape)],code,**k)
def spear_flint(a):a.shaft(-.78,1.30,.0165,.0145);leafpoint(a,1.27,1.60,.040,.018,[.30,.62,.92,1,.96,.82,.58,.30,.02],STONE,rough=.0016);a.wrap(1.225,1.335,.0155,CORD,.005,.0022,True);a.wrap(-.08,.16,.0165,LEATHER,.016);a.tuft(1.215,.015)
def spear_fire(a):
    z=np.linspace(-.85,1.42,46);a.rod([(-.86,0)]+[(q,.0185*(1+.07*np.sin(q*17)+.05*np.sin(q*41))) for q in z]+[(1.60,.0125),(1.78,.0045),(1.80,0)],WOOD,wob=.003);a.wrap(-.06,.15,.0190,LEATHER,.016);a.wrap(1.32,1.38,.0175,CORD,.005)
    for q in (.35,.7,1.05):a.ball((.014*np.cos(q*9),.014*np.sin(q*9),q),.010,WOOD,(1,1,1.5),10)
def spear_bronze(a):a.shaft(-.80,1.20,.0165,.0145);a.rod([(-.95,0),(-.94,.004),(-.80,.0185),(-.72,.0185),(-.72,.015)],METAL);socket(a,1.14,1.40,.0190,.0095);leafpoint(a,1.30,1.66,.036,.013,[.25,.70,.98,1,.93,.80,.60,.34,.03]);a.rod([(1.30,.0095),(1.50,.0062),(1.63,.001)],METAL,10);a.wrap(-.12,.12,.0168,LEATHER,.016)
def spear_iron(a):a.shaft(-.85,1.24,.0165,.0145);a.rod([(-.99,0),(-.97,.005),(-.85,.018),(-.78,.018),(-.78,.014)],METAL);socket(a,1.18,1.38,.0185,.0085);leafpoint(a,1.34,1.78,.030,.013,[.30,.80,1,.97,.90,.80,.66,.44,.03]);a.wrap(-.12,.12,.0168,LEATHER,.016)
def javelin(a,dx=0,dy=0,wrapit=True):
    f=len(a.pc.parts);a.shaft(-.55,.86,.0125,.0115);a.rod([(.80,.0135),(.82,.0145),(.90,.0095),(1.08,.0048)],METAL,10);a.blade([(1.06,.004,-.004,.008),(1.10,.013,-.013,.008),(1.18,.001,-.001,.004)])
    if wrapit:a.wrap(-.05,.09,.0128,LEATHER,.010)
    for p in a.pc.parts[f:]:p["P"]=p["P"]+[dx,dy,0]
def javelin_bundle(a):
    for o in ((0,0),(.027,.02),(-.022,.026)):javelin(a,*o,False)
    a.wrap(-.04,.04,.036,LEATHER,.02,y=.015)
def club_wood(a):
    z=np.linspace(-.10,.66,40);a.rod([(-.115,0),(-.112,.014)]+[(q,np.interp(q,[-.1,.2,.42,.58,.66],[.017,.021,.034,.046,.036])*(1+.05*np.sin(q*37))) for q in z]+[(.685,.020),(.690,0)],WOOD,18,rough=.02)
    for i in range(9):t=i*2.4;q=.34+i*.036;r=np.interp(q,[.3,.42,.58,.66],[.026,.034,.045,.036]);a.ball((r*np.cos(t),r*np.sin(t),q),.0145,WOOD,(1,1,1.1),10,.05)
    a.wrap(-.09,.10,.0185,LEATHER,.015);a.wrap(.105,.135,.0205,CORD,.005)
def mace_stone(a):
    a.shaft(-.10,.63,.0155,.0175);a.wrap(-.09,.11,.0160,LEATHER,.015);n=28;t=np.linspace(0,TAU,n+1);P=[]
    for u in np.linspace(0,TAU,19):P.append(np.stack([(.046+.029*np.cos(u))*np.cos(t),(.046+.029*np.cos(u))*np.sin(t),np.full(n+1,.55+.034*np.sin(u))],-1))
    p=a.pc.grid(np.array(P),code=STONE);p["orient"]=False
    a.wrap(.465,.515,.0178,CORD,.005,.003,True);a.wrap(.585,.62,.0178,CORD,.005,.003)
def axe_stone(a):
    z=np.linspace(-.10,.66,30);a.rod([(-.115,0),(-.11,.016)]+[(q,np.interp(q,[-.1,.35,.50,.60,.66],[.0165,.018,.027,.029,.022])) for q in z]+[(.675,0)],WOOD,16,wob=.002);v=np.linspace(0,1,14);P=[];t=np.arange(19)/18*TAU
    for y,w,h in ((.075,.004,.006),(.072,.012,.016),(.05,.017,.022),(.0,.021,.029),(-.06,.021,.035),(-.115,.016,.041),(-.150,.007,.044),(-.162,.0006,.042)):P.append(np.stack([w*np.cos(t),np.full(19,y)-.010*(1-np.sin(t)**2)*0-(.010*np.cos(t*2)*0)+.012*np.sin(t)**2*(y<-.1),.545+h*np.sin(t)],-1))
    a.pc.grid(np.array(P),code=STONE);a.wrap(.455,.505,.0265,CORD,.006,.0034,True);a.wrap(.585,.625,.0275,CORD,.006,.0034,True);a.wrap(-.09,.12,.0172,LEATHER,.016)
    for s in (1,-1):a.tub([(s*.020,.02,.48),(s*.030,-.028,.545),(s*.020,.02,.61)],.0036,CORD,m=12,smooth_=1)
def knife_flint(a):
    z=np.linspace(-.115,.05,14);a.rod([(-.125,0),(-.12,.014)]+[(q,.0155+.0025*np.sin(q*40)) for q in z]+[(.055,0)],BONE,14,sq=.8);a.wrap(.005,.060,.0158,CORD,.0048,.0024,True);leafpoint(a,.04,.27,.024,.013,[.5,.85,1,.98,.90,.74,.48,.03],STONE,rough=.0012)
def sling(a):
    for s in (1,-1):a.tub([(0,0,0),(.010*s,0,.16),(.022*s,0,.34),(.034*s,.0,.46)],.0030,CORD,m=24,smooth_=1)
    t=np.linspace(0,1,9);G=np.array([np.stack([.036*np.cos(q)*np.ones(9)*(1-.0*t),-.026*np.sin(PI*t)*np.sin(q)*0-.024*np.sin(q)*np.sin(PI*(.12+.76*t)),.45+t*.10],-1) for q in np.linspace(0,PI,11)]);p=a.pc.grid(G,code=LEATHER);p["orient"]=False;a.ball((0,.004,.50),.025,STONE,(1,.9,1.15),14,.03);a.ball((0,0,0),.012,CORD)
def limbs(a,half,bend,recurve,t0,t1,w0,w1,code,nock=BONE,reflex=0.):
    ys=np.linspace(-half,half,61);u=abs(ys)/half;z=-bend*u**2+recurve*np.maximum(0,(u-.72)/.28)**2+reflex*np.exp(-(u/.16)**2);c=np.stack([0*ys,ys,z],-1);tn=np.gradient(c,axis=0);tn/=np.linalg.norm(tn,axis=1,keepdims=True);nm=np.cross([1,0,0],tn);w=np.interp(u,[0,.10,.22,1],[w0*.82,w0*.86,w0,w1]);t=np.interp(u,[0,.10,.22,1],[t0*1.25,t0*1.15,t0,t1]);a_=np.arange(13)/12*TAU;P=c[:,None]+np.array([1,0,0])*(np.cos(a_)[None]*w[:,None])[...,None]+nm[:,None]*(np.sin(a_)[None]*t[:,None])[...,None];a.pc.grid(P,code=code)
    for s in (0,-1):a.tub([c[s]-tn[s]*(.03 if s else -.03),c[s],c[s]+tn[s]*(.016 if s else -.016)],[w1*1.25,w1*1.5,w1*.5],nock);a.tub([c[s]-[.008,0,0],c[s]+[.008,0,0]],.0028,CORD)
    return c
def ywrap(a,y0,y1,r,code,w=.012):
    f=len(a.pc.parts);a.wrap(y0,y1,r,code,w)
    for p in a.pc.parts[f:]:p["P"]=p["P"][...,[0,2,1]];p["f"]=p["f"][:,::-1]
def bow_self(a):limbs(a,.82,.16,0,.0120,.0068,.0145,.0068,WOOD);ywrap(a,-.065,.065,.0165,LEATHER);[ywrap(a,y,y+.02,.0150,CORD,.004) for y in (-.40,.38)]
def bow_composite(a):limbs(a,.62,.13,.11,.0110,.0070,.0185,.0085,LEATHER,BONE,.02);ywrap(a,-.06,.06,.0190,CORD,.006);[ywrap(a,y,y+.03,.0195,CORD,.005) for y in (-.30,-.17,.14,.27)]
def bow_long(a):limbs(a,.95,.17,0,.0145,.0070,.0150,.0070,WOOD);ywrap(a,-.06,.06,.0185,LEATHER)
def grip(a,l,r=.0135,sq=.75,code=LEATHER,cord=True):
    a.rod([(-l,r*.9),(-l*.6,r*1.05),(-l*.45,r*1.12),(-l*.2,r*1.02),(.045,r*.95)],WOOD if code==LEATHER else code,14,sq=sq)
    if code==LEATHER:a.wrap(-l+.004,.045,r*1.0,LEATHER,.009,.0022)
def sword_leaf(a):
    a.rod([(-.125,0),(-.124,.020),(-.118,.023),(-.112,.020),(-.110,.010)],METAL,20);a.rod([(-.112,.0115),(-.06,.0145),(-.035,.0125),(.0,.0145),(.04,.0125),(.055,.016)],METAL,16,sq=1.25);[a.rod([(z,.0150),(z+.003,.0165),(z+.006,.0150)],METAL,16,sq=1.2) for z in (-.085,-.045,-.005)]
    a.head([[(.050,-.040),(.050,0),(.050,.040)],[(.078,-.034),(.070,0),(.078,.034)]],[.020,.012]);a.blade([(.06,.022,-.022,.012),(.12,.016,-.016,.011),(.30,.019,-.019,.010),(.46,.0265,-.0265,.009),(.56,.022,-.022,.008),(.66,.0005,-.0005,.004)],fuller=-.35);a.rivet([(s*.010,y,.060) for s in (1,-1) for y in (-.024,.024)],None,.0036)
def khopesh(a):
    a.rod([(-.125,0),(-.123,.018),(-.112,.020),(-.10,.013),(-.05,.0145),(.02,.0125),(.07,.015)],WOOD,14,sq=1.2);a.rod([(-.128,0),(-.126,.017),(-.116,.0205),(-.112,.014)],METAL,16);a.wrap(.05,.078,.0145,CORD,.005);a.blade([(.06,.011,-.011,.013),(.26,.010,-.010,.012)],fuller=-.2)
    s=np.linspace(0,1,26);cx=.25+.36*s-.030*s**4;cy=.004+.050*np.sin(s*2.6)-.105*s**2.6;d=np.stack([np.gradient(cx),np.gradient(cy)],-1);d/=np.linalg.norm(d,axis=1,keepdims=True);nn=np.stack([-d[:,1],d[:,0]],-1);nn[nn[:,1]>0]*=-1;w=np.interp(s,[0,.12,.55,.85,1],[.012,.020,.026,.020,.004])[:,None];c=np.stack([cx,cy],-1);a.head([c-nn*w*.75,c,c+nn*w*1.15],[.0070,.0085,.0008],m=26)
def mace_bronze(a):
    a.shaft(-.10,.53,.0150,.0165);a.wrap(-.09,.10,.0155,LEATHER,.014);a.rod([(.50,.019),(.505,.022),(.515,.021),(.52,.030),(.545,.043),(.58,.050),(.615,.043),(.64,.026),(.655,.012),(.665,0)],METAL,24)
    for k in range(3):
        for i in range(7):t=(i+.5*(k%2))/7*TAU;q=.548+k*.032;r=[.044,.050,.043][k];a.ball((r*np.cos(t),r*np.sin(t),q),.0125,METAL,(1,1,1),10)
def axe_bronze(a):
    a.shaft(-.10,.63,.0155,.0175);a.wrap(-.09,.12,.0160,LEATHER,.015);a.rod([(.475,.021),(.480,.0245),(.49,.0235),(.57,.0235),(.58,.0245),(.585,.021)],METAL,18);s=np.linspace(-1,1,17);a.head([np.stack([.53+.040*s,0*s-.016],-1),np.stack([.53+.034*s,0*s-.060],-1),np.stack([.53+.050*s,0*s-.110],-1),np.stack([.53+.112*s,-.172+.040*s**2],-1)],[.026,.016,.010,.0008],m=20);a.head([np.stack([.53+.026*s,0*s+.016],-1),np.stack([.53+.016*s,0*s+.055],-1)],[.022,.010]);a.rivet([(sg*.0245,0,.53) for sg in (1,-1)],None,.005)
def gladius(a):
    a.ball((0,0,-.118),.026,WOOD,(1,1,.85),18);a.ball((0,0,-.140),.005);a.rod([(-.098,.0125),(-.080,.0155),(-.066,.0125),(-.050,.0155),(-.034,.0125),(-.018,.0155),(.0,.0125),(.030,.016)],BONE,14,sq=1.1);a.rod([(.028,.018),(.030,.030),(.050,.034),(.062,.032),(.064,.018)],WOOD,20,sq=1.15);a.rod([(.063,.020),(.064,.030),(.068,.030),(.069,.016)],METAL,20,sq=1.15);a.blade([(.066,.0245,-.0245,.011),(.20,.0215,-.0215,.010),(.42,.0235,-.0235,.009),(.50,.0225,-.0225,.008),(.60,.0005,-.0005,.004)],fuller=-.25)
def spatha(a):
    a.rod([(-.128,.012),(-.126,.020),(-.112,.022),(-.108,.012)],METAL,14,sq=1.7);a.rod([(-.110,.0115),(-.055,.0145),(.045,.0125)],BONE,14,sq=1.15);[a.rod([(z,.0135),(z+.004,.0155),(z+.008,.0135)],METAL,14,sq=1.2) for z in (-.095,-.058,-.02,.018)];a.rod([(.044,.014),(.046,.0215),(.062,.0225),(.066,.013)],METAL,14,sq=2.0);a.blade([(.064,.0230,-.0230,.010),(.40,.0215,-.0215,.009),(.70,.0195,-.0195,.008),(.80,.014,-.014,.007),(.86,.0005,-.0005,.003)],fuller=.45)
def seax(a):
    a.rod([(-.13,0),(-.128,.013),(-.115,.0165),(-.05,.0145),(.02,.0135),(.045,.015)],BONE,14,sq=1.2);[a.rod([(z,.0150),(z+.004,.0168),(z+.008,.0150)],METAL,14,sq=1.2) for z in (-.108,.034)];a.blade([(.045,.015,-.020,.010),(.24,.019,-.026,.009),(.33,.016,-.027,.008),(.43,-.022,-.024,.003)],fuller=.15)
def arming_sword(a):
    a.rod([(-.150,0),(-.148,.006),(-.146,.010)],METAL);q=[(-.012,.018),(-.009,.0255),(0,.0275),(.009,.0255),(.012,.018)];t=np.arange(25)/24*TAU;a.pc.grid(np.array([np.stack([np.full(25,-.0125),0*t,-.122+0*t],-1)]+[np.stack([np.full(25,x),r*np.cos(t),-.122+r*np.sin(t)],-1) for x,r in q]+[np.stack([np.full(25,.0125),0*t,-.122+0*t],-1)]),code=METAL);grip(a,.098)
    y=np.linspace(-.105,.105,15);a.tub(np.stack([0*y,y,.055+.35*y**2],-1),np.interp(abs(y),[0,.08,.105],[.0085,.0068,.0085]),METAL,10);a.blade([(.055,.0255,-.0255,.011),(.30,.0225,-.0225,.010),(.60,.0180,-.0180,.0085),(.82,.0120,-.0120,.007),(.93,.0005,-.0005,.003)],fuller=.42)
def falchion(a):
    a.rod([(-.142,0),(-.140,.018),(-.128,.024),(-.112,.018),(-.106,.010)],METAL,18);grip(a,.106);y=np.linspace(-.085,.085,11);a.tub(np.stack([0*y,y,.052-.0*y],-1),np.interp(abs(y),[0,.07,.085],[.0082,.0065,.0085]),METAL,10);a.blade([(.052,.0180,-.0230,.010),(.35,.0190,-.0300,.008),(.58,.0200,-.0460,.0065),(.70,.0150,-.0480,.0055),(.80,-.0180,-.0200,.002)],fuller=.10)
def axe_bearded(a):
    a.shaft(-.10,.79,.0160,.0175);a.wrap(-.09,.12,.0165,LEATHER,.015);a.rod([(.655,.020),(.66,.0235),(.735,.0235),(.74,.020)],METAL,16);s=np.linspace(0,1,14);a.head([np.stack([.662+.072*s,0*s-.012],-1),np.stack([.655+.078*s,0*s-.055],-1),np.stack([.575+.170*s,-.110-.004*np.sin(s*PI)],-1),np.stack([.500+.275*s,-.162-.024*np.sin(s*PI)],-1)],[.030,.014,.009,.0008],m=20);a.head([np.stack([.67+.055*s,0*s+.012],-1),np.stack([.672+.050*s,0*s+.034],-1)],[.030,.026])
def pole(a,z0,z1,r=.0175,butt=.08):a.shaft(z0,z1,r,r*.92);a.rod([(z0-butt,0),(z0-butt+.01,.004),(z0,r*1.12),(z0+.06,r*1.10),(z0+.06,r*.9)],METAL)
def langets(a,z0,z1,r=.018):
    for s in (1,-1):p=a.rod([(z0,.001),(z0+.01,.0075),(z1,.0085)],METAL,8,sq=.4);p["P"]=p["P"][...,[1,0,2]]+[s*r,0,0];a.rivet([(s*(r+.002),0,z) for z in np.linspace(z0+.04,z1-.03,4)],None,.0042)
def halberd(a):
    pole(a,-1.,1.60);langets(a,1.02,1.32);a.rod([(1.29,.020),(1.295,.0245),(1.58,.0235),(1.60,.016)],METAL,8);s=np.linspace(0,1,14);a.head([np.stack([1.33+.22*s,0*s-.014],-1),np.stack([1.335+.21*s,0*s-.08],-1),np.stack([1.275+.31*s,-.205+.045*s],-1)],[.020,.010,.0008],m=20);a.head([[(1.40,.014),(1.47,.014),(1.52,.014)],[(1.45,.07),(1.485,.075),(1.515,.07)],[(1.555,.150),(1.56,.152),(1.565,.150)]],[.018,.011,.002],m=8);a.blade([(1.58,.014,-.014,.016),(1.64,.017,-.017,.014),(1.96,.0008,-.0008,.004)],fuller=-.6)
def bill(a):
    pole(a,-1.,1.50);langets(a,.98,1.30);a.rod([(1.28,.019),(1.285,.0235),(1.40,.0215),(1.44,.012)],METAL,14);s=np.linspace(0,1,18);b=np.stack([1.40+.32*s,.012+.03*s],-1);e=np.stack([1.40+.40*s,-.012-.105*np.sin(s*2.5)+.045*s**3],-1);a.head([b,b*.5+e*.5,e],[.013,.010,.0008],m=22);a.head([[(1.46,.012),(1.50,.012)],[(1.50,.10),(1.505,.10)]],[.014,.002],m=6);a.blade([(1.66,.016,-.012,.010),(1.90,.003,.001,.003)])
def poleaxe(a):
    pole(a,-.90,1.08,.0180,.10);langets(a,.72,1.0,.0185);a.rod([(.99,.021),(.995,.026),(1.14,.026),(1.16,.015)],METAL,8);s=np.linspace(0,1,12);a.head([np.stack([1.03+.085*s,0*s-.018],-1),np.stack([1.035+.075*s,0*s-.06],-1),np.stack([.985+.17*s,-.135-.018*np.sin(s*PI)],-1)],[.026,.013,.0008],m=18);p=a.rod([(.018,.020),(.06,.017),(.075,.023),(.098,.024),(.100,.0)],METAL,8);p["P"]=p["P"][...,[0,2,1]]+[0,0,1.072];p["f"]=p["f"][:,::-1]
    for i in (-1,1):
        for k in (-1,1):a.rod([(0,.007),(.012,.0005)],METAL,4);q=a.pc.parts[-1];q["P"]=q["P"][...,[0,2,1]]+[i*.010,.098,1.072+k*.010]
    a.blade([(1.14,.012,-.012,.020),(1.40,.0008,-.0008,.003)],fuller=-.7);a.rod([(.655,.018),(.657,.040),(.661,.040),(.663,.018)],METAL,20)
def mace_flanged(a):
    a.rod([(-.135,0),(-.132,.014),(-.12,.020),(-.108,.014)],METAL,16);a.rod([(-.11,.0125),(.10,.0125),(.104,.018),(.110,.018),(.114,.0125),(.46,.0130),(.62,.0150),(.64,.013),(.665,.006),(.675,0)],METAL,16);a.wrap(-.10,.10,.0128,LEATHER,.011)
    for i in range(7):
        t=i/7*TAU;f=len(a.pc.parts);a.head([[(.455,-.012),(.54,-.012),(.62,-.012)],[(.475,-.040),(.535,-.055),(.60,-.044)],[(.490,-.050),(.538,-.068),(.590,-.054)]],[.0075,.0060,.0020],m=10);p=a.pc.parts[-1];c,s=np.cos(t),np.sin(t);p["P"]=np.stack([p["P"][...,0]*c-p["P"][...,1]*s,p["P"][...,0]*s+p["P"][...,1]*c,p["P"][...,2]],-1)
def warhammer(a):
    a.shaft(-.12,.66,.0150,.0155);a.wrap(-.10,.10,.0155,LEATHER,.013);langets(a,.36,.60,.0155);a.rod([(-.135,0),(-.132,.017),(-.12,.019),(-.112,.014)],METAL);a.rod([(.595,.018),(.60,.023),(.675,.022),(.69,.012)],METAL,8);p=a.rod([(.015,.018),(.055,.014),(.068,.021),(.098,.022),(.100,0)],METAL,8);p["P"]=p["P"][...,[0,2,1]]*[1,-1,1]+[0,0,.64];a.head([[(.622,.012),(.660,.012)],[(.622,.07),(.642,.07)],[(.592,.150),(.595,.150)]],[.026,.016,.002],m=8);a.blade([(.68,.009,-.009,.018),(.80,.0006,-.0006,.002)],fuller=-.7)
def throw_stone(a):a.ball((0,0,.02),.052,STONE,(1,.85,1.15),20,.03)
def arrow(a):
    a.rod([(-.02,.0032),(-.018,.0046),(.0,.0042),(.70,.0042)],WOOD,8);a.wrap(.66,.70,.0043,CORD,.004,.001);a.blade([(.69,.004,-.004,.006),(.71,.0095,-.0095,.005),(.77,.0004,-.0004,.002)])
    for i in range(3):
        t=i/3*TAU;d=np.array([np.cos(t),np.sin(t),0]);z=np.array([.012,.03,.10,.145]);h=np.array([.004,.016,.013,.003]);G=np.stack([np.stack([d*.004+[0,0,q] for q in z]),np.stack([d*(.004+k)+[0,0,q-.012] for q,k in zip(z,h)])],1);p=a.pc.grid(G,code=CLOTH);p["orient"]=False
def crossbow(a):
    def box(z0,z1,w0,h0,w1,h1,y0,y1,code=WOOD):
        t=np.arange(17)/16*TAU;sq=lambda v:np.sign(v)*abs(v)**.35;P=[]
        for q,k in ((0,0),(0,1),(.25,1),(.5,1),(.75,1),(1,1),(1,0)):P.append(np.stack([k*sq(np.cos(t))*(w0+(w1-w0)*q)/2,y0+(y1-y0)*q+k*sq(np.sin(t))*(h0+(h1-h0)*q)/2,np.full(17,z0+(z1-z0)*q)],-1))
        a.pc.grid(np.array(P),code=code)
    box(-.42,.27,.034,.050,.040,.042,-.030,0.);x=np.linspace(-.34,.34,31);u=abs(x)/.34;c=np.stack([x,0*x+.004,.255-.115*u**2.0],-1);w=np.interp(u,[0,1],[.017,.008]);G=[]
    t=np.arange(13)/12*TAU;tn=np.gradient(c,axis=0);tn/=np.linalg.norm(tn,axis=1,keepdims=True);nm=np.cross([0,1,0],tn);a.pc.grid(c[:,None]+np.array([0,1,0])*(np.sin(t)[None]*w[:,None])[...,None]+nm[:,None]*(np.cos(t)[None]*w[:,None]*.45)[...,None],code=METAL)
    for q in np.linspace(-.026,.026,7):a.tub([(-.022,q*.6,.235),(0,q*.6+.004,.272),(.022,q*.6,.235)],.0030,CORD,6,1,10)
    a.tub([(-.34,.006,.142),(0,.024,.03),(.34,.006,.142)],.0022,CORD);a.ball((0,.022,.022),.0125,BONE,(1.1,.9,.9),14);a.tub([(-.045,0,.265),(-.055,0,.33),(-.03,0,.385),(.03,0,.385),(.055,0,.33),(.045,0,.265)],.0055,METAL,8,1.5,30);a.tub([(0,-.022,-.0),(0,-.055,-.05),(0,-.060,-.16),(0,-.056,-.20)],.0048,METAL,8,1.5,24);a.rod([(.03,.0042),(.29,.0042)],WOOD,8);q=a.pc.parts[-1];q["P"]=q["P"]+[0,.026,0];a.rod([(.28,.005),(.29,.0075),(.33,.0005)],METAL,4);q=a.pc.parts[-1];q["P"]=q["P"]+[0,.026,0]
def lance(a):
    a.shaft(-.90,-.12,.024,.027);a.shaft(.10,2.55,.029,.0155);a.shaft(-.13,.12,.0175,.0175);a.wrap(-.11,.09,.018,LEATHER,.016);a.rod([(.10,.030),(.115,.090),(.12,.092),(.16,.066),(.24,.042),(.36,.031)],METAL,28);a.rod([(-1.0,0),(-.99,.006),(-.90,.026),(-.84,.026)],METAL);socket(a,2.50,2.64,.0185,.010);a.blade([(2.62,.010,-.010,.012),(2.66,.018,-.018,.011),(2.80,.0006,-.0006,.003)])
    z=np.linspace(2.18,2.46,15);x=np.linspace(0,1,16);G=np.array([np.stack([.010*np.sin(x*6+q*4)*x,.017+.34*x*(1-.15*x),2.32+(q-2.32)*(1-.55*x)+0*x],-1) for q in z]);p=a.pc.grid(G,code=CLOTH);p["orient"]=False
# ------------------------------------------------------------------ shields: face +Z, y up
def board(a,out,curve,rim=METAL,face=STONE,thick=.010,boss=None,rimr=.0055,back=True,n=72,rings=16,rimcode=None):
    """out(angle)->(x,y) outline; curve(x,y)->z."""
    t=np.arange(n+1)/n*TAU;O=np.stack(out(t),-1);R=np.linspace(0,1,rings)[:,None,None];XY=O[None]*R;Z=curve(XY[...,0],XY[...,1]);F=np.concatenate([XY,Z[...,None]],-1);U=XY[...,0];V=-XY[...,1];p=a.pc.grid(F,U=U,V=V,code=face,ao=np.broadcast_to(np.interp(R[:,:,0],[0,.9,1],[1,1,.75]),U.shape));p["orient"]=False
    if np.cross(F[2,0]-F[1,0],F[1,1]-F[1,0])[2]<0:p["f"]=p["f"][:,::-1]
    B=F-[0,0,thick];q=a.pc.grid(B,U=V*1.,V=U*1.,code=WOOD,ao=.8);q["orient"]=False;q["f"]=p["f"][:,::-1].copy()
    e=np.concatenate([O,curve(O[:,0],O[:,1])[:,None]-thick/2],1);tube(a.pc,e,rimr,8,rimcode if rimcode is not None else rim)
    if boss:
        r,h=boss;q=np.linspace(0,1,10);prof=[(0,h)]+[(r*np.sin(k*PI/2),h*np.cos(k*PI/2)+.004) for k in q[1:]]+[(r*1.38,.005),(r*1.40,.001)];z0=float(curve(np.array(0.),np.array(0.)));P=np.array([np.stack([k*np.cos(t),k*np.sin(t),z0+z+0*t],-1) for k,z in prof]);b=a.pc.grid(P,code=METAL);b["orient"]=False
        if np.cross(P[2,0]-P[1,0],P[1,1]-P[1,0])[2]<0:b["f"]=b["f"][:,::-1]
        for i in range(6):c=i/6*TAU;a.ball((r*1.2*np.cos(c),r*1.2*np.sin(c),z0+.005),.0052,METAL,(1,1,.7),10)
    # grip and arm strap
    zb=float(curve(np.array(.0),np.array(0.)))-thick;a.tub([(-.02,-.085,zb),(-.0,-.05,zb-.035),(0,.05,zb-.035),(-.02,.085,zb)],.010,LEATHER,8,1.5,20,flat=.6)
S_DOME=lambda d,r:(lambda x,y:d*(1-(x*x+y*y)/(r*r)))
def shield_round(a,r=.40):board(a,lambda t:(r*np.cos(t),r*np.sin(t)),S_DOME(.030,r),boss=(.068,.055),rimcode=LEATHER,rimr=.007)
def shield_bronze(a,r=.40):
    c=lambda x,y:(lambda q:.045*(1-q**2)+sum(.007*np.exp(-((q-k)/.022)**2) for k in (.42,.66,.90)))(np.sqrt(x*x+y*y)/r);board(a,lambda t:(r*np.cos(t),r*np.sin(t)),c,face=METAL,boss=(.060,.050),rings=64)
    for k,m in ((.54,22),(.78,34)):
        for i in range(m):t=i/m*TAU;x,y=k*r*np.cos(t),k*r*np.sin(t);a.ball((x,y,float(c(np.array(x),np.array(y)))),.0085,METAL,(1,1,.6),10)
def shield_hide(a):
    def out(t):x=.33*np.cos(t);y=.52*np.sin(t);w=1-.22*np.exp(-(y/.17)**2);return x*w*(1+.10*(abs(np.sin(t))>.6)),y
    board(a,out,lambda x,y:.05*(1-(x/.36)**2)+.02*(1-(y/.55)**2),rimcode=LEATHER,face=STONE,rimr=.009)
    for s in np.linspace(-.42,.42,11):a.tub([(-.012,s-.012,.071-.02*(s/.55)**2),(.012,s+.012,.071-.02*(s/.55)**2)],.0028,CORD);a.tub([(.012,s-.012,.071-.02*(s/.55)**2),(-.012,s+.012,.071-.02*(s/.55)**2)],.0028,CORD)
def shield_oval(a):
    se=lambda v,p:np.sign(v)*abs(v)**p;c=lambda x,y:.055*(1-(x/.31)**2);board(a,lambda t:(.31*se(np.cos(t),.85),.60*se(np.sin(t),.85)),c,rimcode=METAL,rimr=.005)
    y=np.linspace(-.44,.44,31);w=np.interp(abs(y),[0,.09,.16,.44],[.040,.040,.018,.006]);h=np.interp(abs(y),[0,.09,.16,.44],[.045,.040,.016,.006]);t=np.linspace(0,PI,9);P=np.stack([np.cos(t)[None]*w[:,None],np.broadcast_to(y[:,None],(31,9)),.054+np.sin(t)[None]*h[:,None]],-1);p=a.pc.grid(P,code=WOOD);x=np.linspace(-.13,.13,15);G=np.array([np.stack([x,0*x+q,.056+np.where(abs(x)<.05,.044*np.sqrt(np.clip(1-(x/.052)**2,0,1)),.0)+.003-.055*(x/.31)**2],-1) for q in np.linspace(-.055,.055,5)]);b=a.pc.grid(G,code=METAL);b["orient"]=False;b["f"]=b["f"][:,::-1] if np.cross(G[1,0]-G[0,0],G[0,1]-G[0,0])[2]>0 else b["f"];[a.ball((s*.105,q,.058-.055*(.105/.31)**2),.006,METAL,(1,1,.7),10) for s in (1,-1) for q in (-.035,.035)]
def kite(t,w,top,bot,flat=0.):
    x=w*np.cos(t);y=np.sin(t);yy=np.where(y>0,top*(abs(y)**(1.0 if not flat else .5)),-bot*abs(y));xx=np.where(y>0,x*(1 if not flat else np.minimum(1,1.0/np.maximum(abs(np.cos(t))**.75,.02)*abs(np.cos(t)))),w*np.sign(np.cos(t))*abs(np.cos(t))**1.25*(1));return xx,yy
def shield_kite(a):
    def out(t):y=np.sin(t);c=np.cos(t);return np.where(y>=0,.29*c,.29*np.sign(c)*abs(c)**1.0*(1-.0*y)*np.interp(-y,[0,.5,1],[1,.88,.0])/np.maximum(np.interp(-y,[0,.5,1],[1,np.cos(np.arcsin(.5)),.001]),.001)*np.sqrt(np.clip(1-y*y,0,1))/np.maximum(abs(c),1e-6)*abs(c)),np.where(y>=0,.30*y,.78*y)
    board(a,out,lambda x,y:.070*(1-(x/.30)**2),boss=(.050,.040),rimcode=LEATHER,rimr=.006,n=96)
def shield_heater(a):
    def out(t):
        u=(t/TAU*4)%4;k=np.array([[.28,.12],[.28,.30],[-.28,.30],[-.28,.12]]);x=np.zeros_like(t);y=np.zeros_like(t);s=t/TAU
        P=[(.28,.02),(.285,.15),(.28,.30),(.14,.292),(0,.29),(-.14,.292),(-.28,.30),(-.285,.15),(-.28,.02),(-.245,-.13),(-.16,-.27),(-.07,-.365),(0,-.42),(.07,-.365),(.16,-.27),(.245,-.13),(.28,.02)];P=np.array(P);d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))];d/=d[-1];return np.interp(s,d,P[:,0]),np.interp(s,d,P[:,1])
    board(a,out,lambda x,y:.055*(1-(x/.30)**2),rimcode=LEATHER,rimr=.0055,n=96)
ARMS=[spear_flint,spear_fire,club_wood,mace_stone,axe_stone,knife_flint,sling,bow_self,spear_bronze,axe_bronze,khopesh,mace_bronze,sword_leaf,bow_composite,spear_iron,javelin,javelin_bundle,gladius,spatha,axe_bearded,seax,bow_long,halberd,bill,poleaxe,arming_sword,falchion,mace_flanged,warhammer,crossbow,lance,arrow,throw_stone,shield_round,shield_bronze,shield_hide,shield_oval,shield_kite,shield_heater]
if __name__=="__main__":
    import traceback
    for i,f in enumerate(ARMS):
        if sys.argv[2:] and f.__name__ not in sys.argv[2:]:continue
        try:a=A(f.__name__,i+1);f(a);a.save(sys.argv[1])
        except Exception:print("FAILED",f.__name__);traceback.print_exc()
