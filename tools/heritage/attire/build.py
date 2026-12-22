"""python3 tools/heritage/attire/build.py <out dir> <male|female|both> [--quick] [names...]
Writes one skinned GLB per cut and the mask of body faces it covers."""
import sys,os,time,json,base64,traceback
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from loft import *
import cuts,armour
from drape import drape
# name -> (module, function, sexes, layer offset for the cloth solver or None)
BOTH="mf"
LIST={
 "shirt":(cuts.shirt,BOTH,.005),"buckskin":(cuts.buckskin,BOTH,.008),"furvest":(cuts.furvest,BOTH,None),"tunic_short":(cuts.tunic_short,BOTH,.008),"wrap":(cuts.wrap,"m",.009),"blouse":(cuts.blouse,"f",None),
 "tunic":(cuts.tunic,BOTH,.010),"peplos":(cuts.peplos,"f",.010),"cote":(cuts.cote,"m",.008),"robe":(cuts.robe,"m",.010),"kirtle":(cuts.kirtle,"f",.007),
 "trousers":(cuts.trousers,BOTH,.007),"hose":(cuts.hose,BOTH,None),"leggings":(cuts.leggings,BOTH,None),"loincloth":(cuts.loin,"m",None),"kilt":(cuts.kilt,"m",.008),"cordskirt":(cuts.cordskirt,"f",None),"hideskirt":(cuts.hideskirt,"f",.008),"skirt":(cuts.skirt,"f",.008),"wraps":(cuts.wraps,"m",None),
 "moccasin":(cuts.moccasin,BOTH,None),"furboots":(cuts.furboots,BOTH,None),"shoes":(cuts.shoes,BOTH,None),"boots":(cuts.boots,BOTH,None),
 "belt":(cuts.belt,BOTH,None),"hidebelt":(cuts.hidebelt,BOTH,None),"beltknife":(cuts.beltknife,BOTH,None),"sash":(cuts.sash,BOTH,None),
 "cloak":(cuts.cloak,BOTH,.026),"furcape":(cuts.furcape,BOTH,None),"mantle":(cuts.mantle,BOTH,.026),"surcoat":(cuts.surcoat,BOTH,.024),"shawl":(cuts.shawl,"f",None),"apron":(cuts.apron,BOTH,None),
}
LIST.update(armour.LIST)
def hide(s,m,skip=()):
    """Body faces under the garment: both the face normal and the way out must meet it, away from the edge."""
    b=s.b;ok=np.isin(np.round(m["col"][:,2]*8).astype(int),[0,1,2,3]) ;f=m["f"][ok[m["f"]].all(1)]
    f=f[m["uv2"][f][:,:,0].min(1)>.022]
    if not len(f):return np.zeros(0,int)
    c=b.v[b.f].mean(1);n=np.cross(b.v[b.f[:,1]]-b.v[b.f[:,0]],b.v[b.f[:,2]]-b.v[b.f[:,0]]);n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
    near=lambda o,d,l:hitnear(o,d,m["v"],f,l)
    deep=.030
    a=near(c-n*deep,n,.32)
    k=np.ones(len(c),bool)
    for q in range(3):p=b.v[b.f[:,q]]*.8+c*.2;k&=near(p-n*deep,n,.34)
    r=a&k
    if m["name"] in ("shoes","boots","moccasin","furboots"):
        top=m["v"][:,1].max()-.03;r|=(b.v[b.f][:,:,1]<min(top,.30)).all(1)
    return np.nonzero(r)[0]
def cover(s,pc):
    """Which part of lower layers this piece hides: hem, top, sleeve reach (rest pose metres)."""
    T=[p for p in pc.parts if p.get("kind")=="torso"];S=[p for p in pc.parts if p.get("kind")=="sleeve"];L=[p for p in pc.parts if p.get("kind") in ("leg","shoe")]
    c=[9.,0.,0.,0.]
    if T and not callable(getattr(T[0],"front",None)):
        P=T[0]["P"];r=T[0].get("roll",(0,0));lo=P[len(P)-1-r[1],:,1].max();hi=P[r[0],:,1].min();c[0]=round(float(lo)+.03,3);c[1]=round(float(hi)-.03,3)
        if S:c[2]=round(float(abs(S[0]["P"][...,0]).max())-.025,3)
    if L:c[3]=round(float(max(p["P"][0,:,1].max() for p in L))-.03,3)
    return c
def hitnear(o,d,v,f,lim):return cast(o,d,v,f,lim,True)>0
def make(s,name,quick=False):
    fn,_,off=LIST[name];pc=Piece(s,name);g=fn(s,pc);next(g)
    if off and not quick:drape(s,pc,offset=off)
    for _ in g:pass
    m=pc.mesh();m['lite']=pc.lighter().mesh();m['cover']=cover(s,pc) if name not in ('furvest','cloak','mantle','furcape','shawl') else [9.,0.,0.,0.];return m
if __name__=="__main__":
    out=sys.argv[1];sx=sys.argv[2];rest=[a for a in sys.argv[3:] if a!="--quick"];quick="--quick" in sys.argv
    for sex in (["male","female"] if sx=="both" else [sx]):
        s=Shape(sex)
        for name in rest or LIST:
            if sex[0] not in LIST[name][1]:continue
            t=time.time()
            try:
                m=make(s,name,quick);save(s.b,"%s/%s_%s.glb"%(out,name,sex),[m]);save(s.b,"%s/%s_%s_lite.glb"%(out,name,sex),[m['lite']])
                h=hide(s,m) if not quick and not name.startswith("hat_") else np.zeros(0,int)
                json.dump({"hide":base64.b64encode(np.round(s.b.v[s.b.f[h]].mean(1)*1000).astype("<i2").tobytes()).decode(),"cover":m["cover"],"tris":len(m["f"])},open("%s/%s_%s.json"%(out,name,sex),"w"));print("%5d lite "%len(m["lite"]["f"])+"%-12s %s %6d tris %4d hidden %.1fs"%(name,sex,len(m["f"]),len(h),time.time()-t),flush=True)
            except Exception:print("FAILED",name,sex);traceback.print_exc()
