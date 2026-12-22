"""Armour, helmets, hats, jewellery and hair coverings."""
import numpy as np
from loft import *
from cuts import *
def H(s,y):return y if s.m else y-.047
def cap(s,pc,rows,n=72,code=0,W="Head",shape=None):
    """Rows (y, radius factor[, dz]) round an oval head."""
    k=s.hk;a=np.arange(n+1)/n*TAU-PI;out=[]
    for r in rows:
        y,f=r[0],r[1];dz=r[2] if len(r)>2 else 0;rx,rf,rb=.0965*k*f,.112*k*f,.110*k*f
        z=np.where(np.cos(a)>0,rf,rb);q=np.stack([rx*np.sin(a),np.full(n+1,H(s,y)),s.hz-.004+dz+z*np.cos(a)],-1)
        if shape is not None:q=shape(q,a,y)
        out.append(q)
    p=pc.grid(np.array(out),code=code,W=W);p["kind"]="cap";return p
def crown(yb,yt,base=1.,p=2.,n=16,top=.02):
    """Dome profile from the brow to the top, p=2 round, below 2 pointed, above flat."""
    t=np.linspace(1,0,n);return [(yb+(yt-yb)*q,max(base*(1-q**p)**(1/ (p if p>1.4 else 1.25)),top*(q<1))) for q in np.sin(t*PI/2)]
def edge_roll(s,pc,p,row=-1,r=.0032,code=3):
    P=p["P"][row];return tube(pc,P,r,7,code,W="Head")
def cheek(s,pc,code=3,h=.105,w=26,y0=1.70,az=66,out=1.03,shape=1.):
    k=s.hk
    for sg in (1,-1):
        rows=[];n=15
        for i,t in enumerate(np.linspace(0,1,14)):
            y=H(s,y0-h*t);wd=np.radians(w*(1-.25*t*shape-.9*max(0,t-.72)**1.4*2));c=np.radians(az-14*t);x=np.linspace(-1,1,n);a=c+x*wd;f=out*(1-.12*t**1.5)
            rows.append(np.stack([sg*.0965*k*f*np.sin(a),y+.0*x-.012*(1-x)*t,s.hz-.004+.112*k*f*np.cos(a)],-1))
        G=np.array(rows);q=pc.grid(G,code=code,W="Head");c=G.mean((0,1))*[0,1,0];inn=G*[.965,1,.965]
        pc.grid(np.array([G[-1],inn[-1]]),code=code,W="Head");tube(pc,np.concatenate([G[:,0],G[-1],G[::-1,-1]]),.0022,6,code,W="Head")
        rivets(pc,[G[1,7],G[1,3],G[1,11]],[G[1,7]-c]*3,.004)
def crest(s,pc,a0,a1,h,w=.012,yb=1.78,r=.112,code=4,cz=0.,across=False,holder=True,lean=0.):
    """Fan of horsehair on a ridge over the crown."""
    g=np.random.default_rng(3);cy,k=H(s,1.725),s.hk
    def pt(a,q):
        v=np.array([0,np.sin(a),np.cos(a)]);p=np.array([0,cy,s.hz+cz])+v*q*k
        return p[[2,1,0]]-np.array([s.hz+cz,0,0])+np.array([0,0,s.hz+cz]) if across else p
    A=np.linspace(np.radians(a0),np.radians(a1),46)
    if holder:tube(pc,np.array([pt(a,r+.004) for a in A]),.006,8,3,W="Head")
    for lay in range(5):
        x=(lay-2)/2*w;ax=np.array([0,0,1.]) if across else np.array([1.,0,0])
        G=[]
        for a in A:
            hh=h*(1-.35*abs((a-A[0])/(A[-1]-A[0])*2-1)**3)*g.uniform(.93,1.04);G.append([pt(a-lean*q*q,r+hh*q)+ax*x*(1+.6*q) for q in (0,.35,.7,1.)])
        q=pc.grid(np.array(G),code=code,W="Head");q["orient"]=False
        for _ in range(60):
            a=g.uniform(A[0],A[-1]);b=a+g.normal(0,.03);tip=pt(b,r+h*g.uniform(.95,1.10))+ax*x*1.6;m=pt(a,r+h*.6)+ax*x*1.3;d=pt(a+.02,r+h*.6)-pt(a,r+h*.6);z=pc.grid(np.array([[m-d,m+d],[tip-d*.1,tip+d*.1]]),code=code,W="Head");z["orient"]=False
def plume(s,pc,base,l=.22,code=4,back=.12,seed=1):
    g=np.random.default_rng(seed)
    for _ in range(70):
        a=g.uniform(0,TAU);o=np.array([np.cos(a),0,np.sin(a)])*g.uniform(0,.010);k=g.uniform(.75,1.1);t=np.linspace(0,1,8);sp=g.normal(0,.03,2)
        p=base+o+np.stack([sp[0]*t**1.5+o[0]*t*1.5,.07*np.sin(t*2.2)*k-l*.75*t**2.2*k,-back*t*k+sp[1]*t+o[2]*t],-1);w=.0045*np.array([.6,1,1.1,1.1,1,.8,.5,.1]);q=pc.grid(np.stack([p-np.array([1,0,0])*w[:,None],p+np.array([1,0,.4])*w[:,None]],1),code=code,W="Head");q["orient"]=False
# ------------------------------------------------------------------ helmets
def boartusk(s,pc):
    p=cap(s,pc,[(1.835,.02),(1.834,.22)]+crown(1.700,1.832,1.06,2.1)[2:]+[(1.69,1.06)],code=2);yield
    g=np.random.default_rng(1);k=s.hk
    for r,(y0,y1) in enumerate(((1.700,1.737),(1.734,1.771),(1.768,1.803))):
        n=26-r*4
        for i in range(n):
            a=(i+.5*(r%2))/n*TAU;h=np.linspace(0,1,7);y=y0+(y1-y0)*h;f=1.06*np.sqrt(np.clip(1-((y-1.70)/(1.838-1.70))**2.1,0,1))+.035;w=TAU/n*.46*np.sin(.35+h*2.5)**.6;aa=a+.10*np.sin(h*PI)*(1 if r%2 else -1)*.6
            cr=lambda da,o:np.stack([.0965*k*(f+o)*np.sin(aa+da),H(s,0)+y,s.hz-.004+np.where(np.cos(aa+da)>0,.112,.110)*k*(f+o)*np.cos(aa+da)],-1)
            q=pc.grid(np.stack([cr(-w,-.03),cr(-w*.6,.028),cr(0,.045),cr(w*.6,.028),cr(w,-.03)],1),code=5,W="Head")
    cheek(s,pc,2,.10,22,1.70,70,1.05);rivets(pc,[[0,H(s,1.842),s.hz-.004]],[[0,1,0]],.013,5);edge_roll(s,pc,p,-1,.0035,2)
def bellhelm(s,pc):
    p=cap(s,pc,crown(1.70,1.865,1.07,1.75)[::1]+[(1.692,1.075),(1.686,1.11)],code=3);yield
    edge_roll(s,pc,p);cheek(s,pc,3,.10);y=H(s,1.865);tube(pc,np.array([[0,y-.006,s.hz-.004],[0,y+.01,s.hz-.004],[0,y+.022,s.hz-.004],[0,y+.032,s.hz-.004]]),[.013,.006,.012,.006],14,3,W="Head",up=[1,0,0])
    for yy in (1.722,1.732,1.742):
        q=(yy-1.70)/.165;f=1.07*(1-q**1.75)**(1/1.75)+.004;k=s.hk;a=np.linspace(-PI,PI,73);tube(pc,np.stack([.0965*k*f*np.sin(a),np.full(73,H(s,yy)),s.hz-.004+np.where(np.cos(a)>0,.112,.11)*k*f*np.cos(a)],-1),.0018,6,3,W="Head")
