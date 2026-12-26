"""python3 tools/mythic_assets/bodies.py <out dir> [kind ...]: skinned bodies and the shared paint maps."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from folk import *;import shapes,parts
TAU=2*np.pi
def noise(P,seed,scale,oct_=3):
    """Smooth value noise in space."""
    r=np.random.default_rng(seed);out=0;amp=1;tot=0
    for o in range(oct_):
        T=r.random((32,32,32));q=P/scale*2**o+17.3;i=np.floor(q).astype(int);f=q-i;f=f*f*(3-2*f);v=0
        for dx in (0,1):
            for dy in (0,1):
                for dz in (0,1):w=np.abs(1-dx-f[:,0])*np.abs(1-dy-f[:,1])*np.abs(1-dz-f[:,2]);v=v+w*T[(i[:,0]+dx)%32,(i[:,1]+dy)%32,(i[:,2]+dz)%32]
        out=out+amp*v;tot+=amp;amp*=.5
    return out/tot
def hollows(m,P,N,rounds=10):
    """How deep a point lies among its neighbours: creases go dark, edges stay light."""
    A=m.smooth(P,rounds,.6);d=((A-P)*N).sum(1);k=np.percentile(abs(d),97)+1e-9;return np.clip(1-np.clip(d/k,0,1.6)*.55+np.clip(-d/k,0,1)*.10,.25,1)
def gauss(P,at,r):r=np.broadcast_to(np.array(r,float),3);return np.exp(-(((P-np.array(at,float))/r)**2).sum(1))
def sides(P,at,r):return gauss(P,at,r)+gauss(P,np.array(at)*[-1,1,1],r)
def colours(kind,m,O,P,N,I):
    """COLOR channels from the place on the human figure."""
    red=sides(O,(.013,1.616,.108),(.026,.009,.02))*.8+gauss(O,(0,1.655,.125),(.02,.018,.03))*(.55 if kind!="orc" else .3)+sides(O,(.033,1.690,.085),(.020,.010,.02))*.55
    hand=m.W[:,[i for n,i in I.items() if n.split("_")[0] in("index","middle","ring","pinky","thumb")]].sum(1);red+=hand*.35+m.W[:,I["hand_l"]]*0
    red+=sides(O,(.463,1.455,-.09),(.03,.05,.03))*.35+sides(O,(.114,.54,.02),(.04,.05,.04))*.30
    pale=np.clip(gauss(O,(0,1.20,.12),(.13,.26,.09))*1.1+gauss(O,(0,1.52,.06),(.06,.06,.05))*.8+gauss(O,(0,1.585,.07),(.06,.03,.05))*.5,0,1);arm=(abs(O[:,0])>.24)&(O[:,1]>1.3);pale+=arm*np.clip(-N[:,1]*1.1-.1,0,1)*.65;thigh=(O[:,1]<.95)&(~arm);pale+=thigh*np.clip(-N[:,0]*np.sign(O[:,0]),0,1)*.45
    mott=np.clip((noise(O,3,.085)-.5)*2.2+.58+(noise(O,9,.020,2)-.5)*.6,0,1)
    return np.stack([hollows(m,P,N),np.clip(red,0,1),mott,np.clip(pale,0,1)],1)
def build(kind,out,human,base):
    b=base.copy();O=b.P.copy();N0=b.normals();cP,face=shapes.sculpt(kind,human,b.P,N0);carry=shapes.Carry(human,kind);b.P=carry(cP,b.W);N=b.normals()
    if human.sex=="female":
        # always under clothes: the skin steps back a little so that it never shows through them
        q=smoothstep(1.345,1.30,O[:,1])*smoothstep(1.02,1.10,O[:,1])*smoothstep(.185,.145,abs(O[:,0]));b.P=b.P-N*(q*.012+sides(O,(.075,1.268,.105),(.075,.062,.085))*.024)[:,None]
    C=colours(kind,b,O,b.P,N0,human.id);R=O[:,:2]
    ex=dict(col=C,uv2=R);skin=split(b,b.M==0,N,ex);head=split(b,b.M==1,N,ex);x=parts.features(kind,human,face)
    if human.sex=="female":on=x["W"][:,human.id["Head"]]>.5;x["P"][on]=human.face_to(x["P"][on]);O=np.where((O[:,1]>1.49+human.rise)[:,None],human.face_to(O,True),O*[1.,1.018,1.])
    XP=carry(x["P"],x["W"]);xm=Mesh(XP,x["F"],np.zeros((len(x["F"]),3,2)),np.zeros(len(x["F"])),x["W"]);f0,inv=weld(XP,1e-6);wm=Mesh(XP[f0],inv[x["F"]],xm.UV,xm.M,x["W"][f0]);good=(wm.F[:,0]!=wm.F[:,1])&(wm.F[:,1]!=wm.F[:,2])&(wm.F[:,0]!=wm.F[:,2]);wm.F=wm.F[good];xn=wm.normals()[inv];code=np.round(x["C"][:,2]*8);fc=code[x["F"][:,0]]
    def bit(k):f=x["F"][fc==k];u=np.unique(f);new=np.full(len(XP),-1);new[u]=np.arange(len(u));return dict(v=XP[u],n=xn[u],uv=x["UV"][u],W=x["W"][u],f=new[f],col=x["C"][u],uv2=x["P"][u][:,:2])
    e=bit(0)
    # ears borrow a quiet patch of the head's layout
    crown=head["uv"][np.argmin(np.linalg.norm(O[head["src"]]-[0,1.80,-.02],axis=1))];e["uv"]=crown+(e["uv"]-.5)*.05;e["col"]=np.stack([e["col"][:,0],e["col"][:,1],np.clip(noise(x["P"][np.unique(x["F"][fc==0])],3,.05)*1.1,0,1),np.zeros(len(e["v"]))],1)
    k=len(head["v"]);head={q:np.concatenate([head[q],e[q]+(k if q=="f" else 0)]) for q in ("v","n","uv","W","col","uv2","f")}
    mats=[{"name":n,"pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.7}} for n in ("FolkBody","FolkHead","FolkHorn","FolkEye")]
    write(f"{out}/{kind}_body.glb",[("SkinBody",skin,0),("SkinHead",head,1),("SkinHorn",bit(1),2),("SkinEyes",bit(2),3)],human.names,carry.at,human.parent,materials=mats)
    print(kind,"height %.2f"%b.P[:,1].max(),"faces",len(skin["f"]),len(head["f"]),sum(len(bit(q)["f"]) for q in (1,2)),"KB",os.path.getsize(f"{out}/{kind}_body.glb")//1024)
# ------------------------------------------------------------------ paint and scars, drawn in the figures' own layouts
def unfold(m,size,O):
    """Place on the figure for every texel."""
    X=np.full((size,size,3),np.nan);uv=m.UV*size-.5
    for f,t in zip(m.F,uv):
        lo=np.floor(t.min(0)).astype(int)-1;hi=np.ceil(t.max(0)).astype(int)+2;lo=np.maximum(lo,0);hi=np.minimum(hi,size)
        if (hi<=lo).any():continue
        xs,ys=np.meshgrid(np.arange(lo[0],hi[0]),np.arange(lo[1],hi[1]));a,b,c=t;d=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1])
        if abs(d)<1e-9:continue
        u=((b[1]-c[1])*(xs-c[0])+(c[0]-b[0])*(ys-c[1]))/d;v=((c[1]-a[1])*(xs-c[0])+(a[0]-c[0])*(ys-c[1]))/d;w=1-u-v;e=.6/max(1,np.sqrt(abs(d)));q=(u>-e)&(v>-e)&(w>-e);X[ys[q],xs[q]]=(u[...,None]*O[f[0]]+v[...,None]*O[f[1]]+w[...,None]*O[f[2]])[q]
    return X
def stroke(P,pts,w0,w1=None,front=None):
    """Brush stroke along a path: 1 inside, soft edge."""
    p=np.array(pts,float);w1=w0 if w1 is None else w1;best=np.full(len(P),9.);u=np.zeros(len(P));L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    for i in range(len(p)-1):
        a,b=p[i],p[i+1];e=b-a;t=np.clip(((P-a)@e)/(e@e),0,1);d=np.linalg.norm(P-a-t[:,None]*e,axis=1);q=d<best;best=np.where(q,d,best);u=np.where(q,(L[i]+t*(L[i+1]-L[i]))/L[-1],u)
    w=w0+(w1-w0)*u;return smoothstep(1.15,.80,best/np.maximum(w,1e-6))
def pair(P,pts,*a):return np.maximum(stroke(P,pts,*a),stroke(P,np.array(pts,float)*[-1,1,1],*a))
def paint_head(P):
    """R bars under the eyes and down the chin, G one dark half with a hand print, B dots and brow lines, A tattoo and scars."""
    r=np.maximum.reduce([pair(P,[(.020,1.676,.102),(.046,1.672,.086),(.066,1.664,.050)],.0052,.003),pair(P,[(.022,1.664,.104),(.050,1.656,.078),(.066,1.648,.045)],.0045,.002),stroke(P,[(0,1.606,.115),(0,1.572,.105),(0,1.545,.06)],.007,.003),pair(P,[(.016,1.604,.112),(.017,1.572,.098),(.016,1.550,.06)],.0050,.002),stroke(P,[(0,1.735,.105),(0,1.775,.090),(0,1.812,.03),(0,1.80,-.05)],.010,.006)])
    g=smoothstep(.72,.42,np.linalg.norm((P-[.050,1.655,.070])/[.055,.075,.10],axis=1));g=np.maximum(g*.0,smoothstep(1.695,1.690,abs(P[:,1]-1.698)*4+1.640)*smoothstep(.02,.05,P[:,2])*1.0)
    d=np.zeros(len(P))
    for k in range(6):x=.012+.011*k;d=np.maximum(d,pair(P,[(x,1.728+.004*np.sin(k*.6),.104-.0045*k),(x+.0001,1.728,.104-.0045*k)],.0030))
    for k in range(4):y=1.655-.013*k;d=np.maximum(d,pair(P,[(.040+.004*k,y,.092-.005*k),(.0401+.004*k,y,.092-.005*k)],.0030))
    d=np.maximum(d,pair(P,[(.010,1.742,.106),(.034,1.752,.098),(.058,1.744,.068)],.0026,.0012))
    a=np.maximum.reduce([pair(P,[(.070,1.735,.030),(.078,1.715,.0),(.076,1.755,-.03),(.062,1.785,-.01)],.0042,.002),pair(P,[(.062,1.770,.030),(.072,1.755,.0),(.070,1.785,-.035)],.0035,.0015),stroke(P,[(.018,1.745,.106),(.028,1.700,.104),(.036,1.660,.100),(.038,1.640,.095)],.0016,.0010)]);return np.stack([r,g,d,a],1)
def paint_body(P):
    """R claw marks on chest and back, G bands on the arms and legs, B rows of dots, A tattoo knots and scars."""
    r=np.zeros(len(P));z=np.zeros(len(P))
    for k in (-1,0,1):
        x=.055*k;r=np.maximum(r,stroke(P,[(x+.055,1.42,.10),(x+.020,1.33,.13),(x-.030,1.20,.13)],.0125,.004));r=np.maximum(r,stroke(P,[(x+.055,1.44,-.13),(x+.010,1.32,-.15),(x-.030,1.18,-.12)],.0125,.004))
    ax=abs(P[:,0]);arm=(ax>.24)&(P[:,1]>1.3);leg=(P[:,1]<.95)
    g=np.zeros(len(P))
    for c,w in ((.30,.008),(.325,.005),(.60,.008),(.625,.005),(.65,.005)):g=np.maximum(g,arm*smoothstep(w*1.2,w*.8,abs(ax-c)))
    g=np.maximum(g,arm*(abs(ax-.36)<.022)*(np.abs(((np.arctan2(P[:,2]+.07,P[:,1]-1.455)/TAU*10)%1)-.5)*2>.5+(ax-.36)/.044*.9)*1.)
    for c in (.68,.71):g=np.maximum(g,leg*smoothstep(.010,.007,abs(P[:,1]-c)))
    d=np.zeros(len(P))
    for i in range(9):
        t=i/8;c=np.array([.03+.13*t,1.435-.03*np.sin(t*3),.115-.05*t**2]);d=np.maximum(d,np.maximum(smoothstep(.0085,.0060,np.linalg.norm((P-c)/[1,1,3],axis=1)),smoothstep(.0085,.0060,np.linalg.norm((P-c*[-1,1,1])/[1,1,3],axis=1))))
    c=np.array([.10,1.33,.12]);q=(P-c)[:,:2];rr=np.hypot(*q.T);an=np.arctan2(q[:,1],q[:,0]);a=(rr<.062)*(P[:,2]>.0)*smoothstep(.34,.24,abs(((rr/.021-an/TAU)%1)-.5)*1.);sh=(arm)&(ax<.35);u=(ax-.20)/.03;v=(np.arctan2(P[:,2]+.07,P[:,1]-1.455))/TAU*8;a=np.maximum(a,sh*smoothstep(.36,.26,abs(((u+abs((v%1)*2-1)*1.2)%1)-.5)))
    a=np.maximum(a,stroke(P,[(.10,1.24,.12),(.06,1.16,.13),(.02,1.10,.13)],.0024,.001));a=np.maximum(a,stroke(P,[(-.30,1.49,-.05),(-.36,1.48,-.035),(-.42,1.485,-.04)],.0024,.001));return np.stack([r,g,d,a],1)
def maps(out,base,O):
    import cv2
    for name,mt,fn,size in (("body",0,paint_body,2048),("head",1,paint_head,2048)):
        k=base.M==mt;m=Mesh(base.P,base.F[k],base.UV[k],base.M[k],base.W);X=unfold(m,size,O);ok=np.isfinite(X[...,0]);img=np.zeros((size,size,4),np.float32);img[ok]=fn(X[ok])
        # colour runs a little past the islands so that mipmaps stay clean
        full=ok.astype(np.uint8)
        for _ in range(6):
            g=cv2.dilate(img,np.ones((3,3)));n=cv2.dilate(full,np.ones((3,3),np.uint8));new=(n>0)&(full==0);img[new]=g[new];full=n
        im=(np.clip(img,0,1)*255).astype(np.uint8);im=cv2.resize(im,(1024,1024),interpolation=cv2.INTER_AREA);cv2.imwrite(f"{out}/folk_{name}_paint.png",im[...,[2,1,0,3]]);print("paint",name,round(float(ok.mean()),3))
if __name__=="__main__":
    out=sys.argv[1];os.makedirs(out,exist_ok=True);made={}
    for kind in [a for a in sys.argv[2:] if a in shapes.SPECS] or list(shapes.SPECS):
        sex="female" if kind.endswith("woman") else "male"
        if sex not in made:human=Human(sex);raw=human.body();made[sex]=(human,raw,raw.refine(raw.M==0))   # the body is smoothed once more, the head is dense enough
        human,raw,base=made[sex]
        if "--maps" in sys.argv and sex=="male":maps(out,raw,raw.P);sys.argv.remove("--maps")
        build(kind,out,human,base)
