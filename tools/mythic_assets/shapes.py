"""How each people differs from a human: sculpting strokes in human measure, then the size and set of every bone."""
import numpy as np
from meshkit import smoothstep
S_=np.array([-1.,1,1])
class Clay:
    """Strokes on a cloud of points; both sides at once unless told otherwise."""
    def __init__(c,P,N,only=None):c.P=P.copy();c.N=N.copy();c.o=P.copy();c.k=np.ones(len(P)) if only is None else only
    def w(c,at,r,hard=2.):r=np.broadcast_to(np.array(r,float),3);d=np.linalg.norm((c.P-np.array(at,float))/r,axis=1);return np.clip(1-d*d,0,1)**hard*c.k
    def _both(c,at,both):at=np.array(at,float);return [(at,np.ones(3))]+([(at*S_,S_)] if both and abs(at[0])>1e-6 else [])
    def move(c,at,r,d,both=True,hard=2.):
        T=0
        for a,s in c._both(at,both):T=T+c.w(a,r,hard)[:,None]*(np.array(d,float)*s)
        c.P=c.P+T
    def grow(c,at,r,g,both=True,hard=2.,pivot=None):
        """Scale about the centre."""
        T=0
        for a,s in c._both(at,both):v=a if pivot is None else np.array(pivot,float)*s;T=T+c.w(a,r,hard)[:,None]*(c.P-v)*(np.broadcast_to(np.array(g,float),3)-1)
        c.P=c.P+T
    def swell(c,at,r,h,both=True,hard=2.):
        T=0
        for a,s in c._both(at,both):T=T+c.w(a,r,hard)[:,None]*c.N*h
        c.P=c.P+T
    def line(c,pts,width,depth,both=True,taper=True):
        """A fold (depth<0) or welt along a path near the skin."""
        T=np.zeros(len(c.P))
        for side in ((1,-1) if both else (1,)):
            p=np.array(pts,float)*[side,1,1];best=np.full(len(c.P),9.);u=np.zeros(len(c.P));L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
            for i in range(len(p)-1):
                a,b=p[i],p[i+1];e=b-a;t=np.clip(((c.P-a)@e)/(e@e),0,1);d=np.linalg.norm(c.P-a-t[:,None]*e,axis=1);q=d<best;best=np.where(q,d,best);u=np.where(q,(L[i]+t*(L[i+1]-L[i]))/L[-1],u)
            T=np.maximum(T,np.exp(-(best/width)**2)*(np.sin(np.clip(u*.9+.05,0,1)*np.pi)**.5 if taper else 1))
        c.P=c.P+c.N*(T*depth*c.k)[:,None]
def stub(c,k=.30):
    """The human ear shrinks to a stump; the people's own ear grows out of it (parts.ear)."""
    for sx in (1,-1):
        root=np.array([.0800*sx,1.688,-.024]);q=c.P-root;ear=smoothstep(-.004,.006,q[:,0]*sx)*(abs(q[:,1])<.045)*(abs(q[:,2])<.045)*c.k;c.P=c.P-(ear*(1-k))[:,None]*q*[1.,.75,.75]
def orc(c):
    # skull: low, sloping back, broad at the ears
    c.move((0,1.790,.055),(.095,.075,.085),(0,-.020,-.034));c.grow((0,1.72,-.03),(.12,.13,.13),(1.08,1.0,1.05))
    # brow like a shelf, meeting above the nose
    c.move((.030,1.722,.092),(.042,.026,.040),(.002,-.007,.017));c.move((0,1.716,.100),(.026,.024,.034),(0,-.008,.013));c.move((.056,1.716,.070),(.026,.024,.032),(.006,-.004,.009))
    c.move((.033,1.698,.084),(.026,.018,.028),(0,.000,-.0065));c.grow((.033,1.698,.082),(.028,.020,.030),(.86,.80,1.))
    # short broad nose
    c.move((0,1.657,.122),(.026,.028,.030),(0,.009,-.017));c.grow((0,1.652,.104),(.036,.024,.034),(1.75,1.05,1.));c.grow((0,1.685,.095),(.022,.030,.026),(1.45,1.,1.));c.move((.017,1.650,.104),(.013,.013,.018),(.004,.003,.003))
    # heavy muzzle, underbite
    c.grow((0,1.590,.045),(.105,.062,.100),(1.34,1.06,1.16),pivot=(0,1.600,.03));c.move((0,1.628,.100),(.050,.024,.040),(0,.001,.011));c.move((0,1.592,.098),(.060,.030,.055),(0,.007,.026));c.move((0,1.570,.085),(.055,.030,.055),(0,-.004,.020));c.move((.062,1.578,.030),(.040,.040,.055),(.012,-.008,.004))
    c.move((.030,1.610,.095),(.018,.016,.030),(.010,-.007,.000));c.move((0,1.604,.110),(.030,.010,.022),(0,.004,.008))
    c.move((.060,1.668,.062),(.032,.026,.036),(.011,.002,.009));c.move((.055,1.640,.055),(.028,.022,.034),(-.004,0,-.005))
    stub(c)
    c.line([(.016,1.672,.112),(.030,1.652,.106),(.041,1.625,.096),(.044,1.600,.088)],.0042,-.0042);c.line([(.006,1.728,.112),(.008,1.716,.114),(.007,1.704,.112)],.0030,-.0034);c.line([(.050,1.690,.070),(.060,1.682,.058),(.066,1.670,.048)],.0030,-.0022)
    for k in range(3):c.line([(0,1.742+.013*k,.106-.008*k),(.022,1.746+.013*k,.102-.008*k),(.045,1.741+.013*k,.085-.008*k)],.0032,-.0024)
    # body: traps, chest, forearms, calves, a thick waist
    c.move((.075,1.535,-.045),(.075,.050,.070),(0,.022,-.004));c.swell((.10,1.330,.060),(.10,.085,.09),.016);c.swell((.215,1.455,-.045),(.085,.080,.090),.017);c.swell((.55,1.455,-.075),(.085,.09,.09),.011);c.swell((.36,1.455,-.075),(.095,.09,.09),.008);c.swell((.114,.40,-.075),(.07,.11,.07),.010);c.swell((.114,.75,-.02),(.10,.14,.10),.012);c.swell((0,1.08,.05),(.17,.13,.13),.012,False);c.swell((.14,1.23,-.05),(.08,.12,.10),.013)
