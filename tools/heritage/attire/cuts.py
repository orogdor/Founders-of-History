"""Every garment, armour part and hat from the Stone Age to the Middle Ages."""
import numpy as np
from loft import *
PI=np.pi
def pins(s,p,*bands,top=None,root=False,last=0):
    P=p["P"];y=P[...,1];a=np.zeros(y.shape)
    if top is not None:a=np.maximum(a,smooth(top-.10,top,y))
    for b in bands:a=np.maximum(a,np.exp(-((y-b)/.012)**2))
    if root:a=np.maximum(a,1-smooth(.03,.12,abs(P[...,0])-s.sx))
    if last:a[-last:]=1
    a[a<.06]=0;p["pin"]=a;return p
def rivets(pc,pts,nrm,r=.0035,code=3,W="Head"):
    for p,n in zip(np.atleast_2d(pts),np.atleast_2d(nrm)):
        n=np.asarray(n,float)/np.linalg.norm(n);u=np.cross(n,[.3,1,.2]);u/=np.linalg.norm(u);v=np.cross(n,u);a=np.arange(9)/8*TAU
        rows=[p+n*r*.75+0*np.outer(a,u)]+[p+n*r*.75*np.cos(t)+r*np.sin(t)*(np.outer(np.cos(a),u)+np.outer(np.sin(a),v)) for t in (.6,1.1,1.6)]
        pc.grid(np.array(rows),code=code,W=W)
def ring_at(s,y,ease,n=None):
    r=s.body_r(np.array([y]))[0]+ease;return np.stack([r*np.sin(s.th),np.full(len(s.th),y),s.zc+r*np.cos(s.th)],-1)
def band(s,pc,y,h,ease,code,thick=.004,tilt=0.,wave=0.,sag=0.):
    """Belt or sash round the waist."""
    base=ring_at(s,y,ease);c=np.array([0,0,s.zc]);d=base-c;d[:,1]=0;d/=np.linalg.norm(d,axis=1,keepdims=True)
    dy=-tilt*np.cos(s.th)-sag*np.exp(-(s.th/.7)**2);rows=[]
    for o,k in ((-.003,.5),(thick*.75,.5),(thick,.40),(thick,-.40),(thick*.75,-.5),(-.003,-.5)):
        q=base+d*(o+wave*np.sin(k*19));q[:,1]+=h*k+dy;rows.append(q)
    p=pc.grid(np.array(rows),code=code);p["E"]=np.abs(np.abs(np.array([.5,.5,.40,-.40,-.5,-.5]))-.5)[:,None]*h*np.ones((6,len(s.th)));p["U"]=np.broadcast_to(s.th*.16,p["U"].shape);p["L"]=p["U"];return base,d,dy
def at(s,base,d,ang,out=0.):
    i=int(round((np.radians(ang)+PI)/TAU*s.N))%s.N;return base[i]+d[i]*out,d[i]
def plate(pc,c,n,up,pts,thick=.003,code=3,W=None,keep=None):
    """Flat ornament: outline (x,y) list extruded along n."""
    n=np.asarray(n,float)/np.linalg.norm(n);up=np.asarray(up,float);x=np.cross(up,n);x/=np.linalg.norm(x);y=np.cross(n,x);o=np.array(pts+[pts[0]]);cen=o[:-1].mean(0)
    f=lambda k,z:c+np.outer(cen[0]+(o[:,0]-cen[0])*k,x)+np.outer(cen[1]+(o[:,1]-cen[1])*k,y)+n*z
    pc.grid(np.array([f(0,thick),f(.86,thick),f(1,thick*.6),f(1,-.002)]),code=code,W=W,keep=keep)
def circle(r,n=14,sx=1.):a=np.arange(n)/n*TAU;return [(r*sx*np.cos(t),r*np.sin(t)) for t in a]
def fringe(s,pc,p,length,code=0,n=90,seed=2,w=.0035,side=None):
    """Hide fringe hanging from the lower edge of a grid."""
    g=np.random.default_rng(seed);E=p["P"][-1];C=len(E);W=s.b.weights(E)
    for t in (np.arange(n)+.5)/n*(C-1):
        i=int(t);q=E[i]*(1-t+i)+E[min(i+1,C-1)]*(t-i);tg=E[min(i+1,C-1)]-E[i];tg/=max(np.linalg.norm(tg),1e-9);l=length*g.uniform(.7,1.1);k=g.normal(0,.25,2)
        dn=np.array([0,-1.,0]);out=np.cross(tg,dn);ys=np.linspace(-.006,l,5)
        a=q+dn*ys[:,None]+tg*(np.sin(ys/l*2)*k[0]*l*.35)[:,None]+out*(np.sin(ys/l*2)*k[1]*l*.35)[:,None]
        ww=w*np.array([1,1,.95,.8,.45]);G=np.stack([a-tg*ww[:,None],a+tg*ww[:,None]+out*.0012],1);pp=pc.grid(G,code=code,W=np.repeat(W[i][None],10,0));pp["orient"]=False
