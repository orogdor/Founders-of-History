"""python3 tools/mythic_assets/bake_rawhide.py [assets/heritage]
Covers the orc camps are made of: hides of many beasts laced into one sheet (rawhide). Two metres to a repeat,
the same three maps as the coverings of the houses (tools/heritage/bake_coverings.py)."""
import sys,os
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,os.path.join(HERE,"..","heritage"))
import bake_coverings as B
from bake_coverings import noise,lines,srgb,SIZE,save
def lerp(a,b,t):return a+(b-a)*t
def smooth(a,b,x):t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def rawhide(out):
    r=np.random.default_rng(91);y,x=np.mgrid[0:SIZE,0:SIZE].astype(np.float32)/SIZE*2.
    wx=.055*noise(SIZE,2,2,1.4,92)+.0040*noise(SIZE,9,2,1.,93);wy=.055*noise(SIZE,2,2,1.4,94)+.0040*noise(SIZE,9,2,1.,95);X,Y=x+wx,y+wy
    # hides lie like bricks, a little askew
    pts=[]
    for j in range(3):
        for i in range(3):pts.append(((i+.5*(j%2)+.25+r.uniform(-.13,.13))/3*2.,(j+.5+r.uniform(-.12,.12))/3*2.))
    P=np.array(pts,np.float32);n=len(P);best=np.full((SIZE,SIZE),9.,np.float32);sec=best.copy();a=np.zeros((SIZE,SIZE),np.int16);b=a.copy();ax=np.zeros_like(best);ay=ax.copy();bx=ax.copy();by=ax.copy()
    for k,(px,py) in enumerate(P):
        for ox in (-2,0,2):
            for oy in (-2,0,2):
                qx,qy=px+ox,py+oy;d=np.hypot(X-qx,Y-qy);c=d<best;m=(~c)&(d<sec)
                for t,s in ((sec,best),(b,a),(bx,ax),(by,ay)):t[c]=s[c]
                best[c]=d[c];a[c]=k;ax[c]=qx;ay[c]=qy;sec[m]=d[m];b[m]=k;bx[m]=qx;by[m]=qy
    gx,gy=bx-ax,by-ay;L=np.hypot(gx,gy);gx/=L;gy/=L;edge=((ax+bx)/2-X)*gx+((ay+by)/2-Y)*gy   # metres to the seam
    along=-(X-(ax+bx)/2)*gy+(Y-(ay+by)/2)*gx;over=a>b;s=np.where(over,edge,-edge)                 # >0 on the hide that lies on top
    # colour of each beast
    tones=[["b08d66","cfb189","e2caa4"],["8a6240","ab8157","c69e72"],["9a8468","b9a487","d3c1a5"],["6f4c30","8c6643","a98058"],["a87a4e","c5996a","dcb78a"],["7d6a56","9b8871","b8a68d"],["98643c","b67f52","cd9c6e"],["bfa27c","d8bf9b","ead6b6"],["5d4430","785a41","957558"]]
    big,mid,fine=noise(SIZE,4,5,.6,96),noise(SIZE,17,5,.45,97),noise(SIZE,85,4,.25,98);grain=noise(SIZE,70,4,.2,99,(1,6));grain2=noise(SIZE,70,4,.2,100,(6,1))
    v=np.clip(.5+.16*big+.10*mid+.05*fine,0,1);rgb=np.zeros((SIZE,SIZE,3),np.float32);h=big*.0030+mid*.0011
    order=r.permutation(9);mean=[srgb(c) for c in ('8c6b4a','b3916a','d0b187')]
    for k in range(n):
        m=a==k;t=[lerp(q,srgb(c),.58) for q,c in zip(mean,tones[order[k]])];q=v[m][:,None];g=(grain if k%2 else grain2)[m][:,None];c=np.where(q<.5,lerp(t[0],t[1],q*2),lerp(t[1],t[2],q*2-1))*(1+.07*g)
        # a darker spine down the middle of the beast, pale belly at the rims
        u=(X[m]-ax[m])*np.cos(k*1.3)+(Y[m]-ay[m])*np.sin(k*1.3);c=c*(1-.30*np.exp(-(u/.045)**2)*smooth(.02,.10,edge[m]))[:,None]*(1+.10*(1-smooth(.03,.22,edge[m])))[:,None];rgb[m]=c
    # patches where the hair was left on
    strand=np.clip(.5+.42*noise(SIZE,64,4,.15,102,(1,11)),0,1.3);hair=smooth(.35,1.25,noise(SIZE,4,3,.8,101)+.55*(strand-.5)-.35)*smooth(.03,.12,edge);rgb=rgb*(1-hair[...,None]*.62)+srgb("6a4c31")*hair[...,None]*(.20+.75*strand[...,None]);h=h+hair*(.0016+.0030*strand)
    # creases, scars, brands of thorns
    crease=np.clip(1-np.abs(noise(SIZE,8,5,.5,103))/.045,0,1);scar=lines(34,104,7,.25,1.5);rgb=rgb*(1-.17*crease-.0*scar)[...,None];rgb=lerp(rgb,rgb*1.25,np.clip(scar,0,1)[...,None]*.6);h=h-crease*.0012+scar*.0004
    # seams: the upper hide steps over the lower one, puckered by whip stitches of thong
    pitch=.036;cell=np.floor(along/pitch);f=along/pitch-cell-.5;lap=smooth(-.004,.002,s);h=h+lap*.0036*np.exp(-np.maximum(s,0)/.20)
    pucker=np.exp(-np.abs(s)/.045)*np.cos(f*2*np.pi);h=h+pucker*.0016;rgb=rgb*(1-.16*np.exp(-np.abs(s)/.045)*(.5-.5*np.cos(f*2*np.pi)))[...,None]
    shadow=np.exp(-((s+.004)/.0042)**2);rgb=rgb*(1-.62*shadow)[...,None];rim=np.exp(-((s-.0035)/.0030)**2);rgb=rgb*(1+.25*rim)[...,None]
    slant=f+s*9.;thong=smooth(.17,.11,np.abs(slant))*smooth(.0190,.0165,np.abs(s-.001));rnd=np.sqrt(np.clip(1-(slant/.17)**2,0,1))
    ho=np.exp(-(((np.abs(s-.001)-.0185)/.0042)**2+(slant/.20)**2)*1.2);rgb=rgb*(1-.72*ho)[...,None];h=h-ho*.0018
    rgb=rgb*(1-thong[...,None])+srgb("8f6d47")*(.55+.60*rnd[...,None])*(1+.15*fine[...,None])*thong[...,None];h=h+thong*rnd*.0040
    # smoke and rain
    stain=smooth(.6,1.8,noise(SIZE,6,5,.55,105,(1,3)));rgb=rgb*(1-.20*stain)[...,None];wear=.10*thong-.05*hair
    save(out,"rawhide",np.clip(rgb,0,1),h,rough=.80,strength=1.05,wear=wear)
if __name__=="__main__":rawhide(sys.argv[1] if len(sys.argv)>1 else "assets/heritage")