def goblin(c):
    # large round skull, small chin, face all nose and eyes
    c.grow((0,1.76,-.01),(.13,.11,.13),(1.10,1.04,1.06));c.move((0,1.800,.05),(.09,.06,.08),(0,-.006,-.008))
    c.grow((.033,1.698,.082),(.034,.028,.034),(1.42,1.55,1.05));c.move((.033,1.698,.078),(.034,.030,.034),(.006,-.002,.004))
    c.move((.034,1.727,.090),(.036,.018,.032),(.004,.006,.010));c.move((.012,1.716,.104),(.018,.018,.026),(0,-.007,.006));c.move((.060,1.722,.066),(.024,.020,.028),(.006,.011,.0))
    # long hooked nose
    c.move((0,1.672,.120),(.017,.034,.030),(0,.004,.016));c.move((0,1.655,.124),(.017,.024,.026),(0,-.014,.034));c.move((0,1.646,.150),(.014,.018,.022),(0,-.012,.008));c.grow((0,1.652,.104),(.028,.018,.026),(1.35,1.1,1.));c.grow((0,1.690,.098),(.014,.026,.020),(1.10,1.,1.1))
    # wide thin mouth, pointed chin, hollow cheeks
    c.grow((0,1.613,.090),(.050,.018,.040),(1.55,1.0,.96));c.move((.034,1.616,.084),(.020,.016,.024),(.010,.007,-.003));c.move((0,1.572,.085),(.030,.030,.040),(0,-.012,.020));c.move((.055,1.590,.040),(.045,.040,.055),(-.016,.006,-.004));c.move((.050,1.632,.068),(.030,.024,.034),(-.008,0,-.008));c.move((.058,1.664,.066),(.026,.020,.030),(.010,.004,.006))
    stub(c)
    c.line([(.012,1.670,.112),(.027,1.650,.100),(.044,1.622,.084),(.046,1.600,.072)],.0038,-.0040);c.line([(.018,1.683,.098),(.034,1.676,.094),(.052,1.682,.078)],.0028,-.0026);c.line([(.005,1.722,.108),(.006,1.710,.110)],.0028,-.0030)
    for k in range(4):c.line([(0,1.744+.011*k,.104-.006*k),(.020,1.748+.011*k,.100-.006*k),(.044,1.744+.011*k,.084-.007*k)],.0028,-.0020)
    for k in range(3):c.line([(.012+.012*k,1.606-.004*k,.108-.010*k),(.012+.012*k,1.594-.004*k,.104-.010*k)],.0022,-.0014)
    # body: pot belly, knobbly joints
    c.move((0,1.085,.060),(.16,.17,.15),(0,-.012,.042),False,1.5);c.swell((.463,1.455,-.073),(.045,.05,.05),.010);c.swell((.114,.53,-.02),(.05,.055,.06),.012);c.swell((.10,1.33,.06),(.10,.08,.09),-.012);c.swell((.215,1.46,-.05),(.07,.07,.08),-.006)
