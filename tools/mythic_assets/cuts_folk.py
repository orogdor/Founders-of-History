"""Cuts of the orcs, goblins and trolls, laid on the human figure like the rest of the wardrobe; dress.py carries them to their wearers.
Codes: 0 cloth, 1 second cloth, 2 leather, 3 metal, 4 fur, 5 bone, 6 wood, 7 cord."""
import sys,os
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,os.path.join(HERE,"..","heritage","attire"));sys.path.insert(0,HERE)
from loft import *
from cuts import *
import cuts as C,armour as R,gear as G
from drape import drape
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d
CLOTH0,CLOTH1,LEATHER,METAL,FUR,BONE,WOOD,CORD=range(8)
def attach(pc,make,M,at_,W,seed=1):
    """A loose thing (skull, pot, horn) made in its own space and hung on one bone. M: columns are its axes."""
    a=G.A("t",seed);make(a);M=np.array(M,float).T if np.shape(M)==(3,3) else np.eye(3)*M
    for p in a.pc.parts:p["P"]=p["P"]@M.T+np.array(at_,float);p["W"]=W;pc.parts.append(p)
def frame(z,up=(0,1,0),k=1.):
    z=np.array(z,float);z/=np.linalg.norm(z);x=np.cross(up,z);x/=np.linalg.norm(x);return np.array([x,np.cross(z,x),z])*k
def horn(pc,base,way,l,r,W,bow=.2,up=(0,1,0),code=BONE,n=10,m=12):
    d=np.array(way,float);d/=np.linalg.norm(d);u=np.array(up,float);u=u-d*(u@d);u/=max(np.linalg.norm(u),1e-9);t=np.linspace(0,1,m)[:,None];tube(pc,np.array(base,float)+d*(t*l)+u*(bow*l*t**2),r*np.clip(1-t[:,0]**1.5,.04,1),n,code,W=W)
def cling(s,path,ease,m=60,arms=False,soft=2.):
    """A path laid on the skin."""
    p=np.array(path,float);L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];q=np.stack([np.interp(np.linspace(0,L[-1],m),L,p[:,k]) for k in range(3)],-1);b=s.b;ok=np.ones(len(b.v),bool) if arms else abs(b.v[:,0])<s.sx+.03;v=b.v[ok];n=b.n[ok];c=(b.v[b.f][ok[b.f].all(1)]).mean(1);cn=b.n[b.f][ok[b.f].all(1)].mean(1);v=np.concatenate([v,c]);n=np.concatenate([n,cn]);t=cKDTree(v)
    for _ in range(3):
        d,i=t.query(q,k=6);w=1/(d+.004);w/=w.sum(1,keepdims=True);vv=(v[i]*w[...,None]).sum(1);nn=(n[i]*w[...,None]).sum(1);nn/=np.linalg.norm(nn,axis=1,keepdims=True);q=vv+nn*ease;q[1:-1]=gaussian_filter1d(q,soft,axis=0,mode="nearest")[1:-1]
    return q,nn
