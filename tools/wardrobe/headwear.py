"""Generate open headwear in the animated HC head's own bind space.
Angle zero faces the brow; a coif hangs lower at the nape, leaving the face free.
"""
from math import sin,cos,pi
import numpy as np
COIFS={"med_headcloth","ren_coif","ind_headscarf","med_hood","stone_fur_hood","mil_mail_coif"}
CAPS={"mil_kettle_hat","mil_bronze_helmet","mil_spangenhelm","mil_combat_helmet","mil_morion",
      "mil_felt_hat","work_hard_hat","work_straw_hat","ren_flat_cap","ind_flat_cap","ind_bowler",
      "mil_kepi","mil_shako","mod_cap","iron_wool_cap","bronze_felt_cap"}
FULL={"mil_great_helm"}
def make(item,sex,head):
    if item not in COIFS|CAPS|FULL:return None
    crown=1.810 if sex=="male" else 1.767
    rx=.108 if sex=="male" else .100
    rz=.133 if sex=="male" else .125
    cz=-.004 if sex=="male" else -.008
    base=crown-.100
    v=[];faces=[];N=40
    def shell(rings,closed=False,cut_slot=-1):
        start=len(v)
        for radius,height,warp in rings:
            for j in range(N):
                a=j*2*pi/N
                r,h,zshift=warp(a) if warp else (1,0,0)
                v.append([sin(a)*rx*radius*r,height+h,cz+cos(a)*rz*radius*r+zshift])
        for i in range(len(rings)-1):
            for j in range(N):
                angle=(j+.5)*2*pi/N
                if i==cut_slot and cos(angle)>.64 and abs(sin(angle))>.075:continue
                k=start+i*N+j;l=start+i*N+(j+1)%N
                faces.extend([(k,l,k+N),(l,l+N,k+N)])
        if closed:
            first=start+(len(rings)-1)*N
            cap=len(v);v.append(np.mean(v[first:first+N],axis=0))
            for j in range(N):faces.append((first+j,first+(j+1)%N,cap))
    def nape(a):return (1.,-.033*(1.-cos(a)),0.)
    def braid(a):return (1.+.025*cos(a*12),.050*cos(a)-.060*(1.-cos(a))-.018*sin(a)**2,0.)
    if item in COIFS:
        shell([(1.07,base-.002,braid),(1.04,base+.047,nape),(.95,base+.070,None),(.69,crown+.000,None),(.28,crown+.012,None)],True)
    elif item in FULL:
        shell([(1.12,crown-.218,lambda a:(1.,-.015*cos(a),0.)),
               (1.16,crown-.119,None),(1.17,crown-.114,None),(1.17,crown-.095,None),
               (1.16,crown-.089,None),(1.09,crown+.010,None),(.91,crown+.042,None)],True,2)
    elif item in ["mil_shako","mil_kepi"]:
        tall=item=="mil_shako";top=crown+(.12 if tall else .026)
        shell([(1.06,base+.012,None),(1.11 if tall else .96,top-.009,None),(1.08 if tall else .94,top,None)],True)
    else:
        high={"mil_morion":.087,"mil_spangenhelm":.058,"mil_bronze_helmet":.047,"ind_bowler":.038}.get(item,.018)
        flat=item in ["ind_flat_cap","ren_flat_cap","mod_cap"]
        shell([(1.04,base,None),(1.14 if flat else 1.05,base+.019,None),
               (1.15 if flat else .96,base+.048,None),(.89,crown-.023,None),
               (.53,crown+.001,None),(.10,crown+high,None)],True)
    brim={"mil_kettle_hat":1.48,"mil_morion":1.26,"work_straw_hat":1.80,"mil_felt_hat":1.5,
          "ind_bowler":1.24,"work_hard_hat":1.18}
    if item in brim:
        r=brim[item]
        def bend(a):return (1.,.04*sin(a)**2 if item=="mil_morion" else -.018,0.)
        shell([(1.,base+.012,None),(r,base+.010,bend),(r,base+.004,bend),(1.,base+.003,None)])
    if item in ["ind_flat_cap","mod_cap","mil_kepi","mil_shako","work_hard_hat"]:
        def peak(a):return (1.+.42*max(0.,cos(a))**4, -.014*max(0.,cos(a))**3,0.)
        shell([(1.,base+.017,None),(1.04,base+.01,peak),(1.04,base+.004,peak)])
    if item not in COIFS:
        shell([(1.063,base+.004,None),(1.072,base+.012,None),(1.06,base+.019,None)])
    points=np.array(v);tri=np.array(faces)
    normal=np.zeros_like(points)
    cross=np.cross(points[tri[:,1]]-points[tri[:,0]],points[tri[:,2]]-points[tri[:,0]])
    for i in range(3):np.add.at(normal,tri[:,i],cross)
    normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-8)
    joints=np.zeros((len(v),4),dtype='u2');joints[:,0]=head
    weights=np.zeros((len(v),4));weights[:,0]=1.
    return points,normal,joints,weights,tri