def cresthelm(s,pc):
    def sh(q,a,y):
        t=np.clip((y-1.70)/.15,0,1);q=q.copy();return q
    p=cap(s,pc,crown(1.70,1.85,1.07,1.9)+[(1.69,1.08)],code=3,shape=sh);yield
    edge_roll(s,pc,p);A=np.linspace(np.radians(-8),np.radians(188),50);k=s.hk;cy=H(s,1.72);G=[]
    for a in A:
        up=np.sin(a);r0=.118;r1=.150+.075*max(0,np.sin(a))**1.6;v=np.array([0,np.sin(a),np.cos(a)]);c=np.array([0,cy,s.hz-.004]);G.append([c+v*r0*k*np.array([1,1.08,1])+[.010*(1),0,0],c+v*(r0+r1)*.5*k+[.0035,0,0],c+v*r1*k,c+v*(r0+r1)*.5*k-[.0035,0,0],c+v*r0*k*np.array([1,1.08,1])-[.010,0,0]])
    q=pc.grid(np.array(G),code=3,W="Head")
    pts=[g[1]+[0.003,0,0] for g in G[4:-4:3]];rivets(pc,pts,[[1,0,0]]*len(pts),.004);rivets(pc,[p_*[-1,1,1] for p_ in pts],[[-1,0,0]]*len(pts),.004);cheek(s,pc,3,.095)
def corinthian(s,pc):
    k=s.hk
    def sh(q,a,y):
        q=q.copy();t=np.clip((1.70-y)/.17,0,1);back=smooth(.3,-1,np.cos(a));q[:,2]-=t**2*.030*back;q[:,1]+=.055*t**2*back+.0;front=np.cos(a)>.0
        q[:,1]-=.022*t**2*smooth(.55,.9,np.cos(a));q[:,2]+=.010*smooth(.1,.6,t)*smooth(.8,1.,np.cos(a));return q
    rows=crown(1.70,1.845,1.10,2.2,22)+[(y,1.10+.02*np.sin((1.70-y)/.17*PI)) for y in np.linspace(1.695,1.535,30)]
    p=cap(s,pc,rows,144,3,shape=sh);yield
    # openings: eyes and the slit below the nose guard
    P=p["P"];y=P[...,1]-H(s,0);a=np.broadcast_to(np.arange(145)/144*TAU-PI,y.shape);aa=abs(a)
    eye=((aa-.40)/.215)**2+((y-1.708-.02*(aa-.4))/.0165)**2<1;slit=(y<1.688)&(aa<.085+.0*(y))&~((aa<.055)&(y>1.655));slit=(y<1.700)&(aa>.075)&(aa<.17)&(y>1.655)|((y<=1.655)&(aa<.17*(1+.0*y)));hole=eye|slit
    q=p["f"];p["f"]=q[~hole.ravel()[q].any(1)]
    cr=[]
    for sg in (1,-1):
        t=np.linspace(0,TAU,30);ang=sg*(.40+.225*np.cos(t));yy=1.708+.0185*np.sin(t)+.02*.225*np.cos(t);f=1.115;tube(pc,np.stack([.0965*k*f*np.sin(ang),H(s,0)+yy,s.hz-.004+.112*k*f*np.cos(ang)],-1),.0022,6,3,W="Head")
    edge_roll(s,pc,p,-1,.0028);crest(s,pc,35,215,.085,r=.128)
def negau(s,pc):
    p=cap(s,pc,crown(1.715,1.855,1.02,2.0)+[(1.708,1.05),(1.700,1.12),(1.693,1.27),(1.688,1.30)],code=3);yield
    edge_roll(s,pc,p,-1,.003);k=s.hk;A=np.linspace(np.radians(10),np.radians(170),40);c=np.array([0,H(s,1.715),s.hz-.004]);tube(pc,np.array([c+[0,.142*np.sin(a)*(1 if s.m else 1),.114*np.cos(a)*k] for a in A]),.0045,8,3,W="Head")
    a=np.arange(0,TAU,TAU/30);rivets(pc,np.stack([.0965*k*1.045*np.sin(a),np.full(30,H(s,1.712)),s.hz-.004+.111*k*1.045*np.cos(a)],-1),np.stack([np.sin(a),0*a,np.cos(a)],-1),.0032);crest(s,pc,30,170,.055,w=.010,r=.140)
def montefortino(s,pc):
    def sh(q,a,y):q=q.copy();b=smooth(-.2,-1,np.cos(a))*smooth(1.71,1.67,y);q[:,2]-=.055*b;q[:,1]-=.012*b;return q
    p=cap(s,pc,crown(1.70,1.850,1.06,1.95)+[(1.692,1.07),(1.684,1.08),(1.678,1.09)],code=3,shape=sh);yield
    edge_roll(s,pc,p,-1,.0035);cheek(s,pc,3,.12,27,1.69);y=H(s,1.850);tube(pc,np.array([[0,y-.006,s.hz-.004],[0,y+.008,s.hz-.004],[0,y+.020,s.hz-.004],[0,y+.028,s.hz-.004]]),[.012,.007,.013,.007],14,3,W="Head",up=[1,0,0]);plume(s,pc,np.array([0,y+.026,s.hz-.004]),.26)
def spangen(s,pc,nasal=True,mail=True):
    p=cap(s,pc,crown(1.715,1.888,1.05,1.55)+[(1.700,1.055)],code=3);yield
    k=s.hk;top=1.888
    def on(a,q,o=.014):f=1.05*max(0,(1-q**1.55))**(1/1.55)+o;return np.array([.0965*k*f*np.sin(a),H(s,1.715+.173*q),s.hz-.004+(.112 if np.cos(a)>0 else .11)*k*f*np.cos(a)])
    for a in np.arange(4)*PI/2:
        w=lambda q:.18*(1-q)**.6+.05;G=np.array([[on(a+u*w(q)/max(.25,(1-q)**.5),q) for u in (-1,-.8,0,.8,1)] for q in np.linspace(0,.985,18)]);G[:,2]*=1.0;pc.grid(G,code=3,W="Head")["orient"]=True
        for q in np.linspace(.08,.85,6):
            for u in (-.78,.78):c=on(a+u*w(q)/max(.25,(1-q)**.5),q,.016);rivets(pc,[c],[c-np.array([0,H(s,1.73),s.hz])],.0032)
    A=np.linspace(-PI,PI,73)
    b=[np.stack([.0965*k*f*np.sin(A),np.full(73,H(s,y)),s.hz-.004+np.where(np.cos(A)>0,.112,.11)*k*f*np.cos(A)],-1) for y,f in ((1.735,1.05),(1.735,1.075),(1.697,1.085),(1.697,1.05))];pc.grid(np.array(b),code=3,W="Head")
    a=np.arange(0,TAU,TAU/24);rivets(pc,np.stack([.0965*k*1.084*np.sin(a),np.full(24,H(s,1.716)),s.hz-.004+.111*k*1.084*np.cos(a)],-1),np.stack([np.sin(a),0*a,np.cos(a)],-1),.0034)
    if nasal:
        z=s.hz-.004+.112*k*1.10;ys=np.linspace(1.735,1.640,12);w=np.interp(ys,[1.64,1.65,1.735],[.012,.015,.012]);G=np.stack([np.stack([u*w,H(s,0)+ys,z+(1.735-ys)*.10+.004*(1-abs(u))],-1) for u in (-1,-.7,0,.7,1)],1);pc.grid(G,code=3,W="Head")["orient"]=False
    if mail:aventail(s,pc,1.70,60,1.10)
def capeof(s,hem,ease,n,front,seed=4):
    """Rows of cloth lying on the shoulders below a hood or mail curtain."""
    q=Piece(s,"cape");p=torso(s,q,hem,ease,(.090,.086,.086),None,.10,9,.006,seed,front=front);P=p["P"][1:];u=np.linspace(0,1,P.shape[1]);v=np.linspace(0,1,n+1)
    return np.stack([[np.interp(v,u,r[:,k]) for k in range(3)] for r in P]).transpose(0,2,1)
