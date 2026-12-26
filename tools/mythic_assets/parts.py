"""Ears, eyes, teeth, claws: small pieces that grow on the bodies. All in human measure on the T pose; shapes.Carry takes them along."""
import numpy as np
TAU=2*np.pi
class Bits:
    """Loose grids with one bone each and a material code: 0 skin, 1 horn, 2 eye."""
    def __init__(s,names):s.names=names;s.V=[];s.F=[];s.U=[];s.W=[];s.C=[];s.n=0
    def grid(s,P,bone,code,shade=1.,red=0.,uv=None,flip=False,weights=None):
        P=np.asarray(P,float);r,c=P.shape[:2];i=np.arange(r*c).reshape(r,c);a,b,d,e=i[:-1,:-1].ravel(),i[1:,:-1].ravel(),i[1:,1:].ravel(),i[:-1,1:].ravel();F=np.concatenate([np.stack([a,b,d],1),np.stack([a,d,e],1)]);F=F[:,::-1] if flip else F
        W=np.zeros((r*c,len(s.names)));W[:,s.names.index(bone)]=1
        if weights is not None:W=weights
        s.V.append(P.reshape(-1,3));s.F.append(F+s.n);s.U.append((np.stack(np.meshgrid(np.linspace(0,1,c),np.linspace(0,1,r)),-1) if uv is None else uv).reshape(-1,2));s.W.append(W);s.C.append(np.stack([np.broadcast_to(np.asarray(shade,float),(r,c)).ravel(),np.broadcast_to(np.asarray(red,float),(r,c)).ravel(),np.full(r*c,code/8.),np.ones(r*c)],1));s.n+=r*c
    def cone(s,path,r,bone,code=1,n=8,shade=None):
        p=np.asarray(path,float);k=len(p);r=np.broadcast_to(np.asarray(r,float),(k,));t=np.gradient(p,axis=0);t/=np.linalg.norm(t,axis=1,keepdims=True);u=np.cross(t,[.2,.31,.9]);u/=np.linalg.norm(u,axis=1,keepdims=True);v=np.cross(t,u);a=np.arange(n+1)/n*TAU;G=p[:,None]+(u[:,None]*np.cos(a)[None,:,None]+v[:,None]*np.sin(a)[None,:,None])*r[:,None,None]
        s.grid(G,bone,code,shade=np.linspace(.62,1,k)[:,None] if shade is None else shade,flip=True)
    def ball(s,c,r,bone,code=2,n=20):
        """The eye looks along +Z; UV.x is the angle from the pupil."""
        th=np.linspace(0,np.pi,n//2+3);a=np.arange(n+1)/n*TAU;G=np.stack([np.sin(th)[:,None]*np.cos(a),np.sin(th)[:,None]*np.sin(a),np.cos(th)[:,None]*np.ones(n+1)],-1);r=np.broadcast_to(np.asarray(r,float),3)
        s.grid(np.asarray(c,float)+G*r,bone,code,uv=np.stack([np.sin(th)[:,None]*np.cos(a)*np.where(th<np.pi/2,1,3)[:,None],np.sin(th)[:,None]*np.sin(a)*np.where(th<np.pi/2,1,3)[:,None]],-1)*.5+.5)
    def out(s):return dict(P=np.concatenate(s.V),F=np.concatenate(s.F),UV=np.concatenate(s.U),W=np.concatenate(s.W),C=np.concatenate(s.C))
def ear(b,length,width,lift,sweep,droop=0.,cup=.35,notch=(),tilt=0.,root=(.0755,1.690,-.024),peak=.33,thick=.0032,tip=.0):
    """A leaf-shaped ear: skin outside, thin red skin inside."""
    m,n=40,15;t=np.linspace(0,1,m);w=width*(np.sin(np.pi*np.clip(t,0,1)**(np.log(.5)/np.log(peak)))**.75*(1-tip*t)+.16*(1-t)**2);
    for at,dep in notch:w=w*(1-dep*np.exp(-((t-at)/.028)**2))
    for sx in (1,-1):
        d=np.array([1.,lift,sweep]);d/=np.linalg.norm(d);c=np.array(root)+np.outer(t*length,d)+np.outer(-droop*length*t**2.2,[0,1,0]);T=np.gradient(c,axis=0);T/=np.linalg.norm(T,axis=1,keepdims=True)
        side=np.cross(T,np.array([.25,0,1.]));side/=np.linalg.norm(side,axis=1,keepdims=True);side=np.where(side[:,1:2]<0,-side,side);ca,sa=np.cos(tilt),np.sin(tilt);nm=np.cross(T,side);nm=np.where(nm[:,2:3]<0,-nm,nm);side,nm=side*ca+nm*sa,nm*ca-side*sa
        q=np.linspace(-1,1,n);curl=cup*(1-t*.55)
        # the front edge folds over, the bowl opens forward
        off=q[None]*w[:,None]/2;dep=(q**2)[None]*(w*curl)[:,None]-.05*w[:,None]*np.exp(-((q-.30)/.30)**2)[None]*(1-t)[:,None];G=c[:,None]+side[:,None]*off[...,None]+nm[:,None]*dep[...,None];K=G-nm[:,None]*((thick*(1-.55*t))[:,None]*np.sqrt(np.clip(1-q**8,0,1))[None])[...,None]
        S=np.array([sx,1,1]);inner=.55+.45*np.abs(q)[None]*np.ones((m,1));red=(np.clip(1.15-abs(q)[None]*1.2,0,1)*np.clip(1.1-t[:,None],0,1))*.85
        b.grid(G*S,"Head",0,shade=np.clip(inner*(.62+.38*t[:,None]),.4,1),red=red,flip=sx>0);b.grid(K*S,"Head",0,shade=np.clip(.6+.6*t[:,None],0,1)*np.ones((1,n)),red=.12,flip=sx<0)
def tusk(b,at,way,length,r,bow=.25,inward=(0,0,-1),n=9):
    for sx in (1,-1):
        s=np.array([sx,1,1]);d=np.array(way,float);d/=np.linalg.norm(d);u=np.array(inward,float);u-=d*(u@d);t=np.linspace(0,1,n)[:,None];b.cone((np.array(at)+d*(t*length)+u*(bow*length*t**2))*s,r*np.clip(1-t[:,0]**1.6,.03,1),"Head",1,9)
def claws(b,human,length,r,feet=0.,P=None):
    """Nails on every finger; on bare toes as well."""
    I=human.id
    for s in ("l","r"):
        for f in ("index","middle","ring","pinky","thumb"):
            a=human.at[I[f"{f}_03_{s}"]];e=human.at[I[f"{f}_04_leaf_{s}"]];d=(e-a)/np.linalg.norm(e-a);up=np.array([0,1,0]) if f!="thumb" else np.array([0,.5,-.5]);t=np.linspace(0,1,7)[:,None];k=.85 if f=="pinky" else 1.
            b.cone(e-d*.012+up*.0022+d*(t*length*k)-up*(.30*length*t**2),r*k*np.clip(1-t[:,0]**1.5,.05,1),f"{f}_03_{s}",1,7)
        if feet and P is not None:
            sx=1 if s=="l" else -1;q=P[(P[:,1]<.05)&(P[:,0]*sx>.02)];lo,hi=(q[:,0]*sx)[q[:,2]>.02].min(),(q[:,0]*sx)[q[:,2]>.02].max()
            for i,u in enumerate(np.linspace(.12,.90,5)):
                x=lo+(hi-lo)*u;near=q[abs(q[:,0]*sx-x)<.012]
                if not len(near):continue
                z=near[:,2].max();y=near[near[:,2]>z-.012][:,1].mean();t=np.linspace(0,1,6)[:,None];L=feet*(1.25 if i==0 else 1.);b.cone(np.array([x*sx,y+.004,z-.012])+t*[0,-.15*L,L]-[0,.0,0]*t**2-np.array([0,.35*L,0])*t**2,r*(1.5 if i==0 else 1.05)*np.clip(1-t[:,0]**1.6,.05,1),f"ball_{s}",1,7)
def features(kind,human,P):
    b=Bits(human.names);ey=np.array([.0330,1.6985,.0785]);r=.0160
    if kind=="orc":
        for sx in (1,-1):b.ball(ey*[sx,1,1]+[0,-.0012,-.0046],r*.94,"Head")
        ear(b,.105,.052,.52,-.62,droop=-.10,cup=.42,notch=((.62,.26),),tilt=.35,peak=.30);tusk(b,(.0285,1.6000,.1130),(.22,1.,.22),.046,.0082,.22);tusk(b,(.0125,1.6060,.1200),(.05,1.,.15),.0125,.0036,.1);claws(b,human,.026,.0068)
    if kind=="orcwoman":
        for sx in (1,-1):b.ball(ey*[sx,1,1]+[0,-.0004,-.0030],r*1.0,"Head")
        ear(b,.115,.046,.50,-.62,droop=-.10,cup=.42,notch=(),tilt=.35,peak=.30);tusk(b,(.0265,1.6030,.1080),(.18,1.,.20),.024,.0052,.22);claws(b,human,.018,.0050)
    if kind=="goblin":
        for sx in (1,-1):b.ball(ey*[sx,1,1]+[sx*.0055,-.0020,-.0005],r*1.30,"Head",n=24)
        ear(b,.250,.100,.40,-.40,droop=.22,cup=.42,notch=((.62,.16),),tilt=.25,peak=.32);tusk(b,(.0220,1.6090,.0985),(.10,-1.,.12),.0150,.0036,.2);tusk(b,(.0320,1.6080,.0915),(.12,1.,.15),.0170,.0040,.2);tusk(b,(.0100,1.6080,.1045),(.03,1.,.10),.0090,.0030,.1);claws(b,human,.034,.0052,.022,P)
    if kind=="troll":
        for sx in (1,-1):b.ball(ey*[sx,1,1]+[0,-.0010,-.0080],r*.90,"Head")
        ear(b,.130,.088,.10,-.50,droop=.40,cup=.36,notch=((.58,.22),),tilt=.30,peak=.38);tusk(b,(.0400,1.6010,.1120),(.30,1.,.10),.050,.0105,.30);tusk(b,(.0170,1.6040,.1230),(.10,1.,.10),.0150,.0062,.1);tusk(b,(.0060,1.6040,.1255),(-.08,1.,.10),.0110,.0056,.1);claws(b,human,.020,.0082,.020,P)
    return b.out()
