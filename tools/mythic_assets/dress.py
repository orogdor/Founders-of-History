"""python3 tools/mythic_assets/dress.py <out dir> <kind> [piece ...]: human cuts and the peoples' own ones, fitted to their bodies.
A piece is measured from the human figure's skin and set down at the same measure from the other people's skin."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from folk import *;import shapes
ATTIRE=os.path.join(ROOT,"assets","heritage","attire")
WEAR={
 "orc":"loincloth leggings hidebelt furvest hidearmour bracers furboots boots kilt trousers scale lamellar mailshirt greaves armring sash moccasin hat_band hat_negau hair_tail hair_halfplaits hair_plaits hair_suebian hair_matted beard_plait beard_chin",
 "orcwoman":"hideskirt leggings trousers buckskin blouse skirt kirtle apron shawl furcape hidebelt belt sash bracers armring torc beads furboots boots moccasin hat_band hair_plaits hair_halfplaits hair_longbraid hair_matted hair_tail hair_loose",
 "goblin":"tunic_short furvest apron sash belt wraps moccasin hat_hood hat_coif hat_kettle hat_felt hidearmour mailshirt gambeson buckskin",
 "troll":"loincloth furcape hidebelt bracers hair_matted",
}
# close-cut pieces of the smaller figure: they lie on the skin here, never in it
EASE={"orcwoman":{"blouse":.018,"kirtle":.015}}
SLIM={"orcwoman":{"skirt":(.26,.98,.45),"kirtle":(.24,.98,.45),"apron":(.20,1.0,.55),"hidedress":(.10,.90,.5)}}
class Fit:
    def __init__(s,kind,human=None):
        s.human=human or Human("female" if kind.endswith("woman") else "male");raw=s.human.body();b=raw.refine(raw.M==0);s.O=b.P.copy();s.W=b.W;s.carry=shapes.Carry(s.human,kind);s.Q=s.carry(shapes.sculpt(kind,s.human,b.P,b.normals())[0],b.W);s.kind=kind;s.slack=.0125 if s.human.sex=="female" else .0075;s.lift=0.;s.afloat=False
        # stretch of the frame round every point of the skin
        L=np.einsum("bij,bj->bij",s.carry.R,s.carry.S);s.L=np.einsum("nb,bij->nij",b.W,L);f=b.F;s.tree=cKDTree(s.O);s.size=float(np.sqrt(np.median(area(s.Q,f)/np.maximum(area(s.O,f),1e-12))));s.N=b.normals();s.No=raw_normals(raw);s.thick=shapes.SPECS[kind]["size"]*1.10
    def __call__(s,v,n,W,k=14):
        d,i=s.tree.query(v,k=k);h=.012+.55*d[:,:1];w=np.exp(-((d*d-d[:,:1]**2)/(h*h)));w*=.02+np.einsum("nb,nkb->nk",W,s.W[i]);w/=w.sum(1,keepdims=True);A=np.einsum("nk,nkij->nij",w,s.L[i]);off=v[:,None]-s.O[i];out=np.einsum("nk,nki->ni",w,s.Q[i]+np.einsum("nkij,nkj->nki",s.L[i],off))
        # cloth keeps its own thickness and slack: broad limbs do not push it away from the skin
        Ni=np.einsum("nk,nki->ni",w,s.N[i]);Ni/=np.maximum(np.linalg.norm(Ni,axis=1,keepdims=True),1e-9);h0=np.einsum("nk,nk->n",w,np.einsum("nki,nki->nk",off,s.No[i]));base=np.einsum("nk,nki->ni",w,s.Q[i]);h0=np.where((h0>-.035)&(h0<.005),.005,h0) if s.afloat else h0;h1=((out-base)*Ni).sum(1);near=1-smoothstep(.05,.13,np.abs(h0));out=out+Ni*((h0*s.thick+s.slack*s.thick*(h0>.001)-h1)*near*(h0>-.004)+s.lift*s.thick*smoothstep(1.735+s.human.rise,1.79+s.human.rise,v[:,1]))[:,None];m=np.einsum("nij,nj->ni",np.linalg.inv(A).transpose(0,2,1),n);return out,m/np.maximum(np.linalg.norm(m,axis=1,keepdims=True),1e-9)
def raw_normals(raw):return raw.refine(raw.M==0).normals()
def area(P,F):return np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1)/2
def read_piece(name,human,sex="male"):
    """One cut of the human wardrobe as arrays."""
    g=Glb(f"{ATTIRE}/{name}.glb");j=g.j;k=j["skins"][0];order=[human.id[j["nodes"][x]["name"]] for x in k["joints"]];p=j["meshes"][0]["primitives"][0];a=p["attributes"];ji=g.get(a["JOINTS_0"]).astype(int);w=g.get(a["WEIGHTS_0"]).astype(float);w/=np.maximum(w.sum(1,keepdims=True),1e-9);v=g.get(a["POSITION"]).astype(float);W=np.zeros((len(v),len(human.names)));np.add.at(W,(np.arange(len(v))[:,None],np.array(order)[ji]),w)
    return dict(v=v,n=g.get(a["NORMAL"]).astype(float),uv=g.get(a["TEXCOORD_0"]).astype(float),uv2=g.get(a["TEXCOORD_1"]).astype(float),col=g.get(a["COLOR_0"]).astype(float)/255,W=W,f=g.get(p["indices"]).reshape(-1,3).astype(int))
def fitted(fit,m):
    # hair rises off the crown, which on a smaller head would come through
    hair=str(m.get("name","")).startswith("hair_");fit.lift=.010 if hair else 0.;fit.afloat=m.get("name") in EASE.get(fit.kind,{});fit.slack=EASE.get(fit.kind,{}).get(m.get("name"),.0125 if fit.human.sex=="female" else .0075)
    v,n=fit(m["v"],m["n"],m["W"]);slim=SLIM.get(fit.kind,{}).get(m.get("name"))
    if hair:
        # the whorl stays round
        top=m["v"][:,1]>m["v"][:,1].max()-.010
        if top.sum()>8:v[top,1]=np.minimum(v[top,1],np.percentile(v[top,1],88)+.001*fit.thick)
    if slim:
        # wide skirts hang closer to a broad figure
        k=smoothstep(slim[1],slim[2],m["v"][:,1])*slim[0];zc=-.02*fit.thick;v[:,0]*=1-k;v[:,2]=zc+(v[:,2]-zc)*(1-k)
    k=float(np.clip(np.sqrt(area(v,m["f"]).sum()/max(area(m["v"],m["f"]).sum(),1e-9)),.4,4));return dict(v=v,n=n,uv=m["uv"]*k,uv2=np.stack([m["uv2"][:,0]*k,m["uv2"][:,1]],1),col=m["col"],W=m["W"],f=m["f"])
def under(fit,m):
    """Points of the skin that this piece covers completely: the whole neighbourhood meets cloth on the way out."""
    from loft import cast
    solid=np.isin(np.round(m["col"][:,2]*8).astype(int),[0,1,2,3]);f=m["f"][solid[m["f"]].all(1)]
    if len(f)<20:return np.zeros(0,int)
    r=cast(fit.O-fit.N*.012,fit.N,m["v"],f,.16,True);hit=r>0;return hit
def save_piece(path,fit,m,name):
    h=fit.human;write(path,[(name,m,0)],h.names,fit.carry.at,h.parent,materials=[{"name":"Cloth"}])
def main(out,kind,only):
    os.makedirs(out,exist_ok=True);fit=Fit(kind);total=0
    sys.path.insert(0,os.path.join(ROOT,"tools","heritage","attire"));import cuts_folk
    own=cuts_folk.LIST.get(kind,{});shape=None;cover={};sex=fit.human.sex
    for name in only or WEAR[kind].split()+list(own):
        try:
          if name in own:
            shape=shape or cuts_folk.Shape(sex);near,lite=cuts_folk.make(shape,name,own[name]);pieces={"":near,"_lite":lite}
          else:tail="" if name.startswith("beard_") else "_"+sex;pieces={"":read_piece(name+tail,fit.human),"_lite":read_piece(name+tail+"_lite",fit.human)}
        except Exception:
            import traceback;print("FAILED",name);traceback.print_exc(limit=-3);continue
        for tag,m in pieces.items():
            m["name"]=name;q=fitted(fit,m);p=f"{out}/{kind}_{name}{tag}.glb";save_piece(p,fit,q,name);total+=os.path.getsize(p)
        print(f"{kind}_{name}",len(pieces[""]["f"]),len(pieces["_lite"]["f"]),flush=True)
    print(kind,"size x%.2f"%fit.size,total//1024,"KB")
if __name__=="__main__":main(sys.argv[1],sys.argv[2],sys.argv[3:])