def aventail(s,pc,y0,open_,f0,y1=1.47,code=0):
    """Mail curtain from the helmet rim on to the shoulders."""
    n=100;g=np.radians(open_);a=np.linspace(g,TAU-g,n+1);k=s.hk;rows=[]
    for q in np.linspace(0,1,12):
        y=H(s,y0+(1.565-y0)*q);f=f0-.06*q;rows.append(np.stack([.0965*k*f*np.sin(a),np.full(n+1,y),s.hz-.004-.010*q+np.where(np.cos(a)>0,.112,.11)*k*f*np.cos(a)],-1))
    E=capeof(s,1.36,.050,n,(lambda y:(open_*.80,open_*.80)));G=np.concatenate([np.array(rows),E]);Q=gaussian_filter(G,(2.4,0,0),mode="nearest");w=np.exp(-((np.arange(len(G))-12)/5.)**2)[:,None,None];P=G*(1-w)+Q*w
    y=P[...,1]-H(s,0);w=smooth(1.60,1.50,y).reshape(-1,1);Wh=np.eye(s.b.nj)[s.b.idx["Head"]][None];Wn=s.b.weights(P.reshape(-1,3),keep=["neck","spine_03","clavicle","upperarm"]);p=pc.grid(P,code=code,W=Wh*(1-w)+Wn*w);dv=np.linalg.norm(np.diff(P,axis=0),axis=2);V=np.concatenate([np.zeros((1,n+1)),np.cumsum(dv,0)]);p["E"]=V[-1:]-V;return p
def nasal(s,pc):
    p=cap(s,pc,crown(1.70,1.892,1.07,1.6)+[(1.690,1.08)],code=3);yield
    edge_roll(s,pc,p,-1,.0042);k=s.hk;z=s.hz-.004+.112*k*1.09;ys=np.linspace(1.72,1.635,12);w=np.interp(ys,[1.635,1.645,1.69,1.72],[.014,.018,.014,.020]);G=np.stack([np.stack([u*w,H(s,0)+ys,z+(1.72-ys)*.10+.004*(1-abs(u))+.002],-1) for u in (-1,-.7,0,.7,1)],1);pc.grid(G,code=3,W="Head")["orient"]=False
    rivets(pc,[[u,H(s,1.712),z+.006] for u in (-.011,.011)],[[0,0,1]]*2,.0035);aventail(s,pc,1.70,52,1.10)
def kettle(s,pc):
    p=cap(s,pc,crown(1.735,1.862,1.06,2.0)+[(1.728,1.07),(1.722,1.16),(1.708,1.42),(1.697,1.62),(1.694,1.64)],code=3);yield
    edge_roll(s,pc,p,-1,.003);k=s.hk;a=np.arange(0,TAU,TAU/22);rivets(pc,np.stack([.0965*k*1.075*np.sin(a),np.full(22,H(s,1.735)),s.hz-.004+.111*k*1.075*np.cos(a)],-1),np.stack([np.sin(a),0*a,np.cos(a)],-1),.0034)
    A=np.linspace(np.radians(8),np.radians(172),30);c=np.array([0,H(s,1.735),s.hz-.004]);tube(pc,np.array([c+[0,.1285*np.sin(a),.119*np.cos(a)*k] for a in A]),.0035,6,3,W="Head")
    x=.0965*k;tube(pc,np.array([[x*1.03,H(s,1.72),0],[x*.98,H(s,1.65),.012],[x*.62,H(s,1.592),.045],[0,H(s,1.578),.062],[-x*.62,H(s,1.592),.045],[-x*.98,H(s,1.65),.012],[-x*1.03,H(s,1.72),0]]),.0045,6,2,W="Head")
def greathelm(s,pc):
    k=s.hk
    def sh(q,a,y):
        q=q.copy();fr=np.maximum(np.cos(a),0)**6;q[:,2]+=.030*fr*smooth(1.86,1.72,y);q[:,1]-=.045*fr*smooth(1.62,1.52,y);return q
    rows=[(1.872,.02),(1.871,.30),(1.868,.70),(1.862,.92),(1.850,1.02),(1.835,1.08),(1.80,1.14),(1.76,1.16)]+[(y,1.165+.02*(1.72-y)/.2) for y in np.linspace(1.745,1.530,34)]
    p=cap(s,pc,rows,168,3,shape=sh);yield
    P=p["P"];y=P[...,1]-H(s,0);a=np.broadcast_to(np.arange(169)/168*TAU-PI,y.shape);aa=abs(a);hole=(abs(y-1.706)<.0085)&(aa>.10)&(aa<1.0)
    br=(a>.18)&(a<.80)&(y<1.665)&(y>1.555);q=p["f"];p["f"]=q[~hole.ravel()[q].all(1)]
    # raised cross over the sight, breaths and rivets
    def on(an,yy,o=.004):
        f=1.170+o*9;fr=max(np.cos(an),0)**6;return np.array([.0965*k*f*np.sin(an),H(s,yy)-.045*fr*float(smooth(1.62,1.52,yy)),s.hz-.004+(.112 if np.cos(an)>0 else .11)*k*f*np.cos(an)+.030*fr])
    for y0,y1 in ((1.726,1.713),(1.699,1.686)):pc.grid(np.array([[on(an,yy,o) for an in np.linspace(-1.05,1.05,50)] for yy,o in ((y0,0),(y0-.002,.004),(y1+.002,.004),(y1,0))]),code=3,W="Head")
    pc.grid(np.array([[on(an,yy,.0045 if abs(an)<.10 else .0) for an in (-.12,-.095,0,.095,.12)] for yy in np.linspace(1.80,1.535,30)]),code=3,W="Head")
    for i in range(5):
        for j in range(4):
            for sg in (1,-1):c=on(sg*(.26+j*.12),1.655-i*.021+(j%2)*.010,.0015);plate(pc,c,c-np.array([0,c[1],s.hz]),[0,1,0],circle(.0032,8),.0006,6,"Head")
    for yy in (1.822,1.545):
        for an in np.arange(-PI,PI,TAU/26):
            if abs(an)<.15:continue
            c=on(an,yy,.001) if yy<1.7 else np.array([.0965*k*1.112*np.sin(an),H(s,yy),s.hz-.004+.111*k*1.112*np.cos(an)+.03*max(np.cos(an),0)**6*.5]);rivets(pc,[c],[[np.sin(an),0,np.cos(an)]],.0034)
def bascinet(s,pc):
    def sh(q,a,y):q=q.copy();t=smooth(1.70,1.88,y);q[:,2]-=.022*t;return q
    p=cap(s,pc,crown(1.70,1.900,1.07,1.75,20)+[(y,1.08) for y in np.linspace(1.69,1.565,20)],120,3,shape=sh);yield
    P=p["P"];y=P[...,1]-H(s,0);a=np.broadcast_to(np.arange(121)/120*TAU-PI,y.shape);w=np.interp(y,[1.56,1.66,1.725,1.735],[.80,.86,.70,.0]);hole=(abs(a)<w);q=p["f"];p["f"]=q[~hole.ravel()[q].all(1)];edge_roll(s,pc,p,-1,.003)
    k=s.hk;yy=np.r_[np.linspace(1.565,1.66,8),np.linspace(1.68,1.728,6)];an=np.interp(yy,[1.56,1.66,1.725,1.735],[.80,.86,.70,.2]);R=lambda sg:np.stack([sg*.0965*k*1.09*np.sin(an),H(s,0)+yy,s.hz-.004+.112*k*1.09*np.cos(an)],-1);pt=np.concatenate([R(1),R(-1)[::-1]]);tube(pc,pt,.0036,6,3,W="Head")
    aventail(s,pc,1.60,46,1.12,1.44);n=np.linspace(np.radians(46),np.radians(314),34);rivets(pc,np.stack([.0965*k*1.095*np.sin(n),np.full(34,H(s,1.585)),s.hz-.004+.111*k*1.095*np.cos(n)],-1),np.stack([np.sin(n),0*n,np.cos(n)],-1),.0034)
