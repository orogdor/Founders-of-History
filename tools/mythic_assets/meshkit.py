"""Triangle-mesh helpers for the bodies of the other peoples (NumPy, SciPy)."""
import numpy as np
from scipy.spatial import cKDTree
import scipy.sparse as sp
def weld(P,tol=2e-5):
    """Index of the merged point for each vertex."""
    q=np.round(P/tol).astype(np.int64);_,first,inv=np.unique(q,axis=0,return_index=True,return_inverse=True);return first,inv.ravel()
class Mesh:
    """Points shared across texture seams: P positions, F faces, UV per corner, M material per face, W weights (points x joints), extra per-point channels."""
    def __init__(m,P,F,UV,M,W,**ch):m.P=np.asarray(P,float);m.F=np.asarray(F,int);m.UV=np.asarray(UV,float);m.M=np.asarray(M,int);m.W=np.asarray(W,float);m.ch={k:np.asarray(v,float) for k,v in ch.items()}
    def copy(m):return Mesh(m.P.copy(),m.F.copy(),m.UV.copy(),m.M.copy(),m.W.copy(),**{k:v.copy() for k,v in m.ch.items()})
    def normals(m,P=None):
        P=m.P if P is None else P;a,b,c=(P[m.F[:,k]] for k in range(3));n=np.cross(b-a,c-a);out=np.zeros_like(P)
        for k in range(3):
            u=P[m.F[:,(k+1)%3]]-P[m.F[:,k]];v=P[m.F[:,(k+2)%3]]-P[m.F[:,k]];ang=np.arccos(np.clip((u*v).sum(1)/np.maximum(np.linalg.norm(u,axis=1)*np.linalg.norm(v,axis=1),1e-12),-1,1));np.add.at(out,m.F[:,k],n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-12)*ang[:,None])
        return out/np.maximum(np.linalg.norm(out,axis=1,keepdims=True),1e-12)
    def edges(m):
        e=np.sort(np.concatenate([m.F[:,[0,1]],m.F[:,[1,2]],m.F[:,[2,0]]]),1);u,inv,cnt=np.unique(e,axis=0,return_inverse=True,return_counts=True);return u,inv.ravel().reshape(3,-1).T,cnt
    def adjacency(m):
        u,_,_=m.edges();n=len(m.P);A=sp.coo_matrix((np.ones(len(u)*2),(np.r_[u[:,0],u[:,1]],np.r_[u[:,1],u[:,0]])),(n,n)).tocsr();return A
    def smooth(m,X,times=1,k=.5,mask=None):
        A=m.adjacency();d=np.maximum(np.asarray(A.sum(1)).ravel(),1);D=sp.diags(1/d);S=D@A
        for _ in range(times):
            q=S@X;f=k if mask is None else (k*mask)[(...,)+(None,)*(X.ndim-1)];X=X*(1-f)+q*f
        return X
    def subdivide(m,sharp=None):
        """One Loop step; texture coordinates stay linear, seams stay closed."""
        u,fe,cnt=m.edges();n=len(m.P);ne=len(u);opp=np.zeros((ne,3));deg=np.zeros(ne)
        for k in range(3):np.add.at(opp,fe[:,k],m.P[m.F[:,(k+2)%3]]);np.add.at(deg,fe[:,k],1)
        mid=(m.P[u[:,0]]+m.P[u[:,1]])/2;inner=cnt==2;E=mid.copy();E[inner]=.375*(m.P[u[inner,0]]+m.P[u[inner,1]])+.125*opp[inner]
        A=m.adjacency();val=np.asarray(A.sum(1)).ravel();beta=np.where(val==3,3/16,3/(8*np.maximum(val,1)));Q=(1-val*beta)[:,None]*m.P+beta[:,None]*(A@m.P)
        rim=np.zeros(n,bool);be=u[~inner];rim[be.ravel()]=True
        if len(be):
            s=np.zeros((n,3));c=np.zeros(n);np.add.at(s,be[:,0],m.P[be[:,1]]);np.add.at(s,be[:,1],m.P[be[:,0]]);np.add.at(c,be.ravel(),1);ok=rim&(c==2);Q[ok]=.75*m.P[ok]+.125*s[ok];Q[rim&(c!=2)]=m.P[rim&(c!=2)]
        P=np.concatenate([Q,E]);lin=lambda X:np.concatenate([X,(X[u[:,0]]+X[u[:,1]])/2]);a,b,c=m.F.T;ab,bc,ca=(fe[:,k]+n for k in range(3))
        F=np.concatenate([np.stack([a,ab,ca],1),np.stack([ab,b,bc],1),np.stack([ca,bc,c],1),np.stack([ab,bc,ca],1)]);U=m.UV;uab,ubc,uca=(U[:,0]+U[:,1])/2,(U[:,1]+U[:,2])/2,(U[:,2]+U[:,0])/2
        UV=np.concatenate([np.stack([U[:,0],uab,uca],1),np.stack([uab,U[:,1],ubc],1),np.stack([uca,ubc,U[:,2]],1),np.stack([uab,ubc,uca],1)]);return Mesh(P,F,UV,np.tile(m.M,4),lin(m.W),**{k:lin(v) for k,v in m.ch.items()})
    def refine(m,mask):
        """Loop step for some faces only; their neighbours are cut to match."""
        u,fe,cnt=m.edges();n=len(m.P);hot=np.zeros(len(u),bool);hot[fe[mask].ravel()]=True;whole=m.subdivide();near=np.zeros(n,bool);near[m.F[~mask].ravel()]=True;new=np.full(len(u),-1);new[hot]=n+np.arange(hot.sum());P=np.concatenate([np.where(near[:,None],m.P,whole.P[:n]),whole.P[n:][hot]]);cold=hot&near[u].all(1);P[new[cold]]=(m.P[u[cold,0]]+m.P[u[cold,1]])/2;lin=lambda X:np.concatenate([X,((X[u[:,0]]+X[u[:,1]])/2)[hot]])
        k=np.tile(mask,4);F=[];wf=whole.F[k].copy();q=wf>=n;wf[q]=new[wf[q]-n];F=[wf];U=[whole.UV[k]];M=[whole.M[k]];ef=[];eu=[];em=[]
        for f,uv,e,mt in zip(m.F[~mask],m.UV[~mask],fe[~mask],m.M[~mask]):
            h=hot[e];c=h.sum()
            if c==0:ef.append(f);eu.append(uv);em.append(mt);continue
            # walk round the face, adding the new points
            ring=[];ru=[]
            for i in range(3):
                ring.append(f[i]);ru.append(uv[i])
                if h[i]:ring.append(new[e[i]]);ru.append((uv[i]+uv[(i+1)%3])/2)
            s=next(i for i in range(len(ring)) if ring[i]>=n);ring=ring[s:]+ring[:s];ru=ru[s:]+ru[:s]
            for i in range(1,len(ring)-1):ef.append([ring[0],ring[i],ring[i+1]]);eu.append([ru[0],ru[i],ru[i+1]]);em.append(mt)
        return Mesh(P,np.concatenate(F+[np.array(ef)]),np.concatenate(U+[np.array(eu)]),np.concatenate(M+[np.array(em)]),lin(m.W),**{a:lin(b) for a,b in m.ch.items()})
    def clip(m,at,way):
        """Keeps the side the vector points to; crossing faces are cut on the plane."""
        d=(m.P-np.asarray(at,float))@np.asarray(way,float);d[abs(d)<1e-7]=1e-7;keep=d>0;P=[m.P];W=[m.W];C={k:[v] for k,v in m.ch.items()};cache={};n=len(m.P);F=[];U=[];M=[];extra=[]
        def cut(i,j):
            k=(min(i,j),max(i,j))
            if k not in cache:cache[k]=n+len(extra);t=d[k[0]]/(d[k[0]]-d[k[1]]);extra.append((k[0],k[1],t))
            return cache[k]
        for f,uv,mt in zip(m.F,m.UV,m.M):
            s=keep[f];c=s.sum()
            if c==3:F.append(f);U.append(uv);M.append(mt);continue
            if c==0:continue
            r=int(np.argmax(s)) if c==1 else int(np.argmin(s));i,j,k=f[r],f[(r+1)%3],f[(r+2)%3];ui,uj,uk=uv[r],uv[(r+1)%3],uv[(r+2)%3];tj=d[i]/(d[i]-d[j]);tk=d[i]/(d[i]-d[k]);pj,pk=cut(i,j),cut(i,k);vj,vk=ui+(uj-ui)*tj,ui+(uk-ui)*tk
            if c==1:F.append([i,pj,pk]);U.append([ui,vj,vk]);M.append(mt)
            else:F+=[[pj,j,k],[pj,k,pk]];U+=[[vj,uj,uk],[vj,uk,vk]];M+=[mt,mt]
        e=np.array([(a,b) for a,b,_ in extra],int).reshape(-1,2);t=np.array([q for *_,q in extra])[:,None];mix=lambda X:np.concatenate([X,X[e[:,0]]*(1-t if X.ndim>1 else 1-t[:,0])+X[e[:,1]]*(t if X.ndim>1 else t[:,0])]);out=Mesh(mix(m.P),F,U,M,mix(m.W),**{k:mix(v) for k,v in m.ch.items()});return out.compact()
    def compact(m):
        used=np.unique(m.F);new=np.full(len(m.P),-1);new[used]=np.arange(len(used));return Mesh(m.P[used],new[m.F],m.UV,m.M,m.W[used],**{k:v[used] for k,v in m.ch.items()})
    def loops(m):
        """Open borders as ordered rings of points."""
        nx={}
        d=np.concatenate([m.F[:,[0,1]],m.F[:,[1,2]],m.F[:,[2,0]]]);s=set(map(tuple,d))
        for a,b in d:
            if (b,a) not in s:nx[b]=a
        out=[];left=set(nx)
        while left:
            a=left.pop();ring=[a];b=nx[a]
            while b!=a and b in left:left.discard(b);ring.append(b);b=nx[b]
            out.append(np.array(ring))
        return sorted(out,key=len,reverse=True)
def join(*ms):
    n=0;P=[];F=[];U=[];M=[];W=[];C={}
    keys=set(k for m in ms for k in m.ch)
    for m in ms:P.append(m.P);F.append(m.F+n);U.append(m.UV);M.append(m.M);W.append(m.W);n+=len(m.P);[C.setdefault(k,[]).append(m.ch.get(k,np.zeros(len(m.P)))) for k in keys]
    return Mesh(np.concatenate(P),np.concatenate(F),np.concatenate(U),np.concatenate(M),np.concatenate(W),**{k:np.concatenate(v) for k,v in C.items()})
def zipper(P,A,B):
    """Triangles between two rings that run the same way."""
    n,k=len(A),len(B);j0=int(np.argmin(np.linalg.norm(P[B]-P[A[0]],axis=1)));i=j=0;F=[]
    while i<n or j<k:
        a,b=A[i%n],B[(j0+j)%k];a2,b2=A[(i+1)%n],B[(j0+j+1)%k]
        if j>=k or (i<n and np.linalg.norm(P[a2]-P[b])<=np.linalg.norm(P[b2]-P[a])):F.append([a,a2,b]);i+=1
        else:F.append([a,b2,b]);j+=1
    return np.array(F)
def smoothstep(a,b,x):t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