def troll(c):
    # small flat skull behind a face of brow, nose and jaw
    c.move((0,1.800,.045),(.110,.080,.100),(0,-.034,-.022));c.grow((0,1.74,-.03),(.13,.12,.13),(1.06,1.0,1.08))
    c.move((.030,1.722,.092),(.048,.028,.044),(.003,-.010,.026));c.move((0,1.718,.100),(.030,.024,.036),(0,-.010,.022));c.move((.058,1.716,.068),(.030,.024,.034),(.010,-.007,.014));c.move((.033,1.698,.084),(.026,.018,.028),(0,-.001,-.010));c.grow((.033,1.698,.080),(.028,.020,.030),(.80,.74,1.))
    # big drooping potato of a nose
    c.grow((0,1.660,.115),(.044,.044,.050),(1.75,1.45,1.55),pivot=(0,1.676,.095));c.move((0,1.648,.140),(.036,.034,.045),(0,-.017,.020));c.grow((0,1.690,.098),(.024,.028,.028),(1.6,1.,1.1));c.swell((0,1.640,.155),(.034,.030,.036),.006,False)
    # shovel jaw
    c.grow((0,1.585,.040),(.120,.066,.110),(1.44,1.12,1.22),pivot=(0,1.605,.02));c.move((0,1.590,.095),(.070,.034,.060),(0,.004,.034));c.move((0,1.566,.080),(.065,.034,.060),(0,-.010,.028));c.move((.066,1.578,.020),(.045,.045,.060),(.016,-.010,.006));c.move((.032,1.610,.092),(.020,.018,.030),(.014,-.009,-.002));c.move((0,1.622,.100),(.050,.020,.040),(0,0,.010))
    c.move((.062,1.664,.058),(.034,.028,.038),(.014,-.002,.010))
    stub(c)
    c.line([(.030,1.676,.110),(.044,1.650,.100),(.054,1.618,.088),(.056,1.590,.080)],.0052,-.0056);c.line([(.012,1.726,.118),(.014,1.710,.118)],.0036,-.0044);c.line([(.018,1.682,.104),(.036,1.677,.098),(.054,1.682,.082)],.0036,-.0034)
    for k in range(3):c.line([(0,1.738+.012*k,.112-.012*k),(.026,1.742+.012*k,.106-.012*k),(.050,1.737+.012*k,.088-.012*k)],.0040,-.0034)
    # body: hump, belly, slabs of shoulder and forearm
    c.move((0,1.46,-.13),(.17,.11,.12),(0,.028,-.045),False);c.move((.080,1.53,-.06),(.085,.060,.080),(0,.030,-.010));c.move((0,1.075,.070),(.21,.25,.19),(0,-.022,.080),False,1.5);c.swell((0,1.12,.02),(.24,.22,.22),.024,False,1.5);c.swell((.10,1.325,.060),(.11,.09,.10),.020);c.swell((.22,1.455,-.05),(.10,.09,.10),.024);c.swell((.56,1.455,-.07),(.12,.10,.10),.026);c.swell((.36,1.455,-.07),(.10,.09,.09),.010);c.swell((.114,.40,-.07),(.08,.13,.09),.016);c.swell((.114,.75,-.02),(.11,.15,.11),.018);c.swell((.15,1.0,-.05),(.09,.10,.10),.014)
def orc_woman(c):
    """In the measure of her own body: strong shoulders and thighs, the rest left as it is."""
    c.move((.070,1.500,-.040),(.070,.045,.065),(0,.010,-.002));c.swell((.52,1.418,-.062),(.085,.07,.07),.004);c.swell((.27,1.418,-.055),(.09,.07,.07),.004);c.swell((.111,.72,-.03),(.09,.16,.10),.006);c.swell((.111,.42,-.06),(.06,.10,.07),.005)
def sculpt(kind,human,P,N):
    """The clay on a figure: new points, and the points in the measure of the man's face for ears, teeth and eyes."""
    q=SPECS[kind]
    if human.sex=="male":c=Clay(P,N);q["clay"](c);return c.P,c.P
    H=human.face_to(P,True);c=Clay(H,N,np.full(len(P),q.get("face",.6)));q["clay"](c);c.k=np.ones(len(P));stub(c);b=Clay(P,N);q["body"](b);w=smoothstep(1.475+human.rise,1.560+human.rise,P[:,1])*(np.abs(P[:,0])<.16);return b.P*(1-w[:,None])+human.face_to(c.P)*w[:,None],np.where(w[:,None]>.5,c.P,b.P)