def mailcoif(s,pc):
    hoodlike(s,pc,1.03,0);yield
def hoodlike(s,pc,f0,code,point=0.,cape=1.44,op=(.80,.80,1.735,1.60),top_=1.832,ease=0.,liri=0):
    k=s.hk;n=120;a=np.arange(n+1)/n*TAU-PI;rows=[];prof=crown(1.70,top_,f0,2.05,18)+[(y,f0*np.interp(y,[1.56,1.60,1.70],[.92,.96,1.])) for y in np.linspace(1.69,1.565,14)]
    p=cap(s,pc,prof,n,code);P=p["P"];nR=len(P)
    # neck and shoulder cape follow the body
    E=capeof(s,cape,ease+.030,n,None);G=np.concatenate([P,E]);Q=gaussian_filter(G,(2.4,0,0),mode="nearest");w=np.exp(-((np.arange(len(G))-nR)/5.)**2)[:,None,None];G=G*(1-w)+Q*w
    pc.parts.remove(p);wt=np.zeros((len(G),n+1));y=G[...,1]-H(s,0);t=smooth(1.60,1.52,y).reshape(-1,1);Wh=np.eye(s.b.nj)[s.b.idx["Head"]][None];Wn=s.b.weights(G.reshape(-1,3),keep=["neck","spine_03","clavicle","upperarm"]);p=pc.grid(G,code=code,W=Wh*(1-t)+Wn*t);p["kind"]="hood"
    aa=np.broadcast_to(abs(a),y.shape);w=np.interp(y,[op[3]-.03,op[3],op[2]-.02,op[2]],[0,op[0]*.7,op[1],0]);hole=aa<w;q=p["f"];p["f"]=q[~hole.ravel()[q].all(1)]
    dv=np.linalg.norm(np.diff(G,axis=0),axis=2);V=np.concatenate([np.zeros((1,n+1)),np.cumsum(dv,0)]);p["E"]=V[-1:]-V
    # rolled edge round the face
    yy=np.r_[np.linspace(op[3]-.028,op[3],5),np.linspace(op[3]+.01,op[2]-.002,16)];an=np.interp(yy,[op[3]-.03,op[3],op[2]-.02,op[2]],[0,op[0]*.7,op[1],0]);f=np.interp(yy,[1.56,1.60,1.70,1.73],[.93,.97,1.,.985])*f0;R=lambda sg:np.stack([sg*.0965*k*f*np.sin(an),H(s,0)+yy,s.hz-.004+.112*k*f*np.cos(an)],-1);tube(pc,np.concatenate([R(1),R(-1)[::-1]]),.005,7,code,W="Head")
    return p
# ------------------------------------------------------------------ hats
def furhat(s,pc):
    p=cap(s,pc,crown(1.735,1.872,1.12,2.2)+[(1.722,1.17),(1.708,1.16)],code=0);yield
    P=p["P"]
    for i in (-1,-2,-4,-7,-10):fur_edge(s,pc,P[i],.034,190,i%7,(0,-1,0),W="Head",out=.7,w=.005)
    for sg in (1,-1):
        G=np.array([[np.array([sg*(.108+.012*np.sin(v*PI))*s.hk,H(s,1.70-u*.10),.030*v*2-.03-.01]) for v in np.linspace(0,1,7)] for u in np.linspace(0,1,8)]);pc.grid(G,code=0,W="Head");fur_edge(s,pc,G[-1],.03,40,4,W="Head");fur_edge(s,pc,G[:,0],.025,30,5,(0,-.5,-.6),W="Head");fur_edge(s,pc,G[:,-1],.025,30,6,(0,-.5,.6),W="Head")
def headband(s,pc):
    k=s.hk;a=np.linspace(-PI,PI,73);R=lambda y,f:np.stack([.0965*k*f*np.sin(a),H(s,y)-.012*np.cos(a)*-1,s.hz-.004+np.where(np.cos(a)>0,.112,.11)*k*f*np.cos(a)],-1);pc.grid(np.array([R(1.756,1.0),R(1.755,1.035),R(1.733,1.055),R(1.732,1.01)]),code=0,W="Head");yield
    for i in range(-3,4):an=i*.16;c=np.array([.0965*k*1.055*np.sin(an),H(s,1.743)+.012*np.cos(an),s.hz-.004+.112*k*1.055*np.cos(an)]);rivets(pc,[c],[[np.sin(an),0,np.cos(an)]],.006,5)
    for sg in (1,-1):c=np.array([sg*.008,H(s,1.735),s.hz-.115*k]);tube(pc,np.array([c,c+[sg*.012,-.05,-.018],c+[sg*.018,-.12,-.012]]),[.005,.004,.002],6,0,W="Head",flat=.4)
def feltcap(s,pc):
    cap(s,pc,crown(1.725,1.868,1.07,2.6)+[(1.715,1.075),(1.705,1.08),(1.704,1.05)],code=0);yield
def phrygian(s,pc):
    def sh(q,a,y):q=q.copy();t=np.clip((y-1.80)/.12,0,1);q[:,2]+=.075*t**1.5;q[:,1]-=.035*t**2;return q
    p=cap(s,pc,[(1.92,.05),(1.915,.24),(1.90,.36),(1.88,.50),(1.86,.66),(1.84,.80)]+crown(1.715,1.862,1.08,2.4)[5:]+[(1.700,1.10),(1.699,1.05)],code=0,shape=sh);yield
    p["P"]=gaussian_filter(p["P"],(1.3,0,0),mode="nearest")
def woolcap(s,pc):
    p=cap(s,pc,crown(1.735,1.856,1.08,2.1)+[(1.735,1.13),(1.728,1.155),(1.705,1.155),(1.698,1.13),(1.698,1.06)],code=0);p["code"][-5:-1]=1;yield
def strawhat(s,pc):
    p=cap(s,pc,crown(1.745,1.858,1.07,3.2)+[(1.738,1.09),(1.734,1.25),(1.727,1.6),(1.718,1.95),(1.712,2.1),(1.709,2.09)],code=0,shape=lambda q,a,y:q+np.stack([0*a,.010*np.sin(2*a+1)*smooth(1.735,1.71,y),0*a],-1));yield
    k=s.hk;a=np.linspace(-PI,PI,73);R=lambda y,f:np.stack([.0965*k*f*np.sin(a),np.full(73,H(s,y)),s.hz-.004+np.where(np.cos(a)>0,.112,.11)*k*f*np.cos(a)],-1);pc.grid(np.array([R(1.765,1.04),R(1.764,1.075),R(1.744,1.10),R(1.743,1.05)]),code=2,W="Head")
def hood(s,pc):
    hoodlike(s,pc,1.12,0,cape=1.40,op=(.95,.95,1.755,1.60),top_=1.850,ease=.018);yield
    k=s.hk;t=np.linspace(0,1,22);c=np.stack([0*t,H(s,1.795)-.02*t-.30*t**1.8,s.hz-.10-.075*np.sin(t*2.2)],-1);tube(pc,c,np.interp(t,[0,.15,1],[.045,.026,.013]),12,0,W=s.b.weights(np.repeat(c[None],1,0).reshape(-1,3),keep=["Head"])[0:1].repeat(24*13,0))