def strap(s,pc,path,width,ease=.012,code=LEATHER,thick=.004,studs=0,arms=False,keep=None,m=60,soft=2.):
    q,n=cling(s,path,ease,m,arms,soft);t=np.gradient(q,axis=0);t/=np.linalg.norm(t,axis=1,keepdims=True);sd=np.cross(t,n);sd/=np.linalg.norm(sd,axis=1,keepdims=True);h=width/2;rows=[q+sd*o*h+n*z for o,z in ((-1,-.002),(-1,thick*.7),(-.8,thick),(.8,thick),(1,thick*.7),(1,-.002))];p=pc.grid(np.array(rows).transpose(1,0,2),code=code,keep=keep);p["orient"]=False
    P=p["P"];f=p["f"][len(p["f"])//2];
    if np.cross(P.reshape(-1,3)[f[1]]-P.reshape(-1,3)[f[0]],P.reshape(-1,3)[f[2]]-P.reshape(-1,3)[f[0]])@n[len(n)//2]<0:p["f"]=p["f"][:,::-1]
    if studs:
        for i in np.linspace(3,m-4,studs).astype(int):W=s.b.weights((q[i]+n[i]*thick)[None],keep=keep);rivets(pc,q[i]+n[i]*thick,n[i],.0065,METAL,W=np.repeat(W,36,0))
    return q,n,sd
def shag(s,pc,P,length,n,seed,down=(0,-1,0),out=.5,w=.006,W=None,code=FUR,cen=None):fur_edge(s,pc,P,length,n,seed,down,W,out,code,w,cen)
def skull(pc,at_,size,look,W,up=(0,1,0),horns=0.,seed=1):attach(pc,lambda a:G.skull(a,(0,0,0),size,(0,0,1),(0,1,0),horns),frame(look,up),at_,W,seed)
# ------------------------------------------------------------------ orcs
def mantle(s,pc):
    """Bear fleece over the shoulders, fastened with a tusk."""
    p=cloakish(s,pc,1.20,.052,24,58,211,.06,7,.010);p["pin"]=None;p["code"][:]=0;P=p["P"];yield
    for k in range(0,len(P)-1,3):shag(s,pc,P[k],.085,170,10+k,(0,-1,0),.55,.008)
    shag(s,pc,P[-1],.11,330,1,(0,-1,0),.4,.009);shag(s,pc,P[:,0],.07,120,2,(0,-.8,0),.6,.007);shag(s,pc,P[:,-1],.07,120,3,(0,-.8,0),.6,.007);shag(s,pc,P[0],.075,260,4,(0,.45,0),1.1,.008)
    a,b=P[5,1],P[5,-2];t=np.linspace(0,1,12)[:,None];c=a*(1-t)+b*t;c[:,2]+=.012+.018*np.sin(PI*t[:,0]);tube(pc,c,.0055,7,LEATHER,W="spine_03");m=c[6];horn(pc,m+[-.045,-.008,.010],(1,.2,.1),.10,.0095,"spine_03",.25);horn(pc,m+[.045,-.020,.012],(-1,.2,.1),.10,.0095,"spine_03",.25)
def pauldron(s,pc):
    """War shoulder: three lames, spikes, a strap under the far arm."""
    sg=1;S=s.b.jp["upperarm_l"]
    for i,(x0,x1,e) in enumerate(((-.075,.050,.040),(.035,.100,.034),(.085,.145,.028))):
        n=36;a=np.linspace(-1.75,1.75,n+1);x=np.linspace(x0,x1,9);rows=[]
        for xx in x:r=.078*np.sqrt(max(.30,1-(max(0,-xx)/.095)**2))+e-.10*max(0,xx-.02)*.6;rows.append(np.stack([np.full(n+1,S[0]+xx),S[1]-.010+r*1.04*np.cos(a),S[2]+.012+r*np.sin(a)],-1))
        P=np.array(rows);W=s.b.weights(P.reshape(-1,3),keep=["upperarm","clavicle"]);pc.grid(P,code=METAL,W=W);tube(pc,P[-1],.0052,6,LEATHER);tube(pc,P[:,0],.0042,6,LEATHER);tube(pc,P[:,-1],.0042,6,LEATHER)
        for q in np.linspace(5,n-5,6).astype(int):rivets(pc,P[-2,q],P[-2,q]-[S[0]+x1,S[1],S[2]],.0060,METAL,W=W[(len(x)-2)*(n+1)+q][None].repeat(36,0))
        if i<2:
            for q,k in ((.5,1.),(.32,.8),(.68,.8)):j=int(q*n);c=P[4,j];d=c-[S[0]+x[4],S[1]-.01,S[2]+.012];d/=np.linalg.norm(d);horn(pc,c-d*.004,d+[.30,0,0],.075*k*(1-.15*i),.0125*k,W[4*(n+1)+j][None].repeat(1,0) if False else ("clavicle_l" if i==0 else "upperarm_l"),.15,code=BONE)
    strap(s,pc,[(.10,1.52,.05),(.02,1.40,.13),(-.09,1.27,.12),(-.17,1.20,.02),(-.10,1.24,-.13),(.02,1.37,-.16),(.10,1.50,-.12)],.040,.016,LEATHER,.0045,7,keep=["spine","clavicle","pelvis"]);yield
def bonecage(s,pc):
    """Breastplate of long bones on leather."""
    for sg in (1,-1):
        for i,y in enumerate(np.linspace(1.150,1.415,11)):
            a=[(sg*(.012+.0*i),y,.16),(sg*.060,y+.002,.15),(sg*(.112-.02*abs(i-6)/6),y+.006,.10)];q,n=cling(s,a,.017,16);r=np.interp(np.linspace(0,1,16),[0,.08,.5,.92,1],[.0105,.0095,.0072,.0095,.0105]);tube(pc,q,r,9,BONE,keep=["spine"])
        for x in (.012,.062,.110):strap(s,pc,[(sg*x,1.435,.14),(sg*x*.98,1.29,.16),(sg*x*.90,1.135,.15)],.014,.022,LEATHER,.003,0,keep=["spine"],m=30)
        strap(s,pc,[(sg*.10,1.43,.09),(sg*.12,1.52,.0),(sg*.09,1.47,-.12),(sg*.05,1.34,-.17),(sg*.02,1.20,-.15)],.026,.012,LEATHER,.004,0,keep=["spine","clavicle","neck"])
    strap(s,pc,[(.10,1.17,.10),(.165,1.17,-.02),(.08,1.17,-.13),(0,1.17,-.14),(-.08,1.17,-.13),(-.165,1.17,-.02),(-.10,1.17,.10)],.030,.012,LEATHER,.004,0,keep=["spine"]);strap(s,pc,[(0,1.44,.12),(0,1.30,.16),(0,1.12,.15)],.022,.026,LEATHER,.004,6,keep=["spine"],m=30)
    for x in (-.05,0,.05):c=np.array([x,1.115,.155]);tube(pc,np.array([c,c+[0,-.05,.004],c+[0,-.09,.0]]),.0022,5,CORD,W="spine_01");horn(pc,c+[0,-.085,0],(0,-1,.1),.055,.0085,"spine_01",.2,(0,0,1))
    yield
def flapW(s,P):
    """A hanging flap follows the hips and, lower down, a little of both thighs."""
    Q=np.asarray(P,float).reshape(-1,3);k=smooth(1.02,.62,Q[:,1])*.62;l=smooth(-.07,.07,Q[:,0]);W=np.zeros((len(Q),s.b.nj));I=s.b.idx;W[:,I["pelvis"]]=1-k;W[:,I["thigh_l"]]=k*l;W[:,I["thigh_r"]]=k*(1-l);return W
def warbelt(s,pc):
    """Broad plated belt with a beast's skull, studded flaps before and behind."""
    y=1.075;b,d,_=band(s,pc,y,.088,.030,LEATHER,.007,tilt=.012)
    for o in (.040,-.040):band(s,pc,y+o,.010,.036,METAL,.004,tilt=.012)
    for an in (38,64,92,122,152,-38,-64,-92,-122,-152):c,n=C.at(s,b,d,an,.0085);c=c+[0,-.012*np.cos(np.radians(an)),0];plate(pc,c,n,[0,1,0],[(-.022,-.030),(.022,-.030),(.026,0),(.022,.030),(-.022,.030),(-.026,0)],.005,METAL,keep=["pelvis","spine_01"]);rivets(pc,c+n*.005,n,.0062,METAL,W="pelvis")
    c,n=C.at(s,b,d,0,.018);skull(pc,c+[0,-.006,.006],.150,(0,-.28,1),"pelvis")
    for sg,w,y1 in ((1,.082,.56),(-1,.100,.52)):
        x=np.linspace(-1,1,15);ys=np.linspace(1.045,y1,34);rows=[]
        for yy in ys:
            k=(1.045-yy)/(1.045-y1);ww=w*(1+.12*k);xx=x*ww;r=s.body_r(np.array([max(yy,.82)]))[0];th=np.arctan2(xx,.12) if sg>0 else np.sign(xx+1e-9)*(PI-np.abs(np.arctan2(xx,.12)));z=np.interp(th,s.th,r)*np.abs(np.cos(th));dip=.050*k*(1-abs(x))**.8*(k>.0)+.012*np.sin(x*9+k*3)*k**3;rows.append(np.stack([xx,yy-dip*k**4,s.zc+sg*(z+.046+.010*np.sin(x*5+1)*k)],-1))
        q=pc.grid(np.array(rows),code=0);q["orient"]=False;q["kind"]="flap";P=q["P"];q["W"]=flapW(s,P)
        for e in (P[1:,0],P[1:,-1],P[-1]):t=tube(pc,e,.0042,6,LEATHER);t["W"]=flapW(s,t["P"])
        for r_ in range(5,33,6):
            for c_ in (3,7,11):n=np.array([0,.0,sg*1.]);rivets(pc,P[r_,c_]+n*.001,n,.0075,METAL,W=flapW(s,P[r_,c_][None]).repeat(36,0))
    yield
def horns(s,pc):
    """Banded iron cap with bull's horns, cheek plates and a spiked crest."""
    g=R.spangen(s,pc,True,False)
    if g is not None:list(g)
    for sg in (1,-1):
        t=np.linspace(0,1,18)[:,None];p=np.array([sg*.098,1.752,-.010])+np.array([sg*1.,0,0])*(.135*np.sin(t*1.75)*.98)+np.array([0,1.,0])*(.20*t**1.7)+np.array([0,0,1.])*(.055*t**2);tube(pc,p,.027*np.clip(1-t[:,0]**1.35,.03,1)*(1+.05*np.sin(t[:,0]*46)*(t[:,0]<.6)),12,BONE,W="Head");tube(pc,p[:3]+[sg*-.004,0,0],[.031,.032,.030],12,METAL,W="Head")
    for i,(y,z) in enumerate(((1.815,.075),(1.842,.035),(1.848,-.015),(1.828,-.062))):horn(pc,(0,y,z),(0,1,(.4,.15,-.1,-.5)[i]),.045,.0085,"Head",.1,(0,0,-1),METAL)
    yield
def antlers(s,pc):
    """Shaman's headdress: a stag's skull and antlers, feathers, strings of teeth."""
    R_=np.random.default_rng(4);p=R.cap(s,pc,R.crown(1.745,1.868,1.10,2.2),code=0);P=p["P"];yield
    skull(pc,(0,1.822,.070),.165,(0,-.42,1),"Head",(0,1,.3))
    for sg in (1,-1):
        t=np.linspace(0,1,20)[:,None];m=np.array([sg*.045,1.845,.010])+np.array([sg*.21,.0,0])*np.sin(t*1.5)+np.array([0,.30,0])*t**1.25+np.array([0,0,-.10])*np.sin(t*2.6);r=.0135*np.clip(1-t[:,0]**1.8*.85,.1,1);tube(pc,m,r,9,BONE,W="Head")
        for q,l,w in ((.16,.12,(sg*.1,.55,1.)),(.42,.13,(sg*.3,1.,.55)),(.66,.11,(-sg*.2,1.,.4)),(.84,.075,(sg*.9,.6,.2))):i=int(q*19);horn(pc,m[i],w,l,r[i]*.85,"Head",.25,(0,1,0))
        for k in range(4):
            c=np.array([sg*(.094+.004*k),1.735-.004*k,.050-.030*k]);L=.13-.012*k;n=9
            tube(pc,np.array([c,c+[sg*.008,-L*.5,.002],c+[sg*.010,-L,.0]]),.0016,5,CORD,W="Head")
            for q in np.linspace(.12,.86,n):attach(pc,lambda a:a.ball((0,0,0),.0052,BONE,(1,1,1.2),8),1.,c+np.array([sg*.010*q,-L*q,.001]),"Head")
            horn(pc,c+[sg*.010,-L,0],(0,-1,.15),.030,.0055,"Head",.2,(0,0,1))
    for i in range(15):
        a=np.radians(np.linspace(118,242,15)[i]);base=np.array([.100*np.sin(a),1.765,-.004+.108*np.cos(a)]);way=np.array([np.sin(a)*.75,.85+.12*R_.normal(),np.cos(a)*.75]);attach(pc,lambda a_:G.feather(a_,(0,0,0),(0,0,1),.19+.03*np.cos(i*1.),.017),frame(way,(.1,.2,1)),base,"Head",i)
    shag(s,pc,P[-1],.045,200,3,(0,-1,0),.6,.006,W="Head")
def wolfhood(s,pc):
    """A wolf's pelt worn whole: the head over the brow, the back down the shoulders."""
    p=R.cap(s,pc,R.crown(1.738,1.872,1.15,2.2)+[(1.722,1.20),(1.700,1.20)],code=0);yield
    P=p["P"];W="Head"
    for i in range(1,len(P),2):shag(s,pc,P[i],.036,150,i%9,(0,-.8,-.4),.55,.005,W=W)
    def head(a):
        a.ball((0,0,.02),.062,CLOTH0,(1.15,.80,1.25),18);a.ball((0,-.014,.085),.034,CLOTH0,(1.05,.80,1.7),16);a.ball((0,-.004,.140),.012,LEATHER,(1.2,.9,.8),12)
        for q in (1,-1):
            a.ball((q*.030,.018,.062),.0085,METAL,(1,1,.7),10);G.tusk(a,(q*.022,-.036,.112),(0,-1,.1),.022,.0042,.2,(0,0,-1));G.tusk(a,(q*.024,-.034,.085),(0,-1,.1),.013,.0036,.1,(0,0,-1))
            t=np.linspace(0,1,7)[:,None];w=np.linspace(-1,1,5);c=np.array([q*.044,.036,-.012])+np.array([q*.25,1,-.12])*t*.070;E=c[:,None]+np.array([1.,0,.25*q])*(w[None]*(.026*(1-t**1.6)))[...,None]+np.array([0,0,-1.])*(np.abs(w)[None]*.010*(1-t))[...,None];g=a.pc.grid(E,code=CLOTH0);g["orient"]=False
    attach(pc,head,frame((0,-.10,1.)),(0,1.842,.062),W)
    q=cloakish(s,pc,1.02,.050,64,96,223,.05,5,.012);q["pin"]=None;q["code"][:]=0;Q=q["P"]
    for k in range(0,len(Q)-1,4):shag(s,pc,Q[k],.060,120,30+k,(0,-1,0),.45,.007)
    shag(s,pc,Q[-1],.09,240,5,(0,-1,0),.4,.008);shag(s,pc,Q[:,0],.05,90,6,(0,-.8,0),.6,.006);shag(s,pc,Q[:,-1],.05,90,7,(0,-.8,0),.6,.006)
    for sg in (1,-1):
        t=np.linspace(0,1,16)[:,None];c=np.array([sg*.115,1.50,.06])*(1-t)+np.array([sg*.075,1.27,.165])*t;c[:,2]+=.020*np.sin(PI*t[:,0]);tube(pc,c,np.interp(t[:,0],[0,.7,.9,1],[.026,.019,.024,.012]),10,CLOTH0,W="spine_03",flat=.55);shag(s,pc,c,.032,90,40+sg,(0,-1,.1),.8,.005,W="spine_03")
        for k in (-1,0,1):horn(pc,c[-1]+[k*.010,0,.004],(k*.2,-1,.25),.026,.0042,"spine_03",.2,(0,0,-1))
def spikebracers(s,pc):
    for sd,sg in (("l",1),("r",-1)):
        q=sleeve(s,pc,sd,.96,.0085,None,0,3,.0,start=abs(s.b.jp["hand_"+sd][0]-s.sx)*.52,edge=True);q["kind"]="bracer";q["code"][:]=LEATHER;P=q["P"];c=P.mean(1)
        for i in (1,len(P)//2,len(P)-2):tube(pc,P[i],.0058,7,METAL,keep=["lowerarm"])
        for i in (len(P)//4,3*len(P)//4):
            for a in range(0,P.shape[1]-1,max(1,P.shape[1]//7)):
                d=P[i,a]-c[i];d/=np.linalg.norm(d)
                if d[1]>.05:horn(pc,P[i,a]-d*.002,d+[sg*.15,0,0],.052,.0095,"lowerarm_"+sd,.08,code=METAL)
                else:rivets(pc,P[i,a],d,.0065,METAL,W="lowerarm_"+sd)
    yield
def trophies(s,pc):
    """Necklace of teeth and small skulls."""
    p,nm=R.neckline(s,1.10,.085,60,.016);yield
    tube(pc,p,.0042,7,LEATHER,W="spine_03")
    for k,i in enumerate(np.linspace(4,55,13).astype(int)):
        q=p[i];z=q[2]
        if z<.0:continue
        if k in (4,6,8):skull(pc,q+[0,-.034,.014],.062 if k!=6 else .078,(nm[i][0]*.5,-.1,1),"spine_03")
        else:horn(pc,q+[0,-.004,.004],(nm[i][0]*.2,-1,.15),.058-.004*abs(k-6),.0092,"spine_03",.18,(0,0,1))
def backbanner(s,pc):
    """The chief's sign on two poles behind the shoulders."""
    top=[]
    for sg in (1,-1):p=np.array([[sg*.045,1.10,-.185],[sg*.070,1.45,-.215],[sg*.105,1.90,-.240],[sg*.125,2.32,-.250]]);tube(pc,p,[.012,.012,.0105,.009],9,WOOD,W="spine_03");top.append(p);horn(pc,p[-1],(sg*.35,1,0),.10,.013,"spine_03",.3)
    x=np.linspace(-1,1,15);y=np.linspace(2.25,1.70,22);rows=[]
    for yy in y:k=(2.25-yy)/.55;w=np.interp(yy,[1.45,1.90,2.32],[.070,.105,.125]);rows.append(np.stack([x*(w+.012*np.sin(k*7)*k),yy-.055*k**6*np.abs(np.sin(x*7.5))-0*x,-.247+.016*np.sin(x*4+k*5)*k-.0*x],-1))
    q=pc.grid(np.array(rows),code=0,W="spine_03");q["orient"]=False
    for k in (-1,0,1):
        yy=np.linspace(2.16,1.90,11);w=.011*np.sqrt(np.clip(1-((yy-2.03)/.135)**2,0,1));cx=k*.052+.10*(yy-2.03)
        for z in (.004,-.004):E=np.stack([np.stack([cx+o*w,yy,np.full(11,-.247+z)+.016*np.sin((cx+o*w)/.115*4+(2.25-yy)/.55*5)*(2.25-yy)/.55],-1) for o in (-1,-.4,.4,1)],1);g=pc.grid(E,code=1,W="spine_03");g["orient"]=False
    tube(pc,np.array([[-.15,2.262,-.25],[0,2.268,-.246],[.15,2.262,-.25]]),.0095,8,WOOD,W="spine_03");strap(s,pc,[(.09,1.47,.06),(.03,1.33,.14),(-.08,1.19,.12),(-.16,1.13,.0),(-.09,1.13,-.13),(0,1.20,-.15),(.08,1.40,-.16)],.034,.013,LEATHER,.004,0,keep=["spine","pelvis"]);strap(s,pc,[(-.09,1.47,.06),(-.03,1.33,.14),(.08,1.19,.12),(.16,1.13,.0),(.09,1.13,-.13),(0,1.20,-.15),(-.08,1.40,-.16)],.034,.017,LEATHER,.004,0,keep=["spine","pelvis"]);yield
def mohawk(s,pc):
    """A stiff crest; the sides are shaven."""
    a=np.linspace(.42,PI*1.02,46);c=np.stack([0*a,1.700+.118*np.sin(a),-.008+.112*np.cos(a)],-1);yield
    for sx in (-.010,0,.010):shag(s,pc,c+[sx,0,0],.115-.02*abs(sx)/.01,330,int(sx*1000)+20,(0,.10,-.25),1.5,.0052,W="Head",code=CLOTH0,cen=(0,1.66,-.02))
def topknot(s,pc):
    """Everything drawn up into one bound tail."""
    p=R.cap(s,pc,R.crown(1.742,1.846,1.02,2.2),code=0);yield
    b=np.array([0,1.842,-.045]);tube(pc,np.array([b+[0,-.012,.004],b+[0,.012,-.006],b+[0,.036,-.016]]),[.021,.020,.019],12,LEATHER,W="Head");r=np.random.default_rng(5)
    for i in range(150):
        an=r.uniform(0,TAU);q=r.uniform(0,.016);l=r.uniform(.17,.30);t=np.linspace(0,1,9)[:,None];o=np.array([np.cos(an)*q,0,np.sin(an)*q]);c=b+[0,.034,-.016]+o+np.array([np.cos(an)*.030,.055,-.030+np.sin(an)*.018])*np.sin(t*PI*.62)+np.array([0,-1,0])*(l*np.clip(t-.35,0,1)**1.25*1.35)+np.array([0,0,-.095])*t**.8+o*t*2.2;tube(pc,c,np.interp(t[:,0],[0,.5,1],[.0042,.0046,.0006]),5,CLOTH0,W="Head")
# ------------------------------------------------------------------ goblins
def pack(s,pc):
    """Everything it owns, and much it does not, on its back."""
    B="spine_03";u=np.linspace(0,PI,20);v=np.linspace(0,TAU,29);r=np.random.default_rng(3);bump=1+.05*np.sin(3*v)[None]*np.sin(u)[:,None]+.04*np.sin(5*v+1)[None]*np.sin(2*u)[:,None];P=np.stack([.150*np.sin(u)[:,None]*np.cos(v)*bump,-.185*np.cos(u)[:,None]*np.ones(29)*(1-.10*np.cos(u)[:,None]),.115*np.sin(u)[:,None]*np.sin(v)*bump],-1);P[...,0]*=(1+.18*(-np.cos(u))[:,None]*-1);P[0]=P[0].mean(0);P=P+[0,1.27,-.270];pc.grid(P[::-1],code=0,W=B)
    tube(pc,np.array([[-.165,1.475,-.255],[0,1.490,-.262],[.165,1.475,-.255]]),[.042,.044,.042],14,1,W=B)
    for x in (-.105,.105):a=np.linspace(0,TAU,17);tube(pc,np.stack([0*a+x,1.482+.047*np.sin(a),-.258+.047*np.cos(a)],-1),.0045,6,LEATHER,W=B)
    for sg in (1,-1):strap(s,pc,[(sg*.075,1.46,-.13),(sg*.095,1.535,-.02),(sg*.100,1.46,.075),(sg*.125,1.33,.10),(sg*.150,1.20,.02),(sg*.10,1.14,-.12)],.026,.018,LEATHER,.004,0,keep=["spine","clavicle"])
    def pot(a):a.rod([(-.052,0),(-.050,.040),(-.030,.056),(.0,.060),(.030,.054),(.040,.058),(.044,.062),(.040,.052),(.0,.054),(-.040,.040),(-.044,0)],METAL,20);a.tub([(.060,0,.034),(.050,0,.085),(0,0,.105),(-.050,0,.085),(-.060,0,.034)],.0035,METAL,6,1.,24)
    attach(pc,pot,frame((.25,-1.,.2),(0,0,1),.92),(.165,1.20,-.235),B)
    def ladle(a):a.shaft(-.10,.11,.0048,.0042);a.ball((.012,0,-.115),.021,METAL,(1,1,.7),14)
    attach(pc,ladle,frame((.15,1,.05),(0,0,1)),(-.150,1.30,-.300),B);attach(pc,lambda a:(a.shaft(-.24,.20,.0075,.0065),a.tub([(0,0,.20),(.012,0,.235),(.040,0,.245)],.0050,METAL,7,1,10)),frame((-.35,1,-.1),(0,0,1)),(-.10,1.42,-.325),B)
    def roll(a):a.rod([(-.13,0),(-.129,.022),(.129,.022),(.13,0)],BONE,14);a.wrap(-.02,.02,.0225,CORD,.006)
    attach(pc,roll,frame((.5,1.,0),(0,0,1),.85),(.09,1.44,-.335),B)
    for k,x in enumerate((-.06,.02)):c=np.array([x,1.075,-.31]);tube(pc,np.array([c+[0,.05,0],c]),.0024,5,CORD,W=B);attach(pc,lambda a:a.rod([(-.030,0),(-.029,.012),(-.010,.017),(.008,.010),(.013,.0055),(.022,.006),(.023,0)],METAL if k else BONE,12),frame((0,1,0),(0,0,1)),c-[0,.018,0],B)
    yield
def bandolier(s,pc):
    q,n,sd=strap(s,pc,[(.095,1.52,.0),(.080,1.44,.095),(.0,1.30,.155),(-.090,1.16,.125),(-.155,1.09,.0),(-.09,1.13,-.13),(.0,1.27,-.155),(.080,1.44,-.13),(.095,1.52,-.02)],.034,.016,LEATHER,.0045,0,keep=["spine","clavicle","pelvis"],m=90);yield
    for i in (17,24,31,38):
        c=q[i]+n[i]*.018;M=np.stack([np.cross(n[i],sd[i]),sd[i],n[i]])*1.;w=s.b.weights(c[None],keep=["spine"])
        if i in (17,31):attach(pc,lambda a:(a.pc.grid(np.stack([np.stack([.020*np.sign(np.cos(t))*np.abs(np.cos(t))**.4*k,.026*np.sign(np.sin(t))*np.abs(np.sin(t))**.4*k,0*t+z],-1) for t in [np.linspace(0,TAU,21)] for z,k in ((-.016,0),(-.016,1),(.010,1.04),(.016,.9),(.017,0))]),code=1),a.ball((0,-.010,.019),.0045,METAL)),M,c,"spine_02" if i>24 else "spine_03")
        else:attach(pc,lambda a:a.rod([(-.030,0),(-.028,.011),(.004,.0125),(.014,.006),(.024,.0062),(.026,.009),(.034,.0085),(.035,0)],BONE if i==24 else METAL,12),np.stack([M[0],M[2],M[1]]),c,"spine_02")
def pothelm(s,pc):
    """A cooking pot, dented, handle and all."""
    def pot(a):
        a.rod([(.098,0),(.097,.070),(.090,.090),(.060,.101),(.0,.1045),(-.050,.1060),(-.056,.114),(-.062,.116),(-.066,.110),(-.058,.101),(.0,.099),(.055,.094),(.085,.075),(.092,0)],METAL,30,rough=.004)
        for q in (1,-1):a.tub([(q*.103,.024,-.030),(q*.135,.022,-.020),(q*.135,-.022,-.020),(q*.103,-.024,-.030)],.0062,METAL,8,1.2,18);a.rivet([(q*.106,.024,-.030),(q*.106,-.024,-.030)],None,.0065)
    attach(pc,pot,frame((.10,1.,-.10),(0,0,1),1.04),(.0,1.790,-.006),"Head");yield
    for sg in (1,-1):tube(pc,np.array([[sg*.106,1.735,.02],[sg*.088,1.655,.040],[sg*.045,1.585,.062],[0,1.565,.070]]),.0042,6,LEATHER,W="Head")
def scarf(s,pc):
    r=np.random.default_rng(6);yield
    for k,(y,rr,t0) in enumerate(((1.515,.108,.024),(1.540,.098,.023),(1.560,.088,.020))):
        a=np.linspace(0,TAU,49);p=np.stack([rr*1.02*np.sin(a),y+.018*np.cos(a)*-1+.006*np.sin(3*a+k),-.022+rr*.95*np.cos(a)],-1);tube(pc,p,t0*(1+.14*np.sin(a*9+k)+.08*np.sin(a*5)),12,0,W=s.b.weights((p[:,None]+0*np.zeros((1,13,1))).reshape(-1,3),keep=["spine_03","neck"]) if False else None,keep=["spine_03","neck"],closed=False,cap=False)
    for sx,l in ((.045,.30),(.015,.24)):
        t=np.linspace(0,1,20);w=np.linspace(-1,1,9);G_=np.array([np.stack([sx+w*(.026+.010*q),1.515-l*q-.010*np.sin(w*9)*(q>.95)+0*w,.108+.030*np.sin(q*2.4)+.006*np.sin(w*5+q*4)],-1) for q in t]);g=pc.grid(G_,code=0,keep=["spine"]);g["orient"]=False
def coins(s,pc):
    """Loot worn openly: coins, a key, a spoon."""
    p,nm=R.neckline(s,1.08,.10,60,.018);yield
    tube(pc,p,.0032,6,CORD,W="spine_03")
    for k,i in enumerate(np.linspace(16,43,10).astype(int)):
        q=p[i]+[0,-.014,.006]
        if k in (3,):attach(pc,lambda a:(a.tub([(0,0,-.03),(0,0,.018)],.0032,METAL),a.tub([(.011*np.cos(t),0,.028+.011*np.sin(t)) for t in np.linspace(0,TAU,13)],.0028,METAL,6),a.head([[(-.030,0),(-.018,0)],[(-.030,.012),(-.018,.012)]],[.003,.003],m=4)),frame((0,1,.1),(0,0,1),1.15),q+[0,-.012,0],"spine_03")
        elif k==6:attach(pc,lambda a:(a.tub([(0,0,.03),(0,0,-.012)],.0026,METAL),a.ball((0,0,-.026),.013,METAL,(1,.4,1.3),12)),frame((0,1,.1),(0,0,1),1.1),q+[0,-.014,0],"spine_03")
        else:attach(pc,lambda a:a.rod([(-.0016,0),(-.0016,.012),(.0016,.012),(.0016,0)],METAL,14),frame((nm[i][0]*.4,.1,1)),q,"spine_03",k)
def tatters(s,pc):
    """A cloak that has seen better owners."""
    p=cloakish(s,pc,.62,.036,40,104,231,.10,8,.034);P=p["P"];n=P.shape[1];r=np.random.default_rng(8);cut=gaussian_filter1d(r.random(n)*r.integers(0,2,n)*1.,1.0)*.22;k=np.clip((1.25-P[...,1])/.63,0,1)**2;P[...,1]+=cut[None]*k;yield
    a,b=P[4,1],P[4,-2];t=np.linspace(0,1,14)[:,None];c=a*(1-t)+b*t;c[:,1]-=.02*np.sin(PI*t[:,0]);c[:,2]+=.012+.028*np.sin(PI*t[:,0]);tube(pc,c,.0036,7,CORD,W="spine_03")
    for th,yy,w,h in ((150,1.05,.045,.055),(-160,.86,.050,.042),(172,1.24,.035,.040)):
        i=int(np.argmin(abs(P[:,n//2,1]-yy)));j=int((np.radians(th%360)-0)/TAU*n)%n
        if 3<i<len(P)-4 and 3<j<n-4:
            E=P[i-3:i+4,j-3:j+4];nn=np.cross(E[0,-1]-E[0,0],E[-1,0]-E[0,0]);nn/=np.linalg.norm(nn);cen=np.array([0,yy,s.zc]);nn=nn if nn@(E.mean((0,1))-cen)>0 else -nn;g=pc.grid(E+nn*.004,code=1,keep=["spine","pelvis"]);g["orient"]=False
def rags(s,pc):
    """Patched breeches cut off below the knee."""
    pelvis(s,pc,1.09,s.crotch-.035,.014);legs(s,pc,.36,.022,None,233,.006);r=np.random.default_rng(2);yield
    for q in [p for p in pc.parts if p.get("kind")=="leg"]:
        P=q["P"];n=P.shape[1];cut=gaussian_filter1d(r.random(n),1.)*.075;k=np.clip((.56-P[...,1])/.2,0,1)**2;P[...,1]+=cut[None]*k
        for (a,b,h,w,code) in ((.55,.10,5,7,1),(.30,.62,5,6,2)):
            i=int(a*len(P));j=int(b*n);E=P[i:i+h,j:j+w];c=P[i].mean(0);d=E-c;d[...,1]=0;d/=np.linalg.norm(d,axis=-1,keepdims=True);g=pc.grid(E+d*.0045,code=code,keep=["thigh","calf"]);g["orient"]=False
    band(s,pc,1.075,.018,.020,CORD,.006)
def wisps(s,pc):
    """A few hairs, brave ones."""
    r=np.random.default_rng(9);yield
    for i in range(34):
        a=r.uniform(-2.6,2.6);h=r.uniform(.2,1.);b=np.array([.055*np.sin(a)*h,1.812-.030*h,-.02-.055*np.cos(a)*h]);d=np.array([np.sin(a)*.6,1.,-np.cos(a)*.5-.3]);d/=np.linalg.norm(d);t=np.linspace(0,1,8)[:,None];l=r.uniform(.05,.12);tube(pc,b+d*t*l+np.array([0,-1,0])*(l*.7*t**2.2),np.interp(t[:,0],[0,1],[.0021,.0004]),5,CLOTH0,W="Head")
    for sg in (1,-1):
        for i in range(12):
            t=np.linspace(0,1,7)[:,None];y=1.700+.022*r.normal();b=np.array([sg*.082,y,-.035+.012*r.normal()]);tube(pc,b+np.array([sg*.5,.25+.2*r.normal(),-.6])*t*r.uniform(.03,.07)+np.array([0,-.03,0])*t**2,np.interp(t[:,0],[0,1],[.0018,.0004]),5,CLOTH0,W="Head")
# ------------------------------------------------------------------ women, elders and the young
def patches(s,pc,P,places,out=.0045,keep=None):
    """Mended places: (height, angle in degrees, rows, columns, code)."""
    n=P.shape[1];ys=P[...,1].mean(1)
    for y,an,h,w,code in places:
        i=int(np.argmin(abs(ys-y)));j=int(((an+180)%360)/360*(n-1));i=min(max(i,1),len(P)-h-2);j=min(max(j,1),n-w-2);E=P[i:i+h,j:j+w];d=E-np.array([0,0,s.zc]);d[...,1]=0;d/=np.maximum(np.linalg.norm(d,axis=-1,keepdims=True),1e-9);g=pc.grid(E+d*out,code=code,keep=keep);g["orient"]=False
        for a,b in ((E[0],d[0]),(E[-1],d[-1]),(E[:,0],d[:,0]),(E[:,-1],d[:,-1])):
            k=max(3,len(a)//2)
            for q in np.linspace(0,len(a)-1,k).astype(int):t=np.array([0,1.,0]) if a is E[0] or a is E[-1] else np.cross(b[q],[0,1.,0]);tube(pc,np.array([a[q]+b[q]*(out+.001)-t*.006,a[q]+b[q]*(out+.0035),a[q]+b[q]*(out+.001)+t*.006]),.0016,4,CORD)
def tear(P,y0,y1,deep,seed):
    """An uneven lower edge."""
    r=np.random.default_rng(seed);n=P.shape[1];cut=gaussian_filter1d(r.random(n)*(r.random(n)>.45),1.2,mode="wrap")*deep*2;k=np.clip((y0-P[...,1])/(y0-y1),0,1)**2;P[...,1]+=cut[None]*k
def hidedress(s,pc):
    """Two hides laced down the sides, fur over one shoulder, a dyed border and a worn hem."""
    p=top(s,pc,.50,0,.016,(.100,.088,.080),1.10,.17,11,.026,261,None,wave=.02,blouse=.007,curve=(lambda t:-.04*np.cos(t)));yield
    P=p["P"];tear(P,.72,.50,.07,3);code=np.zeros(P.shape[:2]);code[-5:-1]=1;p["code"]=code;fringe(s,pc,p,.045,n=90,seed=4)
    lace(s,pc,P,(3,14),(s.N//2-3,s.N//2+3),2,1,2,.0026);n=P.shape[1]
    for q in (n//4,3*n//4):lace(s,pc,P,(int(len(P)*.42),len(P)-6),(q-2,q+2),2,1,2,.0026)
    patches(s,pc,P,((.80,40,5,7,2),(.66,-62,5,8,1),(.92,150,5,7,2)),keep=["pelvis","thigh","spine"])
    # fur along the neck, thick over the left shoulder
    shag(s,pc,P[0],.045,200,4,(0,.35,0),1.0,.006)
    for sg,l,m in ((1,.075,260),(-1,.040,130)):
        S=s.b.jp["upperarm_l"]*np.array([sg,1,1]);a=np.linspace(0,TAU,40);R_=.078;e=np.stack([np.full(40,S[0]-sg*.006),S[1]-.012+R_*np.cos(a),S[2]+.008+R_*np.sin(a)],-1);fur_edge(s,pc,e,l,m,7,(sg*1.,-.5,0),cen=e.mean(0)-np.array([sg*.1,0,0]),w=.0055)
    c=np.array([.088,s.b.jp["neck_01"][1]-.034,.050]);dd,ii=s.b.tree.query(c);c=s.b.sp[ii];horn(pc,c+[-.045,.010,.030],(1,-.25,.1),.090,.0085,"spine_03",.25,(0,0,1))
def hidewrap(s,pc):
    """A band of hide round the chest, held by a broad strap over one shoulder."""
    y1=s.b.jp["upperarm_l"][1]-.050;p=torso(s,pc,1.085,.015,None,None,.03,9,.010,271,top=y1,hemwave=.02);pins(s,p,top=y1-.02);yield
    P=p["P"];code=np.zeros(P.shape[:2]);code[:3]=1;p["code"]=code;fringe(s,pc,p,.035,n=70,seed=6);lace(s,pc,P,(1,max(3,len(P)-1)),(s.N//2+5,s.N//2+10),2,1,2,.0026)
    q,n_,sd=strap(s,pc,[(-.085,y1-.05,.11),(-.02,y1+.03,.10),(.075,s.b.jp["neck_01"][1]-.02,.03),(.095,s.b.jp["neck_01"][1]-.035,-.05),(.04,y1+.02,-.13),(-.05,y1-.06,-.13)],.070,.013,CLOTH0,.004,0,keep=["spine","clavicle"])
    shag(s,pc,q+sd*.035,.040,90,8,(0,-.4,0),.8,.005);shag(s,pc,q-sd*.035,.040,90,9,(0,-.4,0),.8,.005);i=int(len(q)*.30);horn(pc,q[i]+n_[i]*.010+[-.030,.006,0],(1,-.3,.1),.075,.0080,"spine_03",.25,(0,0,1))
def patchdress(s,pc):
    """A sack with holes for the arms; somebody has been mending it ever since."""
    p=top(s,pc,.50,.34,.016,(.104,.090,.080),1.06,.24,13,.034,281,None,wave=.03,blouse=.010,sleeveflare=.014);yield
    P=p["P"];tear(P,.74,.50,.10,5);patches(s,pc,P,((.84,24,6,8,1),(.70,-35,5,7,2),(.62,70,5,8,1),(.93,-120,6,8,1),(.72,165,5,8,2),(1.25,-28,5,6,1),(1.20,145,5,7,2)),keep=["pelvis","thigh","spine"]);finish(pc)
    b,d,_=band(s,pc,1.060,.020,.026,CORD,.008,wave=.004)
    # a rag, a spoon and a pouch in the rope belt
    c,n_=C.at(s,b,d,-62,.012);t=np.linspace(0,1,10);w=np.linspace(-1,1,6);G_=np.array([np.stack([c[0]+w*(.030+.010*q),np.full(6,c[1]-.18*q),np.full(6,c[2])+.006*np.sin(w*4+q*5)+.010*q],-1) for q in t]);g=pc.grid(G_,code=1,W="pelvis");g["orient"]=False
    c,n_=C.at(s,b,d,48,.018);attach(pc,lambda a:(a.shaft(-.10,.06,.0048,.0042),a.ball((0,.006,-.118),.022,WOOD,(1,.45,1.2),14)),frame((.1,1,.05),(0,0,1)),c+[0,-.02,.004],"pelvis")
def kerchief(s,pc):
    """Tied over the forehead, ears left out."""
    k=s.hk;p=R.cap(s,pc,R.crown(1.722,1.852,1.09,2.3),code=0,shape=lambda q,a,y:q+np.stack([0*a,.012*np.cos(a)*(y<1.76),-.030*np.exp(-((np.abs(a)-PI)/.7)**2)*(y<1.80)],-1));yield
    P=p["P"];tube(pc,P[-1],.0060,7,1,W="Head");c=np.array([.0,1.742,.106]);tube(pc,np.array([c+[-.020,0,-.004],c+[0,.004,.012],c+[.020,0,-.004]]),[.012,.017,.012],10,0,W="Head")
    for sg in (1,-1):
        t=np.linspace(0,1,9);w=np.linspace(-1,1,6);wid=.026*np.sin(PI*np.clip(t*.85+.12,0,1))**.7;G_=np.array([np.stack([c[0]+sg*(.010+.075*q)+0*w,c[1]+.045*np.sin(q*1.9)+w*wid[i],c[2]+.010+.010*np.sin(q*3)+.006*w*w],-1) for i,q in enumerate(t)]);g=pc.grid(G_,code=0,W="Head");g["orient"]=False
def stoop(s,pc):
    """An old one's shawl of patched fur, long in front."""
    p=cloakish(s,pc,.98,.040,20,88,291,.08,7,.016);yield
    P=p["P"];p["pin"]=None
    for k in range(0,len(P)-1,4):shag(s,pc,P[k],.050,110,40+k,(0,-1,0),.45,.006)
    fringe(s,pc,p,.055,n=90,seed=9);a,b=P[4,1],P[4,-2];t=np.linspace(0,1,12)[:,None];c=a*(1-t)+b*t;c[:,2]+=.014+.020*np.sin(PI*t[:,0]);tube(pc,c,.0046,7,CORD,W="spine_03")
# ------------------------------------------------------------------ trolls
def kiltW(s,P):
    """Heavy hides: they swing with the hips and give way to the knees."""
    Q=np.asarray(P,float).reshape(-1,3);k=smooth(1.02,.66,Q[:,1])*(.42+.28*smooth(.0,.10,abs(Q[:,0])));l=smooth(-.05,.05,Q[:,0]);W=np.zeros((len(Q),s.b.nj));I=s.b.idx;W[:,I["pelvis"]]=1-k;W[:,I["thigh_l"]]=k*l;W[:,I["thigh_r"]]=k*(1-l);return W
def hidekilt(s,pc):
    """Whole hides roped round the waist."""
    p=torso(s,pc,.60,.026,None,None,.07,9,.026,241,0,top=1.075,edge=False);P=p["P"];n=P.shape[1];r=np.random.default_rng(11);cut=(gaussian_filter1d(r.random(n)*(r.random(n)>.55),1.3)*.34);k=np.clip((.98-P[...,1])/.38,0,1)**1.6;P[...,1]+=cut[None]*k;p["W"]=kiltW(s,P);yield
    n0=len(pc.parts);shag(s,pc,P[-1],.055,320,2,(0,-1,0),.35,.007,W=None)
    for t in pc.parts[n0:]:t["W"]=kiltW(s,t["P"])
    for j in range(0,n-6,max(1,n//7)):
        i0=3;E=P[i0:i0+int(len(P)*.55),j:j+9]
        if E.shape[1]<4:continue
        c=E.mean((0,1));d=E-np.array([0,0,s.zc]);d[...,1]=0;d/=np.linalg.norm(d,axis=-1,keepdims=True);E=E+d*(.010+.004*np.sin(j));E[-1,:,1]-=.02*np.abs(np.sin(np.arange(E.shape[1])*1.3));g=pc.grid(E,code=1 if (j//max(1,n//7))%2 else 0);g["W"]=kiltW(s,E);g["orient"]=False
    b,d,_=band(s,pc,1.060,.044,.034,CORD,.012,wave=.005)
def skullbelt(s,pc):
    b,d,_=band(s,pc,1.052,.030,.052,LEATHER,.006);yield
    for an,k in ((6,.16),(-48,.12),(58,.11)):c,n_=C.at(s,b,d,an,.012);tube(pc,np.array([c+[0,.02,0],c+[0,-.05,.004]]),.006,6,CORD,W="pelvis");skull(pc,c+[0,-.075,.012],k,(n_[0]*.6,-.2,1),"pelvis",horns=.5 if an==6 else 0.)
def mane(s,pc):
    """Shaggy growth over neck and shoulders, full of twigs and moss."""
    p=cloakish(s,pc,1.24,.018,44,78,251,.02,5,.006);P=p["P"].copy();pc.parts.clear();yield
    for k in range(0,len(P),2):shag(s,pc,P[k],.105+.03*np.sin(k),150,50+k,(0,-1,-.15),.42,.0095,code=CLOTH0)
    r=np.random.default_rng(12)
    for i in range(16):c=P[r.integers(1,len(P)-2),r.integers(4,P.shape[1]-4)];d=c-np.array([0,1.36,-.02]);d/=np.linalg.norm(d);horn(pc,c,d+[r.normal()*.5,.5,r.normal()*.3],r.uniform(.05,.12),.0045,"spine_03",.25,code=WOOD)
def logguard(s,pc):
    """Half a hollow trunk roped to the shoulder, a boulder on the other."""
    S=s.b.jp["upperarm_r"];n=26;a=np.linspace(-1.45,1.45,n+1);x=np.linspace(-.080,.130,12);r_=np.random.default_rng(3);rid=1+.05*np.sin(a*17)+.03*np.sin(a*31+1);rows=[]
    for xx in x:rows.append(np.stack([np.full(n+1,S[0]-xx),S[1]-.012+(.128+.006*np.sin(xx*40))*rid*np.cos(a),S[2]+.012+(.122)*rid*np.sin(a)],-1))
    P=np.array(rows);inner=P-np.stack([0*a,np.cos(a),np.sin(a)],-1)[None]*.024;pc.grid(P,code=WOOD,W="clavicle_r",ao=np.clip(.55+2.2*(rid-.93),.4,1)[None]);pc.grid(inner,code=WOOD,W="clavicle_r",ao=.45)
    for i in (0,-1):g=pc.grid(np.stack([P[i],inner[i]]),code=BONE,W="clavicle_r");g["orient"]=False
    for i in (2,9):tube(pc,P[i]*1.0+np.stack([0*a,np.cos(a),np.sin(a)],-1)*.004,.0085,8,CORD,W="clavicle_r")
    for q,k in ((8,.10),(17,.12)):d=P[5,q]-[S[0],S[1],S[2]+.012];d/=np.linalg.norm(d);horn(pc,P[5,q],d+[-.4,.2,0],k,.013,"clavicle_r",.1,code=WOOD)
    strap(s,pc,[(-.11,1.53,.04),(-.02,1.40,.13),(.10,1.25,.12),(.18,1.18,.0),(.10,1.22,-.14),(-.02,1.37,-.17),(-.11,1.52,-.12)],.030,.026,CORD,.012,0,keep=["spine","clavicle"]);yield
def skullrope(s,pc):
    p,nm=R.neckline(s,1.14,.10,60,.026);yield
    tube(pc,p,.0105,8,CORD,W="spine_03")
    for k,i in enumerate((17,24,30,36,43)):
        q=p[i]
        if k%2==0:skull(pc,q+[0,-.050,.026],.115 if k==2 else .090,(nm[i][0]*.5,-.15,1),"spine_03",horns=.6 if k==2 else 0.)
        else:attach(pc,lambda a:G.rock(a,(0,0,0),.036,(1,1.1,.9),12,CLOTH1),1.,q+[0,-.040,.022],"spine_03",k);tube(pc,np.array([q,q+[0,-.03,.022]]),.0042,5,CORD,W="spine_03")
def wrapsfur(s,pc):
    """Fur and rope round the shins and the forearms."""
    for sd in "lr":
        q=leg(s,pc,sd,.38,.12,.010,0,260,.004);P=q["P"]
        for i in range(1,len(P),3):shag(s,pc,P[i],.036,80,i,(0,-1,0),.45,.006)
        for y in (.33,.23,.15):i=int(np.argmin(abs(P[:,0,1]-y)));c=P[i].mean(0);tube(pc,c+(P[i]-c)*1.05,.0080,7,CORD,keep=["calf"])
    yield
def barrelpack(s,pc):
    """A stolen cask and a net of bones on the back."""
    B="spine_03"
    def cask(a):
        a.rod([(-.19,0),(-.19,.098),(-.17,.106),(-.09,.122),(0,.128),(.09,.122),(.17,.106),(.19,.098),(.186,.090),(.178,0)],WOOD,28)
        for z,r in ((-.165,.110),(-.10,.1225),(.10,.1225),(.165,.110)):a.rod([(z-.012,r-.004),(z-.012,r+.0035),(z+.012,r+.0035),(z+.012,r-.004)],METAL,28)
        a.rod([(-.004,.012),(0,.014),(.02,.013),(.021,0)],WOOD,10,axis=lambda P:P[...,[0,2,1]]*[1,1,1]+[0,.122,.03])
    attach(pc,cask,frame((1,.18,0),(0,1,0),.95),(.02,1.33,-.300),B)
    for x in (-.10,.12):a=np.linspace(0,TAU,25);tube(pc,np.stack([0*a+x,1.33+.18*x+.136*np.sin(a),-.300+.136*np.cos(a)],-1),.0095,7,CORD,W=B)
    r=np.random.default_rng(5)
    for i in range(7):c=np.array([-.02+.05*r.normal(),1.13+.03*r.normal(),-.27+.02*r.normal()]);attach(pc,lambda a:a.rod([(-.10,0),(-.098,.016),(-.08,.012),(.08,.012),(.098,.017),(.10,0)],BONE,10),frame((r.normal(),.5*r.normal(),.3),(.1,1,.2)),c,B,i)
    skull(pc,(.09,1.14,-.31),.12,(.2,-.1,-1),B)
    for sg in (1,-1):strap(s,pc,[(sg*.080,1.45,-.14),(sg*.100,1.535,-.02),(sg*.100,1.46,.075),(sg*.140,1.30,.09),(sg*.160,1.16,.0),(sg*.08,1.13,-.13)],.026,.024,CORD,.012,0,keep=["spine","clavicle"])
    yield
LIST={
 "orc":{"mantle":mantle,"pauldron":pauldron,"bonecage":bonecage,"warbelt":warbelt,"horns":horns,"antlers":antlers,"wolfhood":wolfhood,"spikebracers":spikebracers,"trophies":trophies,"backbanner":backbanner,"mohawk":mohawk,"topknot":topknot},
 "orcwoman":{"hidedress":hidedress,"hidewrap":hidewrap,"trophies":trophies,"warbelt":warbelt,"spikebracers":spikebracers,"mantle":mantle,"pauldron":pauldron,"hidearmour":R.hidearmour,"scale":R.scale,"lamellar":R.lamellar,"mailshirt":R.mailshirt,"greaves":R.greaves},
 "goblin":{"patchdress":patchdress,"kerchief":kerchief,"stoop":stoop,"pack":pack,"bandolier":bandolier,"pothelm":pothelm,"scarf":scarf,"coins":coins,"tatters":tatters,"rags":rags,"wisps":wisps},
 "troll":{"hidekilt":hidekilt,"mane":mane,"logguard":logguard,"skullrope":skullrope,"skullbelt":skullbelt,"wrapsfur":wrapsfur,"barrelpack":barrelpack},
}
def make(s,name,fn):
    pc=Piece(s,name);g=fn(s,pc)
    if name=="mailshirt" and not s.m:next(g);drape(s,pc,offset=.018)
    for _ in g:pass
    m=pc.mesh();return m,pc.lighter().mesh()
