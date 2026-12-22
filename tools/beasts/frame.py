"""A four-legged animal from a short description: trunk, neck, head, legs, tail and their bones.
Metres, facing +z, left is +x. Rows of trunk, neck and head: y z half-width up down; legs: x y z half-width front back."""
import numpy as np
from sculpt import Beast,thin
COAT,HORN,EYE,SKIN,HAIR,WOOL=0,1,2,3,4,5

def quadruped(name,s):
    b=Beast(name)
    F,H=s["front"],s["hind"]
    J=lambda leg,i:leg["joints"][i]
    trunk,neck,head=s["trunk"],s["neck"],s["head"]
    hip=J(H,0);sh=J(F,0)
    tz=[r[1] for r in trunk]
    back=lambda z:np.interp(z,tz,[r[0]+.25*(r[3]-r[4]) for r in trunk])
    pz,cz=hip[2]*.92,sh[2]*.75
    b.bone("root",None,[0,0,0])
    b.bone("pelvis","root",[0,back(pz),pz])
    m=pz+(cz-pz)*.42
    b.bone("loin","pelvis",[0,back(m),m])
    b.bone("chest","loin",[0,back(pz+(cz-pz)*.78),pz+(cz-pz)*.78])
    n0,n1=neck[0],neck[len(neck)//2]
    b.bone("neck1","chest",[0,n0[0],n0[1]]);b.bone("neck2","neck1",[0,n1[0],n1[1]])
    hb=s.get("poll",[head[0][0],head[0][1]])
    b.bone("head","neck2",[0,hb[0],hb[1]],[0,head[-1][0],head[-1][1]])
    jaw=s.get("jaw")
    if jaw:b.bone("jaw","head",[0,jaw[0][0],jaw[0][1]],[0,jaw[-1][0],jaw[-1][1]])
    e=s["ear"]
    for side,x in (("l",1),("r",-1)):b.bone("ear_"+side,"head",[e["at"][0]*x,e["at"][1],e["at"][2]])
    t=s["tail"]["line"];q=len(t)
    for i in range(3):b.bone("tail%d"%(i+1),"pelvis" if i==0 else "tail%d"%i,t[min(q-1,int(round(i*(q-1)/3)))][:3])
    for leg,key,parent in ((F,"f","chest"),(H,"h","pelvis")):
        names=["scapula","upper","fore","cannon","foot"] if key=="f" else ["thigh","shin","cannon","foot"]
        for side,x in (("l",1),("r",-1)):
            p=parent
            for i,n in enumerate(names):
                j=leg["joints"][i];me="%s_%s_%s"%(key,n,side);b.bone(me,p,[j[0]*x,j[1],j[2]]);p=me
            j=leg["joints"][len(names)];b.bone("%s_toe_%s"%(key,side),p,[j[0]*x,j[1],j[2]])
    # flesh
    n=len(trunk);span=lambda z:(z-tz[0])/(tz[-1]-tz[0])
    k=s.get("melt",.06)
    # places along a loft are by row, so ask for the row that holds a given z
    place=lambda rows,z:float(np.interp(z,[r[1] for r in rows],np.linspace(0,1,len(rows))))
    dense=lambda rows:_along([[0]+list(r[:2]) for r in rows])
    zt,at=dense(trunk)
    at_z=lambda z:float(np.interp(z,zt,at))
    B=b.bones
    b.loft([[0]+list(r) for r in trunk],[(at_z(B["pelvis"]["at"][2]-.05),"pelvis"),(at_z((B["loin"]["at"][2]+B["chest"]["at"][2])/2),"loin"),(min(1,at_z(B["chest"]["at"][2]+.12)),"chest")],k,s.get("trunk_caps",(None,None)),square=s.get("square",2.2))
    if s.get("hump"):
        for h in s["hump"]:b.loft([[0]+list(r) for r in h["rows"]],h.get("bone","chest"),h.get("melt",.1))
    b.loft([[0]+list(r) for r in neck],[(0,"chest"),(.18,"neck1"),(.62,"neck2"),(1,"head")],s.get("neck_melt",k*1.2),up="axial",tag="neck")
    nose=min(head[-1][2],(head[-1][3]+head[-1][4])/2)
    b.loft([[0]+list(r) for r in head],"head",s.get("head_melt",.03),(None,nose*s.get("nose",.55)),up="axial",tag="head",square=s.get("head_square",2.3))
    if jaw:b.loft([[0]+list(r) for r in jaw],"jaw",s.get("jaw_melt",.018),up="axial",tag="jaw")
    for leg,key in ((F,"f"),(H,"h")):
        rows=leg["rows"];_,a=_along([r[:3] for r in rows]);y=[r[1] for r in rows]
        names=["scapula","upper","fore","cannon","foot"] if key=="f" else ["thigh","shin","cannon","foot"]
        table=[]
        js=leg["joints"]
        # nearest dense place to each joint; a bone rules between its joint and the next
        line,_c=_dense([r[:3] for r in rows]);w=np.linspace(0,1,len(line))
        where=[float(w[np.argmin(np.linalg.norm(line-np.array(j),axis=1))]) for j in js]
        where[0]=0.;blend=leg.get("blend",.035)
        for i,nm in enumerate(names):
            lo=where[i];hi=where[i+1] if i+1<len(names) else 1.
            bone="%s_%s_l"%(key,nm);g=min(blend,(hi-lo)*.45)
            if i==0:table.append((lo,bone))
            else:table.append((lo+g,bone))
            table.append((hi-g if i+1<len(names) else 1.,bone))
        b.loft(rows,table,leg.get("melt",k),leg.get("caps",(None,None)),up=(0,0,1),tag="leg_"+key,mirror=True)
    for m_ in s.get("muscles",[]):b.loft(m_["rows"],m_["bones"],m_.get("melt",.05),tag=m_.get("tag","body"),mirror=m_.get("mirror",True),sign=m_.get("sign",1.),up=m_.get("up",(0,1,0)))
    tail=s["tail"]
    b.loft(tail["line"],[(0,"pelvis"),(.12,"tail1"),(.5,"tail2"),(.9,"tail3")],tail.get("melt",.03),up=tail.get("up",(1,0,0)),tag="tail")
    ear(b,e)
    eye=s["eye"]
    b.ball(eye["at"],[eye["r"]*1.02,eye["r"]*1.35,eye["r"]*1.6],"head",eye.get("melt",.02),"brow",mirror=True)
    for c in s.get("cuts",[]):b.loft(c["rows"],None,c.get("melt",.01),tag="cut",sign=-1.,mirror=c.get("mirror",True),up=c.get("up",(0,1,0)))
    x,y,z=eye["at"];o=eye.get("out",[.6,.05,.2])
    d=np.array(o)/np.linalg.norm(o);c=np.array([x,y,z])+d*eye["r"]*eye.get("open",.62)
    b.loft([[c[0],c[1],c[2]-.0005,eye["r"]*.98,eye["r"]*.90],[c[0],c[1],c[2]+.0005,eye["r"]*.98,eye["r"]*.90]],None,eye["r"]*.35,(eye["r"]*1.12,eye["r"]*1.12),tag="cut",sign=-1.,mirror=True)
    s["_eye"]=c-d*eye["r"]*.12
    return b

def _dense(p):
    from sculpt import smooth
    d=smooth([list(q)+[1.] for q in p],240)[:,:3];return d,np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(d,axis=0),axis=1))])