def coif(s,pc):
    p=cap(s,pc,crown(1.70,1.832,1.045,2.05,18)+[(y,1.045*np.interp(y,[1.60,1.70],[.93,1.])) for y in np.linspace(1.69,1.595,12)],120,0);yield
    P=p["P"];y=P[...,1]-H(s,0);a=np.broadcast_to(np.arange(121)/120*TAU-PI,y.shape);w=np.interp(y,[1.59,1.62,1.70,1.765,1.775],[1.05,1.12,1.0,.85,0]);q=p["f"];p["f"]=q[~(abs(a)<w).ravel()[q].all(1)]
    k=s.hk;yy=np.linspace(1.595,1.772,24);an=np.interp(yy,[1.59,1.62,1.70,1.765,1.775],[1.05,1.12,1.0,.85,.1]);f=1.05*np.where(yy<1.70,np.interp(yy,[1.6,1.7],[.93,1.]),np.sqrt(np.clip(1-((yy-1.70)/.132)**2.05,0,1)));R=lambda sg:np.stack([sg*.0965*k*f*np.sin(an),H(s,0)+yy,s.hz-.004+.112*k*f*np.cos(an)],-1);tube(pc,np.concatenate([R(1),R(-1)[::-1]]),.0028,6,0,W="Head")
    x=.0965*k*.80;tube(pc,np.array([[x*1.05,H(s,1.60),.035],[x*.6,H(s,1.572),.055],[0,H(s,1.562),.064],[-x*.6,H(s,1.572),.055],[-x*1.05,H(s,1.60),.035]]),.003,6,0,W="Head")
def veil(s,pc,wimple=True):
    """Linen veil: open in front, hanging to the shoulders behind."""
    k=s.hk;n=90;fo=None;rows=[]
    prof=crown(1.70,1.842,1.09,2.05,18);a0=lambda y:np.interp(y,[1.44,1.60,1.70,1.79,1.81],[1.25,1.05,1.02,.80,.0])
    ys=[(y,f) for y,f in prof]+[(y,1.09+.55*max(0,(1.60-y)/.2)**1.2) for y in np.linspace(1.69,1.43,26)]
    for y,f in ys:
        g=a0(y);a=np.linspace(g,TAU-g,n+1);fo=folds(np.linspace(-PI,PI,n+1),13,9);t=float(smooth(1.72,1.45,y));r=1+fo*.05*t;q=np.stack([.0965*k*f*r*np.sin(a),np.full(n+1,H(s,y)),s.hz-.004-.02*t+np.where(np.cos(a)>0,.112,.11)*k*f*r*np.cos(a)],-1);rows.append(q)
    P=np.array(rows);t=np.repeat(smooth(1.60,1.45,np.array([y for y,_ in ys])),n+1)[:,None];Wn=s.b.weights(P.reshape(-1,3),keep=["neck","spine_03","Head"]);Wh=np.eye(s.b.nj)[s.b.idx["Head"]][None];p=pc.grid(P,code=0,W=Wh*(1-t)+Wn*t);cu=np.minimum(np.arange(n+1),n-np.arange(n+1))*.006;p["E"]=np.minimum(cu[None],(len(P)-1-np.arange(len(P)))[:,None]*.011);yield
    if wimple:
        a=np.linspace(-1.5,1.5,40);G=np.array([np.stack([(.070+.030*t)*k*np.sin(a),np.full(40,H(s,1.60-.12*t))-.012*np.cos(a)*(1-t),s.zc+.010+(.082+.022*t)*k*np.cos(a)+.004*np.sin(a*9+t*6)],-1) for t in np.linspace(0,1,14)]);pc.grid(G,code=1,W=s.b.weights(G.reshape(-1,3),keep=["neck","spine_03","Head"]))
    a=np.linspace(-PI,PI,73);R=lambda y,f:np.stack([.0965*k*f*np.sin(a),np.full(73,H(s,y))+.010*np.cos(a),s.hz-.004+np.where(np.cos(a)>0,.112,.11)*k*f*np.cos(a)],-1);pc.grid(np.array([R(1.775,.96),R(1.774,1.0),R(1.756,1.05),R(1.755,.99)]),code=1,W="Head")
def headcloth(s,pc):
    def sh(q,a,y):q=q.copy();b=smooth(.0,-1,np.cos(a));q[:,2]-=.018*b*smooth(1.82,1.74,y);q[:,1]-=.045*b*smooth(1.76,1.70,y);return q
    p=cap(s,pc,crown(1.735,1.842,1.075,2.1)+[(1.725,1.08),(1.722,1.05)],code=0,shape=sh);yield
    c=np.array([0,H(s,1.685),s.hz-.125*s.hk]);tube(pc,np.array([c+[-.022,0,0],c,c+[.022,0,0]]),[.010,.016,.010],10,0,W="Head")
    for sg in (1,-1):t=np.linspace(0,1,10);pp=c+np.stack([sg*(.01+.05*t),-.11*t-.02*t**2,-.012*np.sin(t*3)],-1);w=.008+.022*t;q=pc.grid(np.stack([pp-np.array([1,.3*sg,0])*w[:,None],pp+[0,0,-.005],pp+np.array([1,.3*sg,0])*w[:,None]],1),code=0,W="Head");q["orient"]=False
# ------------------------------------------------------------------ jewellery
def neckline(s,f=1.,drop=0.,n=60,out=.004):
    q=Piece(s,"n");P=torso(s,q,1.2,out,(.100*f,.092*f+drop,.088*f),None,.0,9,.0,1)["P"][0];u=np.linspace(0,1,len(P));v=np.linspace(0,1,n);p=np.stack([np.interp(v,u,P[:,k]) for k in range(3)],-1)
    nm=p-np.array([0,s.yc,s.zc]);nm/=np.linalg.norm(nm,axis=1,keepdims=True);return p,nm
