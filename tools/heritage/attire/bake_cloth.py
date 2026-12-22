"""python3 tools/heritage/attire/bake_cloth.py assets/heritage/attire
Sixteen 2048 px repeating surfaces in a 4 x 4 sheet, imported as a texture array.
attire_surface: red light and shade, green roughness, blue wear mask. attire_normal: normal."""
import sys,numpy as np,cv2
from scipy.spatial import cKDTree
S=2048;r=np.random.default_rng(11);yy,xx=np.mgrid[0:S,0:S].astype(np.float32)/S
def noise(f,o=5,fall=.55,seed=0,sx=1,sy=1):
    g=np.random.default_rng(seed);out=np.zeros((S,S),np.float32);a=1;t=0
    for k in range(o):
        n,m=max(1,int(f*sy))*2**k,max(1,int(f*sx))*2**k
        if max(n,m)>S:break
        q=g.random((n,m)).astype(np.float32);q=np.pad(q,2,mode="wrap");z=cv2.resize(q,None,fx=S/m,fy=S/n,interpolation=cv2.INTER_CUBIC);u,v=int(2*S/n),int(2*S/m);out+=a*z[u:u+S,v:v+S];t+=a;a*=fall
    return out/t*2-1
def strokes(n,length,width,ang,spread,bend=.3,seed=0,layers=True):
    g=np.random.default_rng(seed);im=np.zeros((S,S),np.uint8);p=g.random((n,2))*S;a=ang+g.normal(0,spread,n);L=length*g.uniform(.6,1.3,n)*S;b=g.normal(0,bend,n);sh=np.linspace(40,255,n).astype(int) if layers else g.integers(60,255,n)
    t=np.linspace(0,1,7)
    for i in range(n):
        an=a[i]+b[i]*t;q=np.stack([np.cos(an),np.sin(an)],1)*L[i]/6;c=p[i]+np.cumsum(q,0);v=int(np.clip(sh[i]*g.uniform(.72,1.05),0,255))
        lo,hi=c.min(0),c.max(0)
        for ox in ([0]+([S] if lo[0]<4 else [])+([-S] if hi[0]>S-4 else [])):
            for oy in ([0]+([S] if lo[1]<4 else [])+([-S] if hi[1]>S-4 else [])):cv2.polylines(im,[np.round((c+[ox,oy])*16).astype(np.int32)],False,v,width,cv2.LINE_AA,4)
    return im.astype(np.float32)/255
