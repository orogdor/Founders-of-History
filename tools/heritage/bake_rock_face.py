"""Tileable broken rock, 2048 px over 2.6 m: colour, and normal + hollow in one picture.
    python3 tools/heritage/bake_rock_face.py [folder]"""
import numpy as np,cv2,os,sys
N=2048
OUT=sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','heritage','rock')
rng=np.random.default_rng(11)
fy=np.fft.fftfreq(N)[:,None]*N;fx=np.fft.rfftfreq(N)[None,:]*N

def cloud(lo,hi,power,sx=1.,sy=1.):
    """Noise with waves between lo and hi per tile."""
    f=np.sqrt((fx*sx)**2+(fy*sy)**2);f[0,0]=1
    a=f**-power*(1-np.exp(-(f/lo)**4))*np.exp(-(f/hi)**2)
    s=np.fft.rfft2(rng.standard_normal((N,N)).astype(np.float32))*a
    r=np.fft.irfft2(s,s=(N,N)).astype(np.float32);return (r-r.mean())/r.std()

def cells(n,warp,squash=1.):
    """Distance to the nearest joint and a value for each piece, on a torus."""
    p=rng.random((n,2))*N
    yy,xx=np.mgrid[0:N,0:N].astype(np.float32)
    xx=(xx+warp[0])%N;yy=(yy+warp[1])%N
    from scipy.spatial import cKDTree
    q=np.concatenate([p+[i*N,j*N] for i in(-1,0,1) for j in(-1,0,1)]);ids=np.tile(np.arange(n),9)
    q[:,1]*=squash
    d,i=cKDTree(q).query(np.stack([xx.ravel(),yy.ravel()*squash],1),k=2,workers=2)
    a=q[i[:,0]];b=q[i[:,1]];m=(a+b)*.5;v=b-a;v/=np.linalg.norm(v,axis=1,keepdims=True)
    edge=np.abs(((np.stack([xx.ravel(),yy.ravel()*squash],1)-m)*v).sum(1))
    val=rng.random(n);slope=rng.normal(size=(n,2))
    k=ids[i[:,0]];rel=np.stack([xx.ravel(),yy.ravel()*squash],1)-a
    tilt=(rel*slope[k]).sum(1)
    return edge.reshape(N,N).astype(np.float32),val[k].reshape(N,N).astype(np.float32),tilt.reshape(N,N).astype(np.float32)

w=[cloud(3,30,1.6)*26,cloud(3,30,1.6)*26]
e1,v1,t1=cells(26,w,1.35)
w2=[a+cloud(8,60,1.3)*12 for a in w]
e2,v2,t2=cells(210,w2,1.2)
grain=cloud(90,900,.55);pits=np.clip(cloud(60,420,.8)-1.05,0,3);swell=cloud(2,14,1.8);fine=cloud(260,1100,.1)
scar=np.clip(cloud(5,70,1.9),-2,2)
open1=np.clip(cloud(2,9,1.2)*.5+.35,0,1);open2=np.clip(cloud(3,14,1.2)*.6+.05,0,1)
c1=np.exp(-(e1/(3.2+3*open1))**2)*open1;c2=np.exp(-(e2/2.0)**2)*open2
h=swell*5+scar*3.4+v1*13+t1*.030+(v2*5+t2*.045)*.75+grain*.85+fine*.35-pits*3.0-c1*17-c2*6
h=cv2.GaussianBlur(h,(0,0),.7,borderType=cv2.BORDER_WRAP) if False else h
def wrapblur(a,s):
    k=int(s*4);b=cv2.copyMakeBorder(a,k,k,k,k,cv2.BORDER_WRAP);return cv2.GaussianBlur(b,(0,0),s)[k:-k,k:-k]
h=wrapblur(h.astype(np.float32),.8)
gx=(np.roll(h,-1,1)-np.roll(h,1,1))*.5;gy=(np.roll(h,-1,0)-np.roll(h,1,0))*.5
k=.55;nz=1/np.sqrt(1+(gx*k)**2+(gy*k)**2);nx=-gx*k*nz;ny=gy*k*nz
hollow=np.clip(.5+(h-wrapblur(h,14))/34,0,1)*.6+np.clip(.5+(h-wrapblur(h,3.5))/12,0,1)*.4
# Neutral stone: the shader gives it the colour of its mineral.
tone=.56+.055*swell*.4+(v1-.5)*.13+(v2-.5)*.075+grain*.030+scar*.018
tone*=.62+.62*hollow
tone-=c1*.17+c2*.10+pits*.05
speck=cloud(300,1200,0.)
tone+=np.where(speck>2.1,.10,0)-np.where(speck<-2.2,.10,0)
warm=cloud(2,20,1.5)
rgb=np.stack([tone*(1+.030*warm),tone*(1+.002*warm),tone*(1-.040*warm)],2)
os.makedirs(OUT,exist_ok=True)
cv2.imwrite(os.path.join(OUT,'rock_face.webp'),(np.clip(rgb,0,1)[:,:,::-1]*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,93])
cv2.imwrite(os.path.join(OUT,'rock_shape.webp'),(np.clip(np.stack([hollow,ny*.5+.5,nx*.5+.5],2),0,1)*255+.5).astype(np.uint8),[cv2.IMWRITE_WEBP_QUALITY,95])
cv2.imwrite('/tmp/m/rockface.jpg',np.hstack([cv2.resize((np.clip(rgb,0,1)[:,:,::-1]*255).astype(np.uint8),(900,900),interpolation=cv2.INTER_AREA),(np.clip(rgb,0,1)[:900,:900,::-1]*255).astype(np.uint8)]))