def beads(s,pc,code=5,teeth=True,n=46,drop=.055,r=.0062):
    p,nm=neckline(s,1.05,drop,n,.012);yield
    for i in range(n-1):
        t=p[i+1]-p[i];L=np.linalg.norm(t);t/=max(L,1e-9);R=min(r*(1+.25*np.cos(i*2.1)),L*.62);q=np.linspace(-1,1,6);tube(pc,p[i]+np.outer(q*R*.95,t),R*np.sqrt(np.clip(1-(q*.93)**2,0,1)),8,code if (i%3 or not teeth) else 1 if not teeth else 5,keep=["spine","neck","clavicle"])
        if teeth and abs(i-n//2)<11 and i%2==0:
            dn=np.array([0,-1,0])+nm[i]*.25;q=np.linspace(0,1,7);tube(pc,p[i]+np.outer(q*.034,dn)+np.outer(np.sin(q*2)*.004,nm[i]),.0062*np.sqrt(1-q*.98),7,5,keep=["spine","neck","clavicle"])
def amber(s,pc):yield from beads(s,pc,0,False,52,.045,.0062)
def torc(s,pc):
    p,nm=neckline(s,.98,.0,60,.014);k=np.abs(np.linspace(-PI,PI,60))>.22;f=np.nonzero(~k)[0];a=np.concatenate([p[f[-1]+1:],p[1:f[0]]]);yield
    for j in range(3):
        t=np.linspace(0,TAU*16,len(a)*6);i=np.linspace(0,len(a)-1,len(a)*6);c=np.stack([np.interp(i,range(len(a)),a[:,q]) for q in range(3)],-1);tn=np.gradient(c,axis=0);tn/=np.linalg.norm(tn,axis=1,keepdims=True);u=np.cross(tn,[0,1,0]);u/=np.linalg.norm(u,axis=1,keepdims=True);v=np.cross(tn,u);tube(pc,c+u*(np.cos(t+j*TAU/3)*.0035)[:,None]+v*(np.sin(t+j*TAU/3)*.0035)[:,None],.0036,6,3,keep=["spine","neck","clavicle"])
    for e in (a[0],a[-1]):q=np.linspace(-1,1,8);tube(pc,e+np.outer(q*.010,[1,0,0]),.0105*np.sqrt(1-(q*.96)**2),12,3,keep=["spine","neck","clavicle"])
def armring(s,pc):
    yield
    for sd,x0 in (("l",.60),("r",.62)):
        sg=1 if sd=="l" else -1;t=np.linspace(0,1,90);a=t*TAU*3.4;x=x0+t*.034;c=np.stack([sg*x,np.full(90,1.455 if s.m else 1.418),np.full(90,-.070 if s.m else -.056)],-1);D=np.stack([0*a,np.cos(a),np.sin(a)],-1);r=cast(c,D,s.b.v,s.armf[sd]);r=np.where(r>0,r,.035);tube(pc,c+D*(r+.003)[:,None],.0032,7,3,keep=["lowerarm","hand"])
def bracers(s,pc):
    for sd in "lr":
        b=s.b;L=abs(b.jp["hand_"+sd][0]-s.sx);q=sleeve(s,pc,sd,.97,.0055,None,0,3,.0,start=L*.60,edge=True);q["kind"]="bracer"
        P=q["P"];lace(s,pc,P,(1,len(P)-1),(18,24),2,1,2,.0016)
    yield
# ------------------------------------------------------------------ body armour
def pteruges(s,pc,y,l,n=26,ease=.03,code=2,rows=2,studs=True):
    R=np.maximum.accumulate(s.body_r(np.linspace(y,y-l,8)),0);
    for r in range(rows):
        for i in range(n):
            a=(i+.5*r)/n*TAU-PI;w=TAU/n*.47;ys=np.linspace(0,1,8);LL=l*(1-.10*(1-r));o=ease+.006*(1-r)
            rad=np.array([np.interp(a,s.th,q) for q in R])+o+ys*.018;G=np.stack([np.stack([rad*np.sin(a+u*w),y-LL*ys,s.zc+rad*np.cos(a+u*w)],-1)+np.array([np.sin(a),0,np.cos(a)])*(.004*(abs(u)<.9)) for u in (-1,-.85,.85,1)],1);q=pc.grid(G,code=code)
            if r==0 and studs:rivets(pc,[G[-2,1:3].mean(0),G[-4,1:3].mean(0)],[[np.sin(a),0,np.cos(a)]]*2,.0048,3,np.repeat(s.b.weights(G[-2:-1,1]),36,0)) if False else [pc.grid(np.array([G[k,1:3].mean(0)+np.array([np.sin(a),0,np.cos(a)])*z+np.outer(np.cos(np.arange(9)/8*TAU),[np.cos(a),0,-np.sin(a)])*rr+np.outer(np.sin(np.arange(9)/8*TAU),[0,1,0])*rr for z,rr in ((.004,0),(.0035,.003),(.0005,.005))]),code=3) for k in (-2,)]
def shell(s,pc,hem,ease,neck,code=0,arm=.082,relief=None,seed=1,side=None,dy=.010):
    """Rigid body armour: a close lofted shell with cut armholes."""
    p=torso(s,pc,hem,ease,neck,None,.02,8,.0,seed,code,dy=dy,fitted=.35);P=p["P"]
    P=np.concatenate([gaussian_filter(P,(1.,0,0),mode="nearest")]);
    if relief is not None:P=relief(P)
    p["P"]=P;x=abs(P[...,0]);S=s.b.jp["upperarm_l"];d=np.sqrt(((P[...,1]-S[1]+.018)/1.08)**2+(P[...,2]-S[2]-.010)**2);hole=(x>s.sx-.030)&(d<arm)|(x>s.sx+.022)
    q=p["f"];keep=~hole.ravel()[q].any(1);p["f"]=q[keep];p["hole"]=hole;return p
def loops(p,xmin=.08):
    """Ordered boundary loops left by cutting faces out of a grid."""
    P=p["P"].reshape(-1,3);C=p["P"].shape[1];w=np.arange(len(P));k=w%C==C-1;w[k]=w[k]-C+1;f=w[p["f"]];e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);u,c=np.unique(np.sort(e,1),axis=0,return_counts=True);u=u[c==1];nb={}
    for a,b in u:
        if abs(P[a,0])<xmin or abs(P[b,0])<xmin or min(a,b)<C or max(a,b)>=len(P)-C:continue
        nb.setdefault(a,[]).append(b);nb.setdefault(b,[]).append(a)
    out=[];seen=set()
    for s0 in nb:
        if s0 in seen:continue
        l=[s0];seen.add(s0);cur=s0
        while True:
            n=[q for q in nb[cur] if q not in seen]
            if not n:break
            cur=n[0];seen.add(cur);l.append(cur)
        if len(l)>20:out.append(P[l])
    return out
def armrim(s,pc,p,arm=.082,r=.0035,code=3,ease=0.):
    for l in loops(p):
        q=gaussian_filter(np.concatenate([l,l,l]),(2.2,0))[len(l):2*len(l)];tube(pc,np.concatenate([q,q[:1]])[::1],r,7,code)
def hidearmour(s,pc):
    p=shell(s,pc,.86,.026,(.10,.088,.08),0,.085);yield
    P=p["P"];armrim(s,pc,p,.085,.006,2);tube(pc,P[0],.006,7,2)
    # overlapping rawhide panels laced on the chest
    for j,y in enumerate((1.30,1.215,1.13,1.045,.96)):
        for sg in (1,-1):
            n=9;a=np.linspace(.03,1.02,n)*sg;r=lambda yy:np.interp(a,s.th,s.body_r(np.array([yy]))[0])
            yy=np.linspace(y+.055,y-.045,7);G=np.array([np.stack([(r(v)+.044+.010*k)*np.sin(a),np.full(n,v)-.008*np.cos(a*3)*k,s.zc+(r(v)+.044+.010*k)*np.cos(a)],-1) for k,v in zip(np.linspace(0,1,7),yy)]);pc.grid(G,code=2);
            for i in (1,4,7):q=G[1,i];tube(pc,np.array([q+[0,.012,0],q*[1.02,1,1.02]+[0,.004,0],q+[0,-.012,0]*np.array([1,1,1])]),.002,5,7)
    fringe(s,pc,p,.05,2,90);
def lino(s,pc):
    p=shell(s,pc,1.02,.026,(.098,.085,.08),0,.085);yield
    P=p["P"];armrim(s,pc,p,.085,.005,1);tube(pc,P[0],.0045,7,1);pteruges(s,pc,1.05,.24,24,.022,1 if False else 0)
    # shoulder yoke flaps tied on the chest
    for sg in (1,-1):
        pts=np.array([[sg*.075,1.30,.0],[sg*.085,1.42,.0],[sg*.105,1.50,-.01],[sg*.105,1.50,-.06],[sg*.09,1.44,-.12]])*[1,1 if s.m else .975,1];t=np.linspace(0,4,26);c=np.stack([np.interp(t,range(5),pts[:,q]) for q in range(3)],-1);c=gaussian_filter(c,(2,0),mode="nearest")
        V=P.reshape(-1,3);tr=cKDTree(V[:,[0,1]][V[:,2]>-.03]);Vf=V[V[:,2]>-.03];G=[]
        for i,q in enumerate(c):
            row=[]
            for u in np.linspace(-1,1,5):
                z=q+np.array([u*.036,0,0]);dd,j=s.b.tree.query(z);sp=s.b.sp[j];cen=np.array([z[0]*.8,1.36 if s.m else 1.33,-.02]);o=z-cen;o/=np.linalg.norm(o);d=cast((cen)[None],o[None],s.b.v,s.torso)[0];row.append(cen+o*(max(d,.05)+.047))
            G.append(row)
        G=gaussian_filter(np.array(G),(1.2,0,0),mode="nearest");pc.grid(G,code=1)["orient"]=True;rivets(pc,[G[1,2]],[[0,0,1]],.007,3,None)
    band(s,pc,1.09,.045,.030,2)