def _along(p):
    d,_=_dense(p);return d[:,2],np.linspace(0,1,len(d))

def ear(b,e):
    """A cupped leaf: thin loft with its hollow turned to the front."""
    a=np.array(e["at"],float);d=np.array(e["dir"],float);d/=np.linalg.norm(d);L=e["len"];w=e["width"];th=e.get("thick",.011)
    bend=np.array(e.get("bend",[0,0,0]),float)
    shape=e.get("shape",[.45,.95,1.,.80,.34])
    rows=[]
    for i,f in enumerate(shape):
        u=i/(len(shape)-1);p=a+d*L*u+bend*u*u;rows.append([*p,w*f/2,th*(1.4-u*.8),th*(1.4-u*.8)])
    face=e.get("face",(0,0,1))
    b.loft(rows,"ear_l",e.get("melt",.012),(th,th*.5),up=face,tag="ear",mirror=True,count=14)
    rows=[]
    for i,f in enumerate(shape[:-1]):
        u=i/(len(shape)-1);p=a+d*L*(u*.98+.06)+bend*u*u+np.array(face)*th*1.5;rows.append([*p,w*f*.32,th*1.1,th*1.1])
    b.loft(rows,None,.004,(th,th*.5),up=face,tag="cut_ear",mirror=True,sign=-1.,count=12)

def paws(s,front,hind,w,l,h,claw=.010,toes=4):
    """Four toes and a pad at the end of each leg: x and z of the middle of the paw."""
    out=[]
    for (x,z),bone in ((front,"f_foot_l"),(hind,"h_foot_l")):
        out.append(dict(rows=[[x,h*.62,z-l*.30,w*.42,h*.60,h*.60],[x,h*.60,z+l*.10,w*.48,h*.58,h*.58]],bones=bone,melt=h*.55,tag="leg_"+bone[0]))
        for i in range(toes):
            u=(i-(toes-1)/2)/(toes/2);fz=z+l*(.40-.16*abs(u))
            out.append(dict(rows=[[x+u*w*.36,h*.62,z+l*.06,w*.145,h*.46,h*.48],[x+u*w*.45,h*.50,fz,w*.150,h*.44,h*.46]],bones=bone,melt=h*.16,tag="leg_"+bone[0]))
    s["muscles"]=s.get("muscles",[])+out;s["_paw"]=(front,hind,w,l,h,claw,toes);return s

def claws(m,b,s,near,colour=(.05,.04,.035)):
    from pieces import tube
    front,hind,w,l,h,c,toes=s["_paw"]
    if not near:return
    for (x,z),bone in ((front,"f_foot_"),(hind,"h_foot_")):
        for sd,q in (("l",1),("r",-1)):
            for i in range(toes):
                u=(i-(toes-1)/2)/(toes/2);fz=z+l*(.40-.16*abs(u))+h*.32
                tube(m,[[q*(x+u*w*.46),h*.62,fz,c*.30],[q*(x+u*w*.47),h*.52,fz+c*.55,c*.22],[q*(x+u*w*.48),h*.24,fz+c,c*.04]],colour,HORN,bone+sd,6,rings=5)