PITCH=lambda a:np.array([[1,0,0],[0,np.cos(np.radians(a)),-np.sin(np.radians(a))],[0,np.sin(np.radians(a)),np.cos(np.radians(a))]])
# size: whole; sx,sy,sz of each bone in the T pose (arms lie along x); lean: degrees a bone is set forward at rest
SPECS={
 "orc":dict(clay=orc,size=1.33,bones=dict(pelvis=(1.20,1.,1.18),spine_01=(1.24,1.0,1.24),spine_02=(1.38,1.0,1.34),spine_03=(1.46,.98,1.36),neck_01=(1.72,.66,1.62),Head=(1.38,1.32,1.38),clavicle=(1.52,1.34,1.42),upperarm=(1.06,1.62,1.62),lowerarm=(1.10,1.84,1.84),hand=(1.56,1.68,1.68),finger=(1.20,1.68,1.68),thigh=(1.36,.84,1.36),calf=(1.46,.84,1.46),foot=(1.52,1.05,1.36),ball=(1.52,1.05,1.24)),lean=dict(spine_02=6,spine_03=14,neck_01=38,Head=1)),
 "orcwoman":dict(clay=orc,body=orc_woman,face=.68,size=1.33,bones=dict(pelvis=(1.14,1.,1.16),spine_01=(1.12,1.0,1.14),spine_02=(1.24,1.0,1.20),spine_03=(1.38,.98,1.26),neck_01=(1.38,.76,1.34),Head=(1.26,1.24,1.28),clavicle=(1.56,1.18,1.26),upperarm=(1.12,1.52,1.52),lowerarm=(1.14,1.62,1.62),hand=(1.38,1.48,1.48),finger=(1.18,1.44,1.44),thigh=(1.18,.881,1.20),calf=(1.30,.825,1.30),foot=(1.34,1.27,1.28),ball=(1.34,1.10,1.20)),lean=dict(spine_02=6,spine_03=14,neck_01=38,Head=1)),
 "goblin":dict(clay=goblin,size=.80,bones=dict(pelvis=(.94,.94,1.0),spine_01=(.98,.92,1.06),spine_02=(1.0,.90,1.06),spine_03=(1.02,.88,1.02),neck_01=(.98,.80,.98),Head=(1.96,1.84,1.94),clavicle=(.96,.98,1.0),upperarm=(1.04,.92,.92),lowerarm=(1.14,1.06,1.06),hand=(1.58,1.46,1.46),finger=(1.56,1.30,1.30),thigh=(.96,.64,.96),calf=(1.0,.70,1.0),foot=(1.62,1.0,1.60),ball=(1.70,1.0,1.66)),lean=dict(spine_02=9,spine_03=20,neck_01=50,Head=0)),
 "troll":dict(clay=troll,size=2.30,bones=dict(pelvis=(1.44,.94,1.40),spine_01=(1.54,1.02,1.48),spine_02=(1.60,1.04,1.48),spine_03=(1.66,1.0,1.50),neck_01=(1.80,.50,1.66),Head=(1.42,1.34,1.42),clavicle=(1.56,1.50,1.56),upperarm=(1.16,1.66,1.66),lowerarm=(1.24,2.0,2.0),hand=(1.80,1.98,1.98),finger=(1.26,1.98,1.98),thigh=(1.66,.72,1.66),calf=(1.86,.72,1.86),foot=(1.92,1.10,1.62),ball=(1.92,1.10,1.50)),lean=dict(spine_02=10,spine_03=23,neck_01=60,Head=5)),
}
def of_bone(table,name,default):
    base=name.rsplit("_",1)[0] if name.endswith(("_l","_r")) else name
    if base.split("_")[0] in ("index","middle","ring","pinky","thumb"):base="finger"
    if base=="ball_leaf":base="ball"
    return table.get(base,default)
class Carry:
    """Moves points of the human figure to the other people's frame by the weights of its bones."""
    def __init__(s,human,kind):
        q=SPECS[kind];n=len(human.names);s.S=np.array([of_bone(q["bones"],b,(1,1,1)) for b in human.names],float)*q["size"];s.S[human.id["root"]]=q["size"];s.R=np.zeros((n,3,3));s.at=np.zeros((n,3));s.old=human.at
        for i,b in enumerate(human.names):
            p=human.parent[i];lean=q["lean"].get(b);s.R[i]=PITCH(lean) if lean is not None else (np.eye(3) if p<0 or b in("pelvis",) or b.startswith(("clavicle","thigh")) else s.R[p])
            if b=="spine_01":s.R[i]=np.eye(3)
            s.at[i]=human.at[i]*s.S[i] if p<0 else s.at[p]+s.R[p]@(s.S[p]*(human.at[i]-human.at[p]))
        # soles on the ground
        f=human.id["foot_l"];need=human.at[f][1]*s.S[f][1]-s.at[f][1];s.at[1:,1]+=need
    def __call__(s,P,W):
        out=np.zeros_like(P)
        for i in np.nonzero(W.sum(0)>1e-6)[0]:q=W[:,i]>1e-6;out[q]+=W[q,i:i+1]*(s.at[i]+((P[q]-s.old[i])*s.S[i])@s.R[i].T)
        return out/np.maximum(W.sum(1,keepdims=True),1e-9)
