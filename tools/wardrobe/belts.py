"""Tailored leather accessories. Geometry lives in the same rest pose as the coat."""
from math import cos, sin, tau

import numpy as np


def make(item, sex, joint_names, coat=None):
    if item not in ("med_belt_pouch","mil_crossbelts"):
        return None
    vertices, faces = [], []
    skin_rows=[]

    def strip(rows, closed=False):
        first=len(vertices)
        for left,right in rows:
            vertices.extend([left,right])
        for i in range(len(rows) if closed else len(rows)-1):
            a=first+i*2
            b=first+((i+1)%len(rows))*2
            faces.extend([(a,b,b+1),(a,b+1,a+1)])

    height=1.062 if sex=="male" else 1.032
    width=.196 if sex=="male" else .19
    depth=.168
    if item=="med_belt_pouch":
        ring=[]
        for i in range(44):
            angle=tau*i/44
            x=width*sin(angle);z=-.018+depth*cos(angle)
            y=height+.012*cos(angle-.45)
            ring.append(((x,y-.017,z),(x,y+.017,z)))
        strip(ring,True)
        # A small gathered purse hangs from two straps at the hip.
        anchor=np.array([width*.83,height-.12,depth*.62-.015])
        profiles=[(-.058,.18),(-.052,.68),(-.029,1.),(.020,.97),(.049,.69),(.062,.48)]
        rings=[]
        for y,scale in profiles:
            row=[]
            for j in range(22):
                a=tau*j/22
                f=1.+.055*cos(7*a)*scale
                row.append(anchor+np.array([.066*sin(a)*scale*f,y,.044*cos(a)*scale*f]))
            rings.append(row)
        first=len(vertices)
        for ring in rings:vertices.extend(ring)
        for i in range(len(rings)-1):
            for j in range(22):
                a=first+i*22+j;b=first+i*22+(j+1)%22
                faces.extend([(a,b,b+22),(a,b+22,a+22)])
        for end,reverse in [(0,True),(-1,False)]:
            center=len(vertices);vertices.append(np.mean(rings[end],axis=0))
            base=first+(len(rings)-1 if end==-1 else 0)*22
            for j in range(22):
                a=base+j;b=base+(j+1)%22
                faces.append((center,b,a) if reverse else (center,a,b))
        for dx in [-.016,.016]:
            x=anchor[0]+dx;z=anchor[2]+.017
            strip([((x-.008,height+.010,z),(x+.008,height+.010,z)),
                   ((x-.008,height-.048,z+.012),(x+.008,height-.048,z+.012)),
                   ((x-.007,height-.063,z+.005),(x+.007,height-.063,z+.005))])
    else:
        pos,tri,bones,coat_weights=coat
        triangles=pos[tri]
        def surface_z(x,y,front):
            a,b,c=triangles[:,0],triangles[:,1],triangles[:,2]
            det=(b[:,1]-c[:,1])*(a[:,0]-c[:,0])+(c[:,0]-b[:,0])*(a[:,1]-c[:,1])
            ok=abs(det)>1e-8
            u=np.divide((b[:,1]-c[:,1])*(x-c[:,0])+(c[:,0]-b[:,0])*(y-c[:,1]),det,out=np.zeros_like(det),where=ok)
            v=np.divide((c[:,1]-a[:,1])*(x-c[:,0])+(a[:,0]-c[:,0])*(y-c[:,1]),det,out=np.zeros_like(det),where=ok)
            visible=ok&(u>=-.003)&(v>=-.003)&(u+v<=1.003)
            if not np.any(visible):
                near=np.argmin(((pos[:,:2]-np.array([x,y]))**2).sum(axis=1))
                skin_rows.append((bones[near],coat_weights[near]))
                return pos[near,2]+(.018 if front else -.018)
            z=u*a[:,2]+v*b[:,2]+(1-u-v)*c[:,2]
            at=np.flatnonzero(visible)
            face=at[np.argmax(z[at]) if front else np.argmin(z[at])]
            mix=np.array([u[face],v[face],1-u[face]-v[face]]).clip(0,1)
            summed=np.bincount(bones[tri[face]].ravel(),(coat_weights[tri[face]]*mix[:,None]).ravel(),minlength=len(joint_names))
            bound=np.argsort(summed)[-4:][::-1]
            skin_rows.append((bound,summed[bound]/summed[bound].sum()))
            return z[face]+(.014 if front else -.014)
        for sign in (-1,1):
            rows=[]
            for front in (True,False):
                steps=np.linspace(0,1,25)
                for t in (steps if front else steps[::-1]):
                    x=sign*(.164-.32*t);y=1.035+.49*t
                    edge=[]
                    for side in (-1,1):
                        tx=x+side*.019
                        edge.append((tx,y,surface_z(tx,y,front)+(.004 if sign>0 and front else 0)))
                    rows.append(edge)
            strip(rows,True)
    p=np.asarray(vertices)
    f=np.asarray(faces)
    normal=np.zeros_like(p)
    cross=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
    for i in range(3):np.add.at(normal,f[:,i],cross)
    normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1e-8)
    joints=np.zeros((len(p),4),dtype='u2')
    weights=np.zeros((len(p),4))
    # Smooth the straps over the animated waist and chest, attached at the
    # hips below and to the chest above. Both sides follow the same torso.
    spine=["pelvis","spine_01","spine_02","spine_03"]
    for i,bone in enumerate(spine):joints[:,i]=joint_names.index(bone)
    heights=np.array([.96,1.12,1.32,1.52])
    for column in range(4):weights[:,column]=np.interp(p[:,1],heights,np.eye(4)[column])
    if skin_rows:
        joints=np.array([row[0] for row in skin_rows],dtype="u2")
        weights=np.array([row[1] for row in skin_rows])
    return p,normal,joints,weights,f