def cells(n,seed=0,k=2,sq=1.,size=S):
    g=np.random.default_rng(seed);p=g.random((n,2))
    for _ in range(2):
        q=np.concatenate([p+[i,j] for i in (-1,0,1) for j in (-1,0,1)]);d,i=cKDTree(q).query(p,k=4);p=(p+.18*((p[:,None]-q[i[:,1:]]).mean(1)))%1
    q=np.concatenate([p+[i,j] for i in (-1,0,1) for j in (-1,0,1)]);z=np.stack([xx[::S//size,::S//size].ravel(),yy[::S//size,::S//size].ravel()],1);d,i=cKDTree(q*[1,1]).query(z,k=k,workers=-1);d=d.reshape(size,size,k).astype(np.float32);i=(i%n).reshape(size,size,k)
    if size!=S:d=np.stack([cv2.resize(d[...,q_],(S,S),interpolation=cv2.INTER_LINEAR) for q_ in range(k)],-1);i=cv2.resize(i.astype(np.float32),(S,S),interpolation=cv2.INTER_NEAREST).reshape(S,S,-1).astype(int)
    return d,i
def blur(a,s):
    k=int(s*3)+1;p=cv2.copyMakeBorder(a,k,k,k,k,cv2.BORDER_WRAP);return cv2.GaussianBlur(p,(0,0),s)[k:-k,k:-k]
def normal(h,metres):
    """h in metres."""
    px=metres/S;dx=(np.roll(h,-1,1)-np.roll(h,1,1))/(2*px);dy=(np.roll(h,-1,0)-np.roll(h,1,0))/(2*px);l=1/np.sqrt(dx*dx+dy*dy+1);return np.stack([-dx*l,dy*l,l],-1)*.5+.5
def nz(a):lo,hi=np.percentile(a,[.5,99.5]);return np.clip((a-lo)/(hi-lo),0,1).astype(np.float32)
OUT=[]
def put(shade,rough,wear,h,metres):OUT.append(tuple((np.clip(q,0,1)*255+.5).astype(np.uint8) for q in (np.stack([shade,rough*np.ones_like(shade),wear],-1).astype(np.float32),normal(h.astype(np.float32),metres))));print(len(OUT)-1,flush=True)
def weave(n,m,kind,seed,irr,th):
    w=noise(3,3,.6,seed)*irr;w2=noise(3,3,.6,seed+1)*irr;U=xx*n+w*.8;V=yy*m+w2*.8;iu=np.floor(U).astype(int);iv=np.floor(V).astype(int);fu=U-iu-.5;fv=V-iv-.5
    g=np.random.default_rng(seed);tu=1+irr*g.normal(0,.32,n)[iu%n];tv=1+irr*g.normal(0,.32,m)[iv%m]
    cu=np.sqrt(np.clip(1-(fu*2/ (1.02*np.clip(tu,.7,1.2)))**2,0,1));cv=np.sqrt(np.clip(1-(fv*2/(1.02*np.clip(tv,.7,1.2)))**2,0,1))
    if kind=="tabby":s=np.where((iu+iv)%2==0,1,-1);bu=np.cos(fv*np.pi);bv=np.cos(fu*np.pi);hu=cu*.6+.4*s*bu;hv=cv*.6-.4*s*bv
    elif kind=="twill":
        ph=(iu+iv)%4;q=((U+iv)%4)/4;q2=((V+iu)%4)/4;hu=cu*.6+.42*np.sin((q2)*2*np.pi+.4);hv=cv*.6-.42*np.sin((q)*2*np.pi+.4+0*ph)
    elif kind=="satin":hu=cu*.6+.5;hv=cv*.5-.2+1.0*(((iu*2+iv)%5)==0)
    t=np.maximum(hu,hv);wu=hu>hv;tw=np.where(wu,np.sin((fu*1.5+V*1.4)*2*np.pi),np.sin((fv*1.5+U*1.4)*2*np.pi));f=np.where(wu,g.normal(0,1,n)[iu%n],g.normal(0,1,m)[iv%m]);return t+.05*tw,wu,f
def cloth(kind,n,m,seed,irr,metres,depth,contrast,fuzz):
    t,wu,f=weave(n,m,kind,seed,irr,1);h=nz(t);fz=strokes(9000,.02,1,0,2.,1.,seed+5) if fuzz else 0;slub=noise(6,4,.6,seed+7,sx=1,sy=1);sh=.62+contrast*(h-.5)+.05*f+.05*slub+(.10*(fz>.75) if fuzz else 0);put(sh,.86+.08*(1-h),nz(noise(4,5,.6,seed+3)),h*depth+fuzz*fz*.0002,metres)
cloth("tabby",224,208,1,.55,.16,.00035,.42,.4)          # 0 linen
cloth("twill",168,160,2,.35,.16,.00050,.42,1.)          # 1 wool twill
f=strokes(52000,.020,2,0,3.,1.1,20);h=nz(blur(f,1.2)+.35*noise(12,6,.6,21));put(.50+.30*h+.10*f,.95,nz(noise(5,5,.6,22)),h*.0009,.20)                       # 2 felt
d,i=cells(15000,3,3);g=np.clip((d[...,1]-d[...,0])*150,0,1);cr=nz(np.abs(noise(9,4,.55,31)));cr2=np.clip(1-cr*9,0,1);h=.55*g**.6+.35*nz(noise(7,6,.6,32))-.5*cr2;sc=strokes(500,.05,2,.5,2.,.2,33,False);put(.48+.22*g+.16*nz(noise(5,6,.6,34))-.16*cr2,.52+.22*(1-g)+.12*nz(noise(6,4,.6,35)),nz(noise(4,5,.6,36))*.7+.3*sc,h*.00050-sc*.0001,.30)      # 3 leather
f=strokes(60000,.012,2,1.45,.5,.4,40);h=nz(blur(f,1.)+.5*noise(10,7,.65,41));bl=nz(noise(3,5,.6,42));put(.52+.20*h+.22*(bl-.5),.93,bl,h*.0006+.0012*nz(noise(5,4,.5,43)),.30)                      # 4 buckskin
f=strokes(30000,.12,3,1.57,.16,.35,50);f2=strokes(9000,.09,2,1.57,.22,.4,51);h=nz(f*.75+.4*f2);lk=nz(noise(9,3,.6,52,sx=2,sy=.5));put(.22+.62*h*(.6+.4*lk)+.08*lk,.88,lk,h*.0035+lk*.003,.22)     # 5 fur
n,m=16,22;P=S//n;h=np.full((S*1,S),-1.,np.float32);col=np.zeros((S,S),np.float32);R=.60*P;w=.105*P;K=int(R+w)+3;Y,X=np.mgrid[-K:K+1,-K:K+1].astype(np.float32);g=np.random.default_rng(6)
for ro in range(m):
    for c in range(n):
        cx=(c+.5*(ro%2))*P;cy=ro*S/m;ti=1 if ro%2 else -1;q=np.hypot(X,Y*1.0);t=np.sqrt(np.clip(w*w-(q-R)**2,0,None));z=np.where(t>0,t+ti*Y*.30+ .12*P,-1e3);ix=(np.arange(-K,K+1)+int(cx))%S;iy=(np.arange(-K,K+1)+int(cy))%S;u=np.ix_(iy,ix);b=z>h[u]*1.;q0=h[u];q0[b]=z[b];h[u]=q0;c0=col[u];c0[b]=g.uniform(.75,1.05);col[u]=c0
hh=np.where(h>-1,h,-.55*P);z=nz(blur(np.maximum(hh,-.4*P),.8));put(np.where(h>-1,.30+.62*z*col,.05),np.where(h>-1,.36,.95),nz(noise(6,5,.6,62)),hh*(.128/S)*.9,.128)   # 6 mail
d,i=cells(420,7,2);fa=(d[...,0]**2)*30;sc=strokes(1600,.10,1,.4,1.6,.12,71,False);pt=np.clip(noise(90,3,.6,72)*3-1.55,0,1);h=-nz(fa)*.0+fa;ox=nz(noise(4,6,.6,73));put(.74+.10*(1-nz(fa))-.20*pt+.07*sc-.14*np.clip(ox-.62,0,1)*2,.30+.22*ox+.30*pt+.12*sc,ox,h*.0014-pt*.0003-sc*.00006,.40)       # 7 metal
g1=noise(4,5,.6,80,sx=9,sy=.7);rg=np.sin((xx*22+g1*1.6)*2*np.pi)*.5+.5;po=strokes(9000,.035,2,1.57,.02,.03,81);h=.5*rg+.5*nz(noise(30,4,.6,82,sx=6,sy=.4));put(.42+.24*h+.10*nz(g1)-.20*(po>.55)*po,.66+.12*(1-h),nz(noise(4,4,.6,83)),h*.0003-(po>.55)*.0002,.50)      # 8 wood
st=strokes(16000,.05,2,1.57,.05,.05,90);h=.6*nz(noise(9,6,.6,91,sx=1,sy=.35))+.3*st;put(.74+.14*h-.12*np.clip(noise(40,3,.6,92)*3-1.4,0,1),.46+.2*(1-h),nz(noise(4,5,.6,93)),h*.0004,.25)   # 9 bone
d,i=cells(130,10,2);d2,i2=cells(900,11,2);a=(d[...,0]**2)*8;rp=np.sin(d[...,0]*420+i[...,0])*.012*np.exp(-d[...,0]*12);h=a+.35*(d2[...,0]**2)*30+rp*.4;g=np.random.default_rng(10);put(.52+.20*g.random(130)[i[...,0]]+.12*nz(noise(7,6,.6,101))-.12*nz(d[...,0]),.30+.15*nz(noise(6,5,.6,102)),nz(noise(3,5,.6,103)),h*.030,.25)   # 10 knapped flint
t,wu,f=weave(200,200,"satin",12,.15,1);X_=(xx*2)%1-.5;Y_=(yy*2)%1-.5;row=((yy*2).astype(int)%2);q=np.hypot(X_,Y_*.75);an=np.arctan2(X_,-Y_);mo=(q<.33+.07*np.cos(an*6))&(q>.25+.05*np.cos(an*6))|(q<.16+.05*np.cos(an*8))&(q>.05);mo=blur(mo.astype(np.float32),1.5);h=nz(t);put(.60+.14*(h-.5)+.17*mo,.42+.24*(1-mo),nz(noise(4,4,.6,112)),h*.0001+mo*.0003,.24)     # 11 damask
w=14;U=xx*w;V=yy*w*1.;iu=np.floor(U).astype(int);fu=U-iu;dg=np.where(iu%2==0,1,-1);q=(V*3+dg*(fu-.5)*2.4)%1;h=np.sin(np.pi*q)**.5*np.sin(np.pi*np.clip(fu,0.02,.98))**.35;fi=noise(60,3,.6,120,sx=3,sy=.6);put(.42+.42*h+.08*fi,.62,nz(noise(5,4,.6,121)),h*.0016,.20)     # 12 plaited straw
gr=nz(noise(30,5,.65,130));sc=strokes(3000,.02,1,0,3.,.2,131,False);d,i=cells(5000,13,2);h=.5*gr+.3*np.clip((d[...,1]-d[...,0])*60,0,1);put(.55+.30*(gr-.5)+.1*sc,.90,nz(noise(4,6,.6,132)),h*.0009,.30)      # 13 ground stone
f=strokes(50000,.35,2,1.57,.012,.05,140);lk=nz(noise(10,3,.6,141,sx=3,sy=.25));h=nz(f);put(.30+.55*h*(.65+.35*lk)+.05*lk,.46+.20*(1-h),lk,h*.0012+lk*.0022,.20)     # 14 hair strands
pa=nz(noise(3,6,.6,150));br=strokes(9000,.10,4,1.57,.06,.04,151,False);ck=np.clip(1-nz(np.abs(noise(14,4,.6,152)))*14,0,1);put(.66+.10*(br-.5)+.10*(pa-.5)-.22*ck*(pa>.6),.70+.1*br,pa,br*.00016-ck*(pa>.6)*.0003,.40)      # 15 painted wood
out=sys.argv[1]
for k,nm in ((0,"attire_surface"),(1,"attire_normal")):
    im=np.concatenate([np.concatenate([OUT[a*4+b][k] for b in range(4)],1) for a in range(4)],0);cv2.imwrite("%s/%s.webp"%(out,nm),im[:,:,::-1],[cv2.IMWRITE_WEBP_QUALITY,90 if k==0 else 93])
    cv2.imwrite("/tmp/%s.jpg"%nm,cv2.resize((np.concatenate([np.concatenate([OUT[a*4+b][k][:512,:512] for b in range(4)],1) for a in range(4)],0))[:,:,::-1],None,fx=.6,fy=.6,interpolation=cv2.INTER_AREA))