def cuirass(s,pc):
    def rel(P):
        P=P.copy();x,y,z=P[...,0],P[...,1],P[...,2];f=z>s.zc;n=np.stack([x,0*x,z-s.zc],-1);n/=np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-6);m=0*x;Y=y+(0 if s.m else .03)
        ch=np.exp(-((abs(x)-.075)/.062)**2-((Y-1.335)/.055)**2)*.016;m+=ch*f;m-=.010*np.exp(-(x/.010)**2)*smooth(1.42,1.36,Y)*smooth(1.0,1.08,Y)*f;m-=.008*np.exp(-((Y-1.268-.25*abs(x)**1.5)/.010)**2)*(abs(x)<.15)*f
        for yy in (1.215,1.155):m-=.005*np.exp(-((Y-yy)/.007)**2)*(abs(x)<.065)*f
        m-=.005*np.exp(-((abs(x)-.068)/.008)**2)*smooth(1.25,1.22,Y)*smooth(1.04,1.10,Y)*f
        m-=.010*np.exp(-(x/.014)**2)*(~f)*smooth(1.45,1.38,Y);m+=.010*np.exp(-((abs(x)-.085)/.05)**2-((Y-1.36)/.07)**2)*(~f);m+=.022*smooth(1.05,.995,Y)
        return P+n*m[...,None]
    p=shell(s,pc,1.00,.024,(.092,.080,.078),0,.083,rel,dy=.0065);yield
    P=p["P"];armrim(s,pc,p,.083,.0042,0);tube(pc,P[0],.004,8,0);tube(pc,P[-1],.0045,8,0);pteruges(s,pc,1.03,.23,24,.018,2)
    for sg in (1,-1):
        for yy in (1.28,1.12):
            r=s.body_r(np.array([yy]))[0];a=sg*PI/2;q=np.interp(a,s.th,r)+.029;c=np.array([q*np.sin(a),yy,s.zc]);tube(pc,np.array([c+[0,.016,.008],c+[sg*.003,0,.008],c+[0,-.016,.008]]),.003,6,0);tube(pc,np.array([c+[0,.0,-.014],c+[sg*.004,0,0],c+[0,0,.014]]),.003,6,0)
def scale(s,pc,hem=.80,name=None):
    p=torso(s,pc,.84,.022,(.10,.088,.08),1.09,.10,9,.006,5,0,blouse=.004)
    for sd in "lr":sleeve(s,pc,sd,.28,.022,None,0,3,.0,flare=.012)
    yield
    g=np.random.default_rng(3);rows=np.arange(.865,1.452,.029)
    for q in [z for z in pc.parts if z.get("kind") in ("torso","sleeve")]:
        P=q["P"];n=normals(P.reshape(-1,3),q["f"]).reshape(P.shape);ce=P.mean(1,keepdims=True);n=np.where(((P-ce)*n).sum(-1,keepdims=True).mean()>0,n,-n);V=np.concatenate([np.zeros((1,P.shape[1])),np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=2),0)]).mean(1);C=P.shape[1]-1
        W=s.b.weights(P.reshape(-1,3)).reshape(P.shape[0],P.shape[1],-1);GG=[]
        for r,v in enumerate(np.arange(.03,V[-1]+.004,.026)):
            i=min(int(np.interp(v,V,range(len(V)))),len(V)-1);i0=max(0,int(np.interp(v-.036,V,range(len(V)))));ring=P[i];cir=np.linalg.norm(np.diff(ring,axis=0),axis=1);cu=np.r_[0,np.cumsum(cir)];m=max(8,int(cu[-1]/.024))
            for k in range(m):
                c=((k+.5*(r%2))/m*cu[-1])%cu[-1];j=np.interp(c,cu,range(C+1));w=.0118;j0=int(np.interp(max(c-w,0),cu,range(C+1)));A=lambda ii,cc:np.stack([np.interp(cc%cu[-1],cu,P[ii][:,q_]) for q_ in range(3)],-1)
                N=n[i,int(j)];a0,a1=A(i0,c-w),A(i0,c+w);b0,b1=A(i,c-w),A(i,c+w);bm=A(i,c)+ (A(i,c)-A(i0,c))*.22;lift=.0075;L=[(a0,.002),(a0*.5+a1*.5,.0035),(a1,.002)]
                G=np.array([[a0+N*.002,(a0+a1)/2+N*.0045,a1+N*.002],[b0*.75+a0*.25+N*(lift-.001),(b0+b1)/2*.75+(a0+a1)*.125+N*(lift+.003),b1*.75+a1*.25+N*(lift-.001)],[b0*.8+bm*.2+N*lift,bm+N*(lift+.002),b1*.8+bm*.2+N*lift]]);z=pc.grid(G,code=0,W=np.repeat(W[i,int(j)][None],9,0));z["orient"]=False
                if ((np.cross(G[1,1]-G[0,1],G[0,2]-G[0,0]))*N).sum()<0:z["f"]=z["f"][:,::-1]
def mailshirt(s,pc):
    top(s,pc,.74,.40,.022,(.090,.080,.076),1.09,.12,11,.014,201,None,sleeveflare=.014,blouse=.012);yield
    finish(pc)
def hauberk(s,pc):
    top(s,pc,.50,.99,.022,(.088,.078,.075),1.09,.16,11,.020,205,.012,blouse=.014);yield
    finish(pc)
def lamellar(s,pc):
    p=torso(s,pc,.80,.028,(.098,.085,.08),1.09,.10,9,.004,5,2,blouse=.002);yield
    P=p["P"];C=s.N
    for r,y in enumerate(np.arange(1.40,.80,-.052)):
        Rr=s.body_r(np.array([y]))[0];k=np.argmin(abs(P[...,1].mean(1)-y));k1=np.argmin(abs(P[...,1].mean(1)-y+.056));A,B=P[k],P[min(k1,len(P)-1)];ce=np.array([0,0,s.zc]);n=A*[1,0,1]-ce;n/=np.linalg.norm(n,axis=1,keepdims=True);cir=np.r_[0,np.cumsum(np.linalg.norm(np.diff(A,axis=0),axis=1))];m=int(cir[-1]/.021)
        W=s.b.weights(A)
        for i in range(m):
            c=i/m*cir[-1];f=lambda Q,cc:np.stack([np.interp(cc%cir[-1],cir,Q[:,q]) for q in range(3)],-1);j=int(np.interp(c,cir,range(C+1)));N=n[j];w=.0125
            if abs(A[j,0])>s.sx-.03 and y>1.33:continue
            G=np.array([[f(A,c-w)+N*.004,f(A,c)+N*.0085,f(A,c+w)+N*.0065],[f(B,c-w)+N*.007,f(B,c)+N*.0115,f(B,c+w)+N*.0095]]);G=np.concatenate([G[:1]-N*.004,G,G[-1:]-N*.006]);z=pc.grid(G,code=0,W=np.repeat(W[j][None],12,0));z["orient"]=False
            if (np.cross(G[2,1]-G[1,1],G[1,2]-G[1,0])*N).sum()<0:z["f"]=z["f"][:,::-1]
            for t in (.22,.78):q=G[1,1]*(1-t)+G[2,1]*t+N*.001;tube(pc,np.array([q+[0,.005,0],q+[0,-.005,0]]),.0014,4,7,W=np.repeat(W[j][None],20,0))