def fur_edge(s,pc,E,length=.035,n=260,seed=1,down=(0,-1,0),W=None,out=.4,code=4,w=.004,cen=None):
    """Tufts along an edge line so that fur breaks up the outline."""
    g=np.random.default_rng(seed);C=len(E);Wt=s.b.weights(E) if W is None else None;dn=np.array(down,float);cen=E.mean(0) if cen is None else cen;G=[];WW=[]
    for t in g.uniform(0,C-1.001,n):
        i=int(t);q=E[i]*(1-t+i)+E[i+1]*(t-i);tg=E[i+1]-E[i];tg/=max(np.linalg.norm(tg),1e-9);o=q-cen;o[1]*=.2;o/=max(np.linalg.norm(o),1e-9);l=length*g.uniform(.5,1.15)
        d=dn+o*out*g.uniform(.4,1.5)+tg*g.normal(0,.35);d/=np.linalg.norm(d);ys=np.array([-.25,.2,.65,1.])*l;a=q+d*ys[:,None]+dn*(ys[:,None]/l)**2*l*.25;ww=w*np.array([1.,1.1,.7,.08])
        G.append(np.stack([a-tg*ww[:,None],a+o*w*.6,a+tg*ww[:,None]],1))
        if Wt is not None:WW.append(Wt[i])
    for k,q in enumerate(G):
        pp=pc.grid(q,code=code,W=(np.repeat(WW[k][None],12,0) if Wt is not None else W));pp["orient"]=False
def lace(s,pc,P,rows,cols,step,half,code=2,r=.0018,cross=True):
    """Criss-cross lacing over two neighbouring columns of a grid."""
    pts=[]
    for k,i in enumerate(range(rows[0],rows[1],step)):
        c=cols[0] if k%2 else cols[1];pts.append(P[i,c%P.shape[1]])
    pts=np.array(pts);c=np.array([0,0,s.zc]);d=pts-c;d[:,1]=0;d/=np.linalg.norm(d,axis=1,keepdims=True);pts=pts+d*.002
    pts2=pts.copy();a=P[list(range(rows[0],rows[1],step))];pts2=np.array([a[k,(cols[1] if k%2 else cols[0])%P.shape[1]] for k in range(len(a))])+d*.002
    tube(pc,pts,r,6,code)
    if cross:tube(pc,pts2,r,6,code)
def yoke(P,s,ylim):return P

# ------------------------------------------------------------------ cloth
def top(s,pc,hem,sl,ease=.014,neck=None,belt=None,flare=.18,nf=13,amp=.026,seed=3,cuff=None,wide=0.,code=0,curve=None,wave=0.,fitted=0.,sleeveflare=0.,simtop=1.30,blouse=.012,wr=.004,front=None,sim=True):
    neck=neck or ((.093,.084,.074) if s.m else (.086,.092,.070))
    p=torso(s,pc,hem,ease,neck,belt,flare,nf,amp,seed,code,hemwave=wave,hemcurve=curve,fitted=fitted,blouse=blouse,front=front)
    if sim:pins(s,p,*([belt] if belt else []),top=simtop if s.m else simtop-.02)
    if sl:
        for sd in "lr":
            q=sleeve(s,pc,sd,sl,ease,cuff,code,seed+5,wr,flare=sleeveflare)
            if sim:pins(s,q,root=True,last=3 if cuff is not None else 0)
    return p
def finish(pc,sel=None):
    for p in list(pc.parts):
        if p.get("kind") in ("torso","sleeve","leg"):hemroll(pc,p,("bottom","top") if p["kind"]=="torso" else ("bottom",))

def shirt(s,pc):
    top(s,pc,.70 if s.m else .22,1.0,.008,(.088,.074,.07) if s.m else (.10,.085,.075),1.10 if s.m else None,.10 if s.m else .13,15,.014,11,.005,blouse=.004);yield
    finish(pc)
