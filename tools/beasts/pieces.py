"""Crisp or hairy pieces that are not melted into the body: hooves, claws, horns, eyes, manes."""
import numpy as np
from sculpt import Beast,thin,smooth
from frame import COAT,HORN,EYE,SKIN,HAIR,WOOL

class Mesh:
    def __init__(self):self.v=[];self.n=[];self.c=[];self.m=[];self.f=[];self.b=[];self.flow=[];self.ao=[];self.count=0
    def add(self,v,n,f,colour,material,bones,flow=None,ao=None,length=0.):
        """bones: list of (name, weights array or number)"""
        k=len(v);self.v.append(np.asarray(v,float));self.n.append(np.asarray(n,float));self.f.append(np.asarray(f)+self.count)
        self.c.append(np.broadcast_to(np.asarray(colour,float),(k,3)).copy());self.m.append(np.column_stack([np.full(k,float(material)),np.broadcast_to(length,(k,))]))
        self.b.append(bones);self.flow.append(np.broadcast_to(np.asarray([0,-1.,0] if flow is None else flow,float),(k,3)).copy())
        self.ao.append(np.ones(k) if ao is None else np.asarray(ao,float));self.count+=k

def solid(mesh,beast,cell,target,colour,material,bone):
    v,f=beast.surface(cell);v,f=thin(v,f,target);v=beast.settle(v,2);n=beast.normals(v,cell*.7)
    c=colour(v,n) if callable(colour) else colour
    mesh.add(v,n,f,c,material,[(bone,1.)],ao=np.clip(beast.occlusion(v,n)*.4+.6,0,1))

def tube(mesh,line,colour,material,bone,sides=10,ridges=0,rings=None,twist=0.,flat=1.):
    """Horn, tusk, antler, claw: rows x y z radius (radius 0 = point)."""
    d=smooth([[*r[:3],r[3],1.] for r in line],rings or max(6,len(line)*5));p=d[:,:3];r=np.maximum(d[:,3],.0004)
    t=np.gradient(p,axis=0);t/=np.linalg.norm(t,axis=1)[:,None]
    a=np.cross(t[0],[0.3,1,.2]);a/=np.linalg.norm(a);v=[];n=[];uu=[]
    for i in range(len(p)):
        a=a-t[i]*(a@t[i]);a/=np.linalg.norm(a);b=np.cross(t[i],a);u=i/(len(p)-1)
        rr=r[i]*(1+(.07*np.sin(u*ridges*2*np.pi) if ridges else 0))
        for k in range(sides):
            w=2*np.pi*k/sides+twist*u;dirn=a*np.cos(w)+b*np.sin(w)*flat;v.append(p[i]+dirn*rr);n.append(dirn);uu.append(u)
    f=[]
    for i in range(len(p)-1):
        for k in range(sides):
            q=i*sides+k;w=i*sides+(k+1)%sides;f+=[[q,w,q+sides],[w,w+sides,q+sides]]
    v=np.array(v);n=np.array(n);n/=np.linalg.norm(n,axis=1)[:,None];f=np.array(f)
    g=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
    if np.einsum("ij,ij->i",g,n[f[:,0]]).sum()<0:f=f[:,::-1]
    uu=np.array(uu);c=colour(uu) if callable(colour) else colour
    mesh.add(v,n,f,c,material,[(bone,1.)])