def gambeson(s,pc):
    r=np.random.default_rng(1);p=top(s,pc,.56,.98,.020,(.082,.074,.072),1.09,.12,9,.010,211,.012,blouse=.006,sim=False,wr=.003)
    P=p["P"];a=s.th;q=np.abs(np.sin(a*17));b=P-np.array([0,0,s.zc]);b[...,1]=0;b/=np.maximum(np.linalg.norm(b,axis=-1,keepdims=True),1e-6);k=(q**.55)[None]*smooth(.0,.10,P[0,:,1].mean()-P[...,1]);P+=b*(k*.008)[...,None];p["ao"]=p["ao"]*(.60+.40*q[None]**.5)
    for z in [z for z in pc.parts if z.get("kind")=="sleeve"]:
        P=z["P"];c=P.mean(1,keepdims=True);d=P-c;d/=np.linalg.norm(d,axis=-1,keepdims=True);v=np.abs(np.sin(np.arange(P.shape[1])/ (P.shape[1]-1)*PI*9));z["P"]=P+d*(v**.55*.005)[None,:,None];z["ao"]=z["ao"]*(.60+.40*v[None]**.5)
    yield
    P=p["P"];m=s.N//2
    for y in np.arange(1.44,.70,-.055):k=np.argmin(abs(P[:,m,1]-y));q=P[k,m];tube(pc,np.array([q+[-.024,0,.002],q+[0,.002,.009],q+[.024,0,.002]]),.003,6,2);rivets(pc,[q+[.02,0,.006]],[[0,0,1]],.005,2,None)
    finish(pc)
def coatplates(s,pc):
    p=shell(s,pc,.92,.030,(.10,.088,.082),0,.088);yield
    P=p["P"];armrim(s,pc,p,.088,.004,2);tube(pc,P[0],.004,7,2);tube(pc,P[-1],.004,7,2);V=P[...,1].mean(1)
    for y in np.arange(1.37,.95,-.062):
        k=np.argmin(abs(V-y))
        for i in range(3,s.N,7):
            if p["hole"][k,i]:continue
            q=P[k,i];n=q-np.array([0,q[1],s.zc]);rivets(pc,[q],[n],.0045,3,None)
            if k+3<len(P):rivets(pc,[P[k+3,i]],[n],.0045,3,None)
def greaves(s,pc):
    def off(ys,ph):return .006*np.exp(-(ph/.10)**2)+.010*np.exp(-((ys-.505)/.03)**2)*np.exp(-(ph/.8)**2)
    for sd in "lr":
        q=leg(s,pc,sd,.545,.115,.010,0,1,.0,None,offset=off);P=q["P"];n=P.shape[1];a=np.arange(n)/(n-1)*TAU-PI;h=np.broadcast_to(abs(a)>2.5,P.shape[:2]);q["f"]=q["f"][~h.ravel()[q["f"]].any(1)];q["kind"]="greave"
        i0=np.argmax(abs(a)<=2.45);loop=np.concatenate([P[0,i0:n-i0],P[:,n-1-i0],P[-1,i0:n-i0][::-1],P[::-1,i0]]);tube(pc,loop,.003,6,0,keep=["calf","foot"])
        for y in (.44,.20):k=np.argmin(abs(P[:,:,1].mean(1)-y));tube(pc,np.concatenate([P[k,n-1-i0:],P[k,:i0+1]]),.005,6,2,keep=["calf","foot"],flat=.5)
    yield
def chausses(s,pc):
    legs(s,pc,.10,.009,None,221,.003);yield
    for sd in "lr":
        q=[p for p in pc.parts if p.get("side")==sd][0]["P"];k=np.argmin(abs(q[:,:,1].mean(1)-.47));tube(pc,q[k],.004,6,2,keep=["calf","thigh"])
        shoe(s,pc,sd,.11,ease=.009,shaft=.009)
    finish(pc)
def platelegs(s,pc):
    legs(s,pc,.10,.006,None,225,.001)
    def off(ys,ph):return .008*np.exp(-(ph/.13)**2)
    for sd in "lr":
        for y0,y1,e,op in ((.86,.585,.016,2.2),(.46,.105,.013,3.2)):
            q=leg(s,pc,sd,y0,y1,e,3,1,.0,None,offset=off);q["kind"]="greave";P=q["P"];n=P.shape[1];a=np.arange(n)/(n-1)*TAU-PI
            if op<3:h=np.broadcast_to(abs(a)>op,P.shape[:2]);q["f"]=q["f"][~h.ravel()[q["f"]].any(1)]
            tube(pc,P[0],.0032,6,3,keep=["calf","thigh"]);tube(pc,P[-1],.0032,6,3,keep=["calf","thigh"])
        # knee cop with a side wing
        q=leg(s,pc,sd,.605,.440,.018,3,1,.0,None,offset=lambda ys,ph:.020*np.exp(-((ys-.522)/.045)**2)*np.exp(-(ph/.9)**2)+.010*np.exp(-(ph/.10)**2),dy=.007);q["kind"]="greave";P=q["P"];n=P.shape[1];a=np.arange(n)/(n-1)*TAU-PI;h=np.broadcast_to(abs(a)>1.9,P.shape[:2]);q["f"]=q["f"][~h.ravel()[q["f"]].any(1)]
        sg=1 if sd=="l" else -1;i=int((.25*sg+.5)*(n-1));c=P[12,i];plate(pc,c+[sg*.004,0,0],[sg,0,.25],[0,1,0],circle(.036,20,.9),.005,3,keep=["calf","thigh"]);rivets(pc,[c+[sg*.009,0,.001]],[[sg,0,.25]],.006,3,None)
        for y in (.52,):tube(pc,P[12],.004,6,2,keep=["calf","thigh"])
    yield
    finish(pc)
def spaulders(s,pc):
    for sd in "lr":
        sg=1 if sd=="l" else -1;S=s.b.jp["upperarm_"+sd]
        for i,(x0,x1,e) in enumerate(((-.045,.045,.030),(.035,.085,.027),(.075,.122,.024))):
            n=40;a=np.linspace(-2.0,2.0,n+1);x=np.linspace(x0,x1,8);rows=[]
            for xx in x:
                r=(.078 if s.m else .066)*np.sqrt(max(.35,1-(max(0,-xx)/.075)**2))+e-.10*max(0,xx-.02)*.6;rows.append(np.stack([np.full(n+1,S[0]+sg*xx),S[1]-.012+r*np.cos(a),S[2]+.012+r*np.sin(a)],-1))
            P=np.array(rows);W=s.b.weights(P.reshape(-1,3),keep=["upperarm","clavicle"]);pc.grid(P,code=0,W=W);tube(pc,P[-1],.003,6,0);tube(pc,P[:,0],.003,6,0);tube(pc,P[:,-1],.003,6,0)
    yield
M="m"
LIST={
 "hidearmour":(hidearmour,M,None),"lino":(lino,M,None),"cuirass":(cuirass,M,None),"scale":(scale,M,None),"mailshirt":(mailshirt,M,.018),"hauberk":(hauberk,M,.018),"lamellar":(lamellar,M,None),"gambeson":(gambeson,M,None),"coatplates":(coatplates,M,None),
 "greaves":(greaves,M,None),"chausses":(chausses,M,None),"platelegs":(platelegs,M,None),"spaulders":(spaulders,M,None),"bracers":(bracers,"mf",None),
 "hat_boartusk":(boartusk,M,None),"hat_bell":(bellhelm,M,None),"hat_crested":(cresthelm,M,None),"hat_corinthian":(corinthian,M,None),"hat_negau":(negau,M,None),"hat_montefortino":(montefortino,M,None),"hat_spangen":(spangen,M,None),"hat_nasal":(nasal,M,None),"hat_kettle":(kettle,M,None),"hat_great":(greathelm,M,None),"hat_bascinet":(bascinet,M,None),"hat_mailcoif":(mailcoif,M,None),
 "hat_fur":(furhat,"mf",None),"hat_band":(headband,"mf",None),"hat_felt":(feltcap,"mf",None),"hat_phrygian":(phrygian,"mf",None),"hat_wool":(woolcap,"mf",None),"hat_straw":(strawhat,"mf",None),"hat_hood":(hood,"mf",None),"hat_coif":(coif,"mf",None),"hat_veil":(veil,"f",None),"hat_cloth":(headcloth,"mf",None),
 "beads":(beads,"mf",None),"amber":(amber,"mf",None),"torc":(torc,"mf",None),"armring":(armring,"mf",None),
}