def buckskin(s,pc):
    r=np.random.default_rng(4)
    p=top(s,pc,.70 if s.m else .50,.62 if s.m else .40,.015,None,1.08,.13,9,.016,21,None,wave=.018,sleeveflare=.014,blouse=.008,curve=(lambda t:-.03*np.cos(2*t)));yield
    ps=list(pc.parts);fringe(s,pc,ps[0],.055,n=110)
    for q in ps[1:]:fringe(s,pc,q,.035,n=34,seed=5)
    P=ps[0]["P"];lace(s,pc,P,(1,13),(s.N//2-3,s.N//2+3),2,1)
    i=17;a=P[i]*1.;c=np.array([0,a[:,1].mean(),s.zc]);fr=[];E=P[24].copy();d=E-np.array([0,0,s.zc]);d[:,1]=0;d/=np.linalg.norm(d,axis=1,keepdims=True)
    fringe(s,pc,{"P":np.array([E+d*.004])},.045,n=120,seed=9);finish(pc)
def furvest(s,pc):
    p=top(s,pc,.92,0,.028,(.10,.09,.08),None,.06,8,.008,31,None,wave=.02,front=(lambda y:(16+10*(1.4-y),)*2),sim=False);p["code"]=np.full(p["P"].shape[:2],0.);yield
    P=p["P"];fur_edge(s,pc,P[-1],.05,240,1);fur_edge(s,pc,P[:,0],.03,90,2,(0,-.4,0));fur_edge(s,pc,P[:,-1],.03,90,3,(0,-.4,0));fur_edge(s,pc,P[0],.03,120,4,(0,.6,0),out=1.)
    cs=[];
    for sg in (1,-1):
        S=s.b.jp["upperarm_l"]*np.array([sg,1,1]);a=np.linspace(0,TAU,40);R=.092 if s.m else .078
        e=np.stack([np.full(40,S[0]-sg*.004),S[1]-.012+R*np.cos(a),S[2]+.008+R*np.sin(a)],-1);fur_edge(s,pc,e,.045,150,7,(sg*1.,-.5,0),cen=e.mean(0)-np.array([sg*.1,0,0]))
    hemroll(pc,p,("bottom",),.02,.01)
def tunic_short(s,pc):
    top(s,pc,.66 if s.m else .20,.36 if s.m else .40,.014,None,1.10 if s.m else 1.13,.16,13,.026 if s.m else .034,41,None,sleeveflare=.016);yield
    finish(pc)
def wrap(s,pc):
    p=torso(s,pc,.62,.016,None,1.10,.13,11,.02,51,top=1.30);pins(s,p,1.10,top=1.29);yield
    P=p["P"];b=P[2];i=s.N//2
    for sg,a,bk in ((1,38,150),(-1,38,150)):
        f=P[1,int((np.radians(a*sg)+PI)/TAU*s.N)%s.N];k=P[1,int((np.radians(bk*sg)+PI)/TAU*s.N)%s.N];x=sg*(s.sx-.075);y=1.505 if s.m else 1.46
        pts=np.array([f+[0,-.03,.006],f+[0,.05,.004],[x,y-.035,.045],[x,y,-.035],[x,y-.03,-.105],k+[0,.03,-.006],k+[0,-.03,-.006]]);t=np.linspace(0,6,40);pp=np.stack([np.interp(t,range(7),pts[:,q]) for q in range(3)],-1);pp=gaussian_filter(pp,(2.2,0),mode="nearest")
        # keep the strap on the skin
        dd,ii=s.b.tree.query(pp);sp=s.b.sp[ii];o=pp-np.array([x*.9,1.36,-.02]);o/=np.linalg.norm(o,axis=1,keepdims=True);pp=np.where((((pp-sp)*o).sum(1)<.012)[:,None],sp+o*.013,pp)
        up=o;w=.021;tn=np.gradient(pp,axis=0);tn/=np.linalg.norm(tn,axis=1,keepdims=True);sd=np.cross(tn,up);G=np.stack([pp-sd*w-up*.003,pp-sd*w,pp+up*.004,pp+sd*w,pp+sd*w-up*.003],1);q=pc.grid(G);q["orient"]=False
        plate(pc,pp[6]+up[6]*.006,up[6],[0,1,0],circle(.017),.007,3)
    finish(pc)
def blouse(s,pc):
    top(s,pc,1.06,.55,.010,(.12,.075,.07),None,.02,9,.006,61,None,sleeveflare=.004,fitted=.4,sim=False,wr=.006);yield
    finish(pc)
def tunic(s,pc):
    top(s,pc,.56 if s.m else .16,.98,.016,None,1.09 if s.m else 1.13,.20,13,.030,3,.007);yield
    finish(pc)
def peplos(s,pc):
    p=torso(s,pc,.09,.018,(.135,.10,.10),1.13,.16,17,.036,71);pins(s,p,1.13,top=1.30)
    q=torso(s,pc,1.165,.030,(.135,.10,.10),None,.05,15,.014,72);pins(s,q,top=1.36);yield
    for sg in (1,-1):
        c=np.array([sg*.112,s.b.jp["neck_01"][1]-.022,.028]);dd,ii=s.b.tree.query(c);c=s.b.sp[ii];n=np.array([sg*.15,.55,.8]);n/=np.linalg.norm(n);plate(pc,c+n*.036,n,[0,1,0],circle(.022,18),.006,3);rivets(pc,[c+n*.041],[n],.008,3,None)
        tube(pc,np.array([c+n*.04+np.array([0,.035,-.01]),c+n*.043,c+n*.036+np.array([0,-.045,.004])]),[.002,.0028,.0012],6,3)
    finish(pc)
def cote(s,pc):
    p=top(s,pc,.46,1.0,.012,(.078,.066,.066),1.08,.24,15,.036,81,.004,fitted=.3,blouse=.003);yield
    P=p["P"];m=s.N//2;ys=P[:,m,1]
    for y in np.arange(1.47,.92,-.032):
        k=np.argmin(abs(ys-y));c=P[k,m];n=np.array([0,.0,1.]);rivets(pc,[c+n*.001],[n],.0062,3,None)
    for sd in "lr":
        q=[z for z in pc.parts if z.get("side")==sd][0]["P"]
        for k in range(-22,-2,3):c=q[k].mean(0);i=int(.55*q.shape[1]);v=q[k,i]-c;v/=np.linalg.norm(v);rivets(pc,[q[k,i]],[v],.0045,3,None)
    finish(pc)
def robe(s,pc):
    top(s,pc,.10,.98,.020,(.082,.070,.068),1.08,.17,17,.040,91,None,sleeveflare=.050,blouse=.014);yield
    finish(pc)
def kirtle(s,pc):
    p=top(s,pc,.035,1.0,.010,(.128,.105,.085),1.14,.30,19,.060,95,.004,blouse=.0,fitted=.6);yield
    P=p["P"];m=s.N//2;ys=P[:,m,1];k0=np.argmin(abs(ys-1.36));k1=np.argmin(abs(ys-1.10));lace(s,pc,P,(max(k0,2),k1),(m-2,m+2),2,1,7,.0016);finish(pc)
# ------------------------------------------------------------------ legs
def pelvis(s,pc,top_y,bot,ease,code=0,seed=1,sim=False):
    p=torso(s,pc,bot,ease,None,None,.0,9,.002,seed,code,top=top_y,edge=False);return p
def legs(s,pc,y1,ease,cuff,seed,wr=.004,flare=0.,code=0,wrapn=0,sim=False,y0=None):
    for sd in "lr":
        q=leg(s,pc,sd,y0 or s.crotch+.07,y1,ease,code,seed,wr,cuff,flare=flare,wrapn=wrapn)
        if sim:
            y=q["P"][...,1];q["pin"]=np.maximum(smooth(s.crotch-.12,s.crotch-.03,y),1-smooth(y1+.015,y1+.05,y) if cuff is not None else 0*y);q["pin"][q["pin"]<.06]=0
def trousers(s,pc):
    pelvis(s,pc,1.08,s.crotch-.035,.012);legs(s,pc,.12,.020,.008,101,.005,.004,sim=True);yield
    finish(pc)
def hose(s,pc):
    pelvis(s,pc,1.07,s.crotch-.03,.007);legs(s,pc,.09,.0045,None,102,.0016);yield
    finish(pc)
def leggings(s,pc):
    legs(s,pc,.10,.012,None,103,.004,.006,y0=s.crotch-.02);yield
    ps=[p for p in pc.parts]
    for p,sd in zip(ps,"lr"):
        sg=1 if sd=="l" else -1;P=p["P"];C=P.shape[1];i=int((.25*sg+.5)*(C-1));E=P[2:-1,i];W=s.b.weights(E);g=np.random.default_rng(3)
        for k in range(0,len(E)-1):
            for _ in range(2):
                q=E[k];l=g.uniform(.03,.05);ys=np.linspace(0,l,4);o=np.array([sg*.35,-1,g.normal(0,.3)]);o/=np.linalg.norm(o);a=q+o*ys[:,None]+np.array([0,-1,0])*(ys[:,None]**2*6);w=np.array([.004,.004,.0035,.0015]);G=np.stack([a-np.array([0,0,1])*w[:,None],a+np.array([0,0,1])*w[:,None]],1);z=pc.grid(G,W=np.repeat(W[k][None],8,0));z["orient"]=False
    loincloth(s,pc,True);finish(pc)
def loincloth(s,pc,part=False):
    if not part:legs(s,pc,.74,.007,None,104,.002)
    pelvis(s,pc,1.075,s.crotch-.03,.009);band(s,pc,1.062,.026,.011,2)
    for sg,z0 in ((1,.0),(-1,.0)):
        x=np.linspace(-.085,.085,17);ys=np.linspace(1.055,.66 if sg>0 else .62,34);th=np.arctan2(x,.1);rows=[]
        for y in ys:
            r=s.body_r(np.array([max(y,.80)]))[0];z=np.interp((0 if sg>0 else PI)+np.arctan2(x,sg*.12)*1 if sg>0 else PI-np.abs(np.arctan2(x,.12)),s.th,r);k=1.054-y;rows.append(np.stack([x*(1+k*.25),np.full(17,y)+.01*np.cos(x*70)*(y<.68),s.zc+sg*(z*np.sqrt(np.clip(1-(x/.22)**2,0,1))+.017+.004*np.sin(x*60+y*9)*k*3)],-1))
        q=pc.grid(np.array(rows),code=0);q["orient"]=False;q["kind"]="flap"
        if part:fringe(s,pc,q,.04,n=26,seed=8)
def loin(s,pc):loincloth(s,pc);yield
def kilt(s,pc):
    p=torso(s,pc,.60,.013,None,None,.16,15,.022,111,top=1.08);pins(s,p,top=1.05);yield
    finish(pc);band(s,pc,1.065,.03,.018,2)
def cordskirt(s,pc):
    y0,y1=1.02,.60;base=ring_at(s,y0,.012);band(s,pc,y0,.022,.010,0);g=np.random.default_rng(6);n=150;R=s.body_r(np.linspace(y0,y1,12))
    cur=np.maximum.accumulate(R,0)+.014
    for k in range(n):
        a=k/n*TAU-PI;ys=np.linspace(y0,y1-g.uniform(0,.012),12);r=np.array([np.interp(a,s.th,cur[i]) for i in range(12)])+np.linspace(0,.012+.012*(k%2),12);aa=a+np.linspace(0,1,12)*g.normal(0,.015)
        tube(pc,np.stack([r*np.sin(aa),ys,s.zc+r*np.cos(aa)],-1),np.r_[np.full(11,.0052),.0062],5,1 if k%2 else 0)
    b=ring_at(s,y1+.02,.0);r=cur[-1]+.018;q=np.stack([r*np.sin(s.th),np.full(len(s.th),y1+.022),s.zc+r*np.cos(s.th)],-1);tube(pc,q,.004,6,0);yield
def hideskirt(s,pc):
    p=torso(s,pc,.56,.013,None,None,.12,8,.012,121,top=1.06,hemwave=.02);pins(s,p,top=1.04);yield
    fringe(s,pc,p,.05,n=100);finish(pc);band(s,pc,1.05,.022,.018,2)
def skirt(s,pc):
    p=torso(s,pc,.06,.013,None,None,.25,19,.050,131,top=1.13);pins(s,p,top=1.11);yield
    finish(pc);band(s,pc,1.125,.028,.016,1)
def wraps(s,pc):
    legs(s,pc,.10,.006,None,141,.0,wrapn=13,y0=.50);yield
    for sd in "lr":q=[p for p in pc.parts if p.get("side")==sd][0]["P"];tube(pc,q[2]*1.0,.004,6,7,closed=False)
# ------------------------------------------------------------------ feet
def ties(s,pc,y,sd,out,r=.0026,turns=1,code=7):
    b=s.b;sg=1 if sd=="l" else -1
    P=[p for p in pc.parts if p.get("side")==sd or p.get("sd")==sd][0]["P"]
    k=np.argmin(abs(P[:,:,1].mean(1)-y));c=P[k].mean(0);q=P[k];d=q-c;d/=np.linalg.norm(d,axis=1,keepdims=True);tube(pc,q+d*out,r,6,code,keep=["calf","foot"])
def shoes_(s,pc,top_,fur=False,**k):
    for sd in "lr":q=shoe(s,pc,sd,top_,**k);q["sd"]=sd
def moccasin(s,pc):
    shoes_(s,pc,.17,ease=.007,shaft=.007,sole=.0,slouch=.003);yield
    for sd in "lr":
        ties(s,pc,.13,sd,.002)
        P=[p for p in pc.parts if p.get("sd")==sd][0]["P"];fur_edge(s,pc,P[0],.018,70,3,(0,-.5,0),out=.9,w=.003)
def furboots(s,pc):
    shoes_(s,pc,.36,ease=.010,shaft=.016,slouch=.004);yield
    for sd in "lr":
        P=[p for p in pc.parts if p.get("sd")==sd][0]["P"];[p for p in pc.parts if p.get("sd")==sd][0]["code"][:26]=4;fur_edge(s,pc,P[0],.035,130,3,(0,-.7,0),out=.9)
        for y in (.15,.20,.25,.30):ties(s,pc,y,sd,.003,.003,code=2)
def shoes(s,pc):
    shoes_(s,pc,.125,ease=.0065,shaft=.006,toe=.004);yield
    for sd in "lr":ties(s,pc,.112,sd,.001,.0024,code=2)
def boots(s,pc):
    shoes_(s,pc,.34,ease=.0075,shaft=.012,toe=.006,slouch=.004);yield
    for sd in "lr":
        ties(s,pc,.145,sd,.002,.004,code=2);ties(s,pc,.325,sd,.001,.0035,code=2)
# ------------------------------------------------------------------ belts, outer
def pouch(s,pc,base,d,ang,y,w=.045,h=.06,code=2,flap=True):
    c,n=at(s,base,d,ang,.02);c=c.copy();c[1]=y;up=np.array([0,1.,0]);x=np.cross(up,n);rows=[]
    for t in np.linspace(0,PI,9):
        k=np.sin(t);yy=-h*(1-np.cos(t))/2;a=np.arange(17)/16*TAU;rows.append(c+np.outer(np.cos(a),x)*w*(.35+.65*k**.6)*(.9 if t<1 else 1)+np.outer(np.sin(a),n)*.018*k**.7+up*yy)
    pc.grid(np.array(rows),code=code,keep=["pelvis","spine_01"])
    if flap:plate(pc,c+n*.020-up*h*.30,n,up,[(-w*.95,.02),(w*.95,.02),(w*.9,-.012),(w*.4,-.026),(-w*.4,-.026),(-w*.9,-.012)],.003,code,keep=["pelvis","spine_01"]);rivets(pc,[c+n*.023-up*(h*.30+.018)],[n],.005,3,None)
def buckle(s,pc,base,d,y,h):
    c,n=at(s,base,d,0,.006);c=c.copy();c[1]=y
    a=np.linspace(0,TAU,28);x=np.array([1.,0,0]);up=np.array([0,1.,0]);tube(pc,c+np.outer(np.cos(a),x)*h*.62+np.outer(np.sin(a),up)*h*.66+n*.004,.0032,8,3,closed=False);tube(pc,np.array([c-x*h*.6+n*.006,c+x*h*.66+n*.008]),.0022,6,3)
    # hanging strap end
    xs=np.linspace(0,1,12);pth=np.stack([c[0]+.03+.012*xs,c[1]+.0-.17*xs**1.3,c[2]+.007+.012*np.sin(xs*2.6)],-1);G=np.stack([pth-x*h*.38,pth-x*h*.38+n*.003,pth+x*h*.38+n*.003,pth+x*h*.38],1);q=pc.grid(G,code=2,keep=["pelvis","spine_01"]);q["orient"]=False
    plate(pc,pth[-1]+n*.003,n,up,[(-h*.42,.012),(h*.42,.012),(h*.42,-.01),(0,-.02),(-h*.42,-.01)],.003,3,keep=["pelvis","spine_01"])
def belt(s,pc,ease=.030):
    y=1.09 if s.m else 1.13;b,d,_=band(s,pc,y,.032,ease,2,.005,sag=.0);buckle(s,pc,b,d,y,.032);pouch(s,pc,b,d,-62,y-.005)
    for a in range(70,300,24):c,n=at(s,b,d,a if a<180 else a-360,.0052);rivets(pc,[c],[n],.0035,3,None)
    yield
def hidebelt(s,pc):
    y=1.08;b,d,_=band(s,pc,y,.024,.028,2,.004,wave=.002);pouch(s,pc,b,d,55,y,.05,.075)
    c,n=at(s,b,d,8,.008)
    for k,l in ((-.012,.15),(.012,.12)):tube(pc,np.array([c,c+[k,-.03,.006],c+[k*1.6,-l,.004]]),.0028,6,2,keep=["pelvis"])
    c,n=at(s,b,d,-70,.02);tube(pc,np.array([c+[0,.03,0],c,c+[0,-.10,0]]),[.011,.013,.007],10,2,keep=["pelvis","spine_01"]);tube(pc,np.array([c+[0,.03,0],c+[0,.09,0]]),[.010,.0085],10,5,keep=["pelvis","spine_01"]);yield
def beltknife(s,pc):
    y=1.09 if s.m else 1.13;b,d,_=band(s,pc,y,.030,.030,2,.005);buckle(s,pc,b,d,y,.030);c,n=at(s,b,d,-58,.024);t=np.array([.25,-1,.1]);t/=np.linalg.norm(t)
    tube(pc,np.array([c-t*.01,c+t*.05,c+t*.16,c+t*.17]),[.017,.016,.008,.004],10,2,keep=["pelvis","spine_01"],flat=.45,up=n);tube(pc,np.array([c-t*.10,c-t*.09,c-t*.05,c-t*.012]),[.010,.013,.0105,.012],10,6,keep=["pelvis","spine_01"],flat=.8,up=n);pouch(s,pc,b,d,64,y-.004);yield
def sash(s,pc):
    y=1.10;b,d,_=band(s,pc,y,.055,.030,0,.006);c,n=at(s,b,d,-28,.012);x=np.array([1.,0,0])
    tube(pc,np.array([c-x*.02,c,c+x*.02]),[.014,.019,.014],10,0)
    for k,l,a in ((-.022,.30,.0),(.020,.25,.3)):
        xs=np.linspace(0,1,18);r=s.body_r(1.09-l*xs);th=np.radians(-28)+k*2;rad=np.array([np.interp(th,s.th,q) for q in np.maximum.accumulate(r,0)])+.042
        p=np.stack([rad*np.sin(th)+k*xs,1.09-l*xs,s.zc+rad*np.cos(th)],-1);w=np.linspace(.013,.026,18);t=np.array([np.cos(th),0,-np.sin(th)]);G=np.stack([p-t*w[:,None],p-t*w[:,None]*.3+n*.006,p+t*w[:,None]*.35-n*.002,p+t*w[:,None]],1);q=pc.grid(G);q["orient"]=False;fringe(s,pc,q,.03,n=9,w=.0022,code=0)
    yield
def cloakish(s,pc,hem,ease,g0,g1,seed,flare=.12,nf=9,amp=.03,neck=(.092,.088,.078),asym=0.,frames=1):
    f=lambda y:(g0+(g1-g0)*smooth(1.50,1.22,y)+asym*(1-smooth(1.2,1.5,y)*0),g0+(g1-g0)*smooth(1.50,1.22,y)-asym)
    p=torso(s,pc,hem,ease,neck,None,flare,nf,amp,seed,front=f);P=p["P"];keep=["spine","pelvis","neck","clavicle"]
    W=s.b.weights(P.reshape(-1,3),k=24,keep=keep,power=1.);leg_=smooth(.95,.45,P[...,1]).ravel()[:,None]*.5;Wl=s.b.weights(P.reshape(-1,3),k=24,keep=["pelvis","thigh"],power=1.);W=W*(1-leg_)+Wl*leg_
    p["W"]=W;p["W0"]=W.reshape(P.shape[0],P.shape[1],-1);y=P[...,1];y=y+(0 if s.m else .035);p["pin"]=smooth(1.455,1.51,y);p["pin"][p["pin"]<.06]=0;return p
def cloak(s,pc):
    p=cloakish(s,pc,.40,.034,30,108,151,.16,9,.045,asym=0);yield
    P=p["P"];a,b=P[3,1],P[3,-2]
    for q in (a,b):n=np.array([0,.45,.9]);plate(pc,q+n*.006,n,[0,1,0],circle(.020,18),.006,3,W="spine_03")
    t=np.linspace(0,1,14);c=a[None]*(1-t[:,None])+b[None]*t[:,None];c[:,1]-=.03*np.sin(PI*t);c[:,2]+=.012+.028*np.sin(PI*t);tube(pc,c,.0035,7,7,W="spine_03");finish(pc)
def furcape(s,pc):
    p=cloakish(s,pc,.95,.042,26,70,161,.10,7,.012);p["pin"]=None;p["code"][:]=0;yield
    P=p["P"];fur_edge(s,pc,P[-1],.06,330,1,out=.5,w=.006);fur_edge(s,pc,P[:,0],.045,130,2,(0,-.8,0),w=.005);fur_edge(s,pc,P[:,-1],.045,130,3,(0,-.8,0),w=.005);fur_edge(s,pc,P[0],.045,200,4,(0,.35,0),out=1.,w=.005)
    g=np.random.default_rng(2)
    for k in range(6,len(P)-4,5):fur_edge(s,pc,P[k]*1.,.045,150,10+k,(0,-1,0),out=.35,w=.006)
    a,b=P[4,1],P[4,-2];t=np.linspace(0,1,10);c=a[None]*(1-t[:,None])+b[None]*t[:,None];c[:,2]+=.02;tube(pc,c,.004,7,2,W="spine_03");tube(pc,np.array([c[5]+[-.025,0,.006],c[5]+[.025,0,.006]]),[.007,.006],8,5,W="spine_03")
def mantle(s,pc):
    p=cloakish(s,pc,.22,.034,26,100,171,.19,11,.055);yield
    P=p["P"];a,b=P[2,1],P[2,-2]
    for q in (a,b):n=np.array([0,.45,.9]);plate(pc,q+n*.006,n,[0,1,0],[(-.018,0),(0,.02),(.018,0),(0,-.02)],.005,3,W="spine_03")
    t=np.linspace(0,1,14);c=a[None]*(1-t[:,None])+b[None]*t[:,None];c[:,1]-=.02*np.sin(PI*t);c[:,2]+=.012+.03*np.sin(PI*t);tube(pc,c,.003,7,7,W="spine_03");finish(pc)
def surcoat(s,pc):
    p=torso(s,pc,.42 if s.m else .12,.034,(.098,.085,.078),1.09 if s.m else None,.20,13,.034,181,blouse=.010);pins(s,p,*([1.09] if s.m else []),top=1.36);yield
    finish(pc)
def shawl(s,pc):
    p=cloakish(s,pc,1.02,.036,14,30,191,.04,9,.010,(.105,.10,.085));p["pin"]=None;yield
    fringe(s,pc,p,.05,n=120,w=.0016);n=np.array([0,.3,.95]);c=p["P"][10,0];plate(pc,c*[0,1,1]+n*.012,n,[0,1,0],circle(.02,18),.006,3);finish(pc)
def apron(s,pc):
    y1=.52 if s.m else .30;x=np.linspace(-1,1,31);rows=[];y0=1.34 if s.m else 1.10;ys=np.linspace(y0,y1,64);cur=0
    R=np.maximum.accumulate(np.where((ys[:,None]<1.1),s.body_r(ys),0),0);R=np.where(R>0,R,s.body_r(ys))
    for i,y in enumerate(ys):
        w=np.radians(np.interp(y,[.5,1.02,1.12,1.34],[76,80,74,44]));a=x*w;r=np.interp(a,s.th,R[i])+.044+max(0,1.0-y)*(.05 if s.m else .13)+.005*np.sin(a*11+1)*smooth(1.0,.6,y);rows.append(np.stack([r*np.sin(a),np.full(31,y),s.zc+r*np.cos(a)],-1))
    q=pc.grid(np.array(rows));dv=np.linalg.norm(np.diff(q["P"],axis=1),axis=2);cu=np.concatenate([np.zeros((64,1)),np.cumsum(dv,1)],1);q["E"]=np.minimum(np.minimum(cu,cu[:,-1:]-cu),(ys-y1)[:,None]);q["orient"]=False;band(s,pc,1.09,.022,.036,2)
    if s.m:
        for sg in (1,-1):a=q["P"][0,0 if sg<0 else -1];nk=s.b.jp["neck_01"];pts=np.array([a,[sg*.092,nk[1]-.045,.062],[sg*.088,nk[1]+.012,-.02],[sg*.05,nk[1]+.012,-.095],[0,nk[1]+.0,-.112]]);t=np.linspace(0,4,26);pp=gaussian_filter(np.stack([np.interp(t,range(5),pts[:,k]) for k in range(3)],-1),(1.4,0),mode="nearest");tube(pc,pp,.0055,7,2,flat=.4)
    yield