def eyeball(mesh,at,r,bone,iris,look=(1,0,.35),pupil="round",mirror=True):
    """Sphere whose colours give the eye: iris, pupil, dark rim. The shader adds the wet light."""
    R,S=13,18
    for x in ([1,-1] if mirror else [1]):
        z=np.array(look,float)*[x,1,1];z/=np.linalg.norm(z);u=np.cross([0,1,0],z);u/=np.linalg.norm(u);w=np.cross(z,u)
        v=[];c=[]
        for i in range(R):
            a=np.pi*(i/(R-1))**1.25*.62
            for k in range(S):
                q=2*np.pi*k/S;lx,ly=np.sin(a)*np.cos(q),np.sin(a)*np.sin(q)
                v.append(z*np.cos(a)+u*lx+w*ly)
                if pupil=="bar":inside=(lx/.52)**2+(ly/.20)**2
                elif pupil=="slit":inside=(lx/.14)**2+(ly/.42)**2
                else:inside=(lx*lx+ly*ly)/.30**2
                rad=np.hypot(lx,ly)
                col=np.array([.012,.010,.010]) if inside<1 else np.array(iris)*(1.1-.5*rad) if rad<.72 else np.array([.035,.022,.018])
                c.append(col)
        v=np.array(v);f=[]
        for i in range(R-1):
            for k in range(S):q=i*S+k;p=i*S+(k+1)%S;f+=[[q,p,q+S],[p,p+S,q+S]]
        f=np.array(f);g=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
        if np.einsum("ij,ij->i",g,v[f[:,0]]).sum()<0:f=f[:,::-1]
        o=np.array(at)*[x,1,1];mesh.add(o+v*r,v,f,np.array(c),EYE,[(bone,1.)])

def locks(mesh,roots,out,fall,length,width,colour,bones,seed=0,steps=5,curl=.0,spread=.25,stiff=.35,normal=None,taper=.75,lift=.02):
    """Hair in flat tapering locks. roots (n,3), out: first direction, fall: where it ends up hanging.
    bones: function(root index, place along 0..1) -> [(name, weight)...] is resolved per vertex by names list."""
    rng=np.random.default_rng(seed);n=len(roots)
    roots=np.asarray(roots,float);out=np.broadcast_to(np.asarray(out,float),(n,3));fall=np.broadcast_to(np.asarray(fall,float),(n,3))
    length=np.broadcast_to(np.asarray(length,float),(n,));width=np.broadcast_to(np.asarray(width,float),(n,))
    V=[];N=[];C=[];F=[];W=[];base=0;colour=np.broadcast_to(np.asarray(colour,float),(n,3))
    for i in range(n):
        o=out[i]+rng.normal(0,spread*.5,3);o/=np.linalg.norm(o);g=fall[i]+rng.normal(0,spread*.35,3);g/=np.linalg.norm(g)
        L=length[i]*rng.uniform(.8,1.12);p=roots[i].copy();face=np.asarray(normal[i] if normal is not None else o,float);phase=rng.uniform(0,6.28);tone=rng.uniform(.72,1.18)
        prev=None
        for j in range(steps+1):
            u=j/steps;d=o*(1-u)**(1/max(.05,stiff))+g*(1-(1-u)**(1/max(.05,stiff)));d/=np.linalg.norm(d)
            side=np.cross(d,face)
            if np.linalg.norm(side)<1e-3:side=np.cross(d,[1,0,.1])
            side/=np.linalg.norm(side);nn=np.cross(side,d);nn/=np.linalg.norm(nn)
            if nn@face<0:nn=-nn
            wave=side*curl*np.sin(phase+u*7)*L*.12
            half=width[i]*.5*(1-taper*u**1.6)*(1 if j<steps else .12)
            q=p+wave+nn*lift*np.sin(u*3.14)
            V+= [q-side*half,q+nn*half*.35,q+side*half];N+=[nn*.8-side*.6,nn,nn*.8+side*.6]
            C+=[colour[i]*tone*(.62+.5*u)]*3;W+=[(i,u)]*3
            p=p+d*L/steps
        for j in range(steps):
            q=base+j*3
            for k in (0,1):F+=[[q+k,q+k+1,q+k+3],[q+k+1,q+k+4,q+k+3]]
        base+=3*(steps+1)
    V=np.array(V);N=np.array(N);N/=np.linalg.norm(N,axis=1)[:,None]
    F=np.array(F);F=np.vstack([F,F[:,::-1]]) if False else F
    names,weights=bones(np.array([w[0] for w in W]),np.array([w[1] for w in W]))
    mesh.add(V,N,F,np.clip(np.array(C),0,1),HAIR,list(zip(names,weights)),ao=np.clip(.55+.45*np.array([w[1] for w in W]),0,1))
