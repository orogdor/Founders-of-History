"""Animals as melted lofts: field, surface, thinning, skin weights and shading data."""
import ctypes, os, subprocess, tempfile
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__))
_so=os.path.join(tempfile.gettempdir(),"beast_sculpt.so")
if not os.path.exists(_so) or os.path.getmtime(_so)<os.path.getmtime(HERE+"/sculpt.c"):
    subprocess.check_call(["gcc","-O3","-march=native","-ffast-math","-fopenmp","-shared","-fPIC",HERE+"/sculpt.c","-o",_so,"-lm"])
_lib=ctypes.CDLL(_so)
RING=np.dtype([("c","f4",3),("s","f4",3),("u","f4",3),("t","f4",3),("w","f4"),("hu","f4"),("hd","f4"),("n","f4")])
PART=np.dtype([("first","i4"),("count","i4"),("melt","f4"),("cap0","f4"),("cap1","f4"),("sign","f4"),("lo","f4",3),("hi","f4",3)])

def smooth(points,count):
    """Centripetal-ish Catmull-Rom through rows of numbers (any columns), evenly by row."""
    p=np.asarray(points,float);m=len(p)
    if m==1:p=np.vstack([p,p]);m=2
    if m==2:return p[0]+(p[1]-p[0])*np.linspace(0,1,count)[:,None]
    d=np.maximum(1e-6,np.linalg.norm(np.diff(p[:,:3],axis=0),axis=1));x=np.concatenate([[0],np.cumsum(d)])
    # monotone cubic (no overshoot of radii)
    from scipy.interpolate import PchipInterpolator,CubicSpline
    at=np.linspace(0,x[-1],count)
    body=PchipInterpolator(x,p[:,3:],axis=0)(at)
    line=CubicSpline(x,p[:,:3],axis=0,bc_type="natural")(at)
    return np.hstack([line,body])

class Beast:
    def __init__(self,name):
        self.name=name;self.rings=[];self.parts=[];self.meta=[];self.bones={};self.order=[]
    def bone(self,name,parent,at,tip=None):
        self.bones[name]={"parent":parent,"at":np.array(at,float),"tip":None if tip is None else np.array(tip,float)};self.order.append(name)
    def loft(self,stations,bones,melt=.04,caps=(None,None),up=(0,1,0),tag="body",count=None,sign=1.,square=2.,mirror=False):
        """stations: rows x y z width up [down]; bones: [(place along 0..1, bone)] or one bone."""
        for side in ([1,-1] if mirror else [1]):
            rows=[]
            for s in stations:
                s=list(s)
                if len(s)==4:s=s+[s[3],s[3]]
                if len(s)==5:s=s+[s[4]]
                if len(s)==6:s=s+[square]
                rows.append([s[0]*side]+s[1:])
            n=count or max(6,min(30,len(rows)*5))
            d=smooth(rows,n)
            t=np.gradient(d[:,:3],axis=0);t/=np.maximum(1e-9,np.linalg.norm(t,axis=1))[:,None]
            if up=="axial":   # parts in the middle of the body: the side stays the side however the part bends
                s=np.tile([1.,0,0],(n,1));s-=t*t[:,:1];s/=np.linalg.norm(s,axis=1)[:,None];u=np.cross(t,s)
            else:
                u0=np.array(up,float);u0[0]*=side
                u=u0-t*(t@u0)[:,None];u/=np.maximum(1e-9,np.linalg.norm(u,axis=1))[:,None]
                s=np.cross(u,t)
            r=np.zeros(n,RING);r["c"]=d[:,:3];r["s"]=s;r["u"]=u;r["t"]=t
            r["w"]=np.maximum(.002,d[:,3]);r["hu"]=np.maximum(.002,d[:,4]);r["hd"]=np.maximum(.002,d[:,5]);r["n"]=d[:,6]
            cap=[c if c is not None else float(min(r["w"][k],(r["hu"][k]+r["hd"][k])/2)) for c,k in zip(caps,(0,-1))]
            q=np.zeros(1,PART)[0];q["first"]=sum(len(x) for x in self.rings);q["count"]=n;q["melt"]=melt;q["cap0"],q["cap1"]=cap;q["sign"]=sign
            pad=np.maximum(np.maximum(r["w"],r["hu"]),r["hd"]).max()+max(cap)
            big=np.maximum(np.maximum(r["w"],r["hu"]),r["hd"])[:,None]
            q["lo"]=(r["c"]-big).min(0)-max(cap)*.2;q["hi"]=(r["c"]+big).max(0)+max(cap)*.2
            self.rings.append(r);self.parts.append(q)
            fix=lambda b:b.replace("_l","_r") if side<0 and b.endswith("_l") else b
            table=[(0.,None),(1.,None)] if bones is None else [(0.,fix(bones)),(1.,fix(bones))] if isinstance(bones,str) else [(a,fix(b)) for a,b in bones]
            self.meta.append({"tag":tag,"bones":table,"sign":sign,"side":side if mirror else 0})
        return self
    def ball(self,at,size,bone,melt=.03,tag="body",sign=1.,mirror=False,up=(0,1,0)):
        x,y,z=at;w,h,l=size
        return self.loft([[x,y,z-l*.02,w,h],[x,y,z+l*.02,w,h]],bone,melt,(l*.98,l*.98),up,tag,2,sign,2.,mirror)
    def arrays(self):
        return np.array(self.parts,PART),np.concatenate(self.rings)
    def field(self,pts,band=.05):
        P,R=self.arrays();pts=np.ascontiguousarray(pts,np.float32);out=np.zeros(len(pts),np.float32)
        _lib.field(P.ctypes.data_as(ctypes.c_void_p),len(P),R.ctypes.data_as(ctypes.c_void_p),pts.ctypes.data_as(ctypes.c_void_p),ctypes.c_long(len(pts)),ctypes.c_float(band),out.ctypes.data_as(ctypes.c_void_p));return out
    def distances(self,pts):
        P,R=self.arrays();pts=np.ascontiguousarray(pts,np.float32);d=np.zeros((len(pts),len(P)),np.float32);a=np.zeros_like(d)
        _lib.parts(P.ctypes.data_as(ctypes.c_void_p),len(P),R.ctypes.data_as(ctypes.c_void_p),pts.ctypes.data_as(ctypes.c_void_p),ctypes.c_long(len(pts)),d.ctypes.data_as(ctypes.c_void_p),a.ctypes.data_as(ctypes.c_void_p));return d,a
    def surface(self,cell):
        from skimage.measure import marching_cubes
        P,_=self.arrays();keep=P[P["sign"]>0]
        lo=keep["lo"].min(0)-cell*4;hi=keep["hi"].max(0)+cell*4
        n=np.ceil((hi-lo)/cell).astype(int)+1
        ax=[lo[k]+np.arange(n[k])*cell for k in range(3)]
        g=np.stack(np.meshgrid(*ax,indexing="ij"),-1).reshape(-1,3)
        v=self.field(g,cell*3).reshape(n)
        verts,faces,_,_=marching_cubes(v,0.,spacing=(cell,)*3)
        verts=verts+lo
        # largest pieces only (no floating crumbs)
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        e=np.vstack([faces[:,[0,1]],faces[:,[1,2]]]);k,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(verts),)*2),directed=False)
        size=np.bincount(lab);ok=size[lab]>size.max()*.004
        remap=np.cumsum(ok)-1;faces=remap[faces[ok[faces].all(1)]];verts=verts[ok]
        if self.outward(verts,faces)<0:faces=faces[:,::-1]
        return verts.astype(np.float32),faces.astype(np.int64)
    @staticmethod
    def outward(v,f):
        a,b,c=v[f[:,0]],v[f[:,1]],v[f[:,2]];return float(np.einsum("ij,ij->i",a,np.cross(b,c)).sum())
    def normals(self,verts,h=.004):
        g=np.zeros_like(verts)
        for k in range(3):
            o=np.zeros(3,np.float32);o[k]=h
            g[:,k]=self.field(verts+o,.2)-self.field(verts-o,.2)
        return g/np.maximum(1e-9,np.linalg.norm(g,axis=1))[:,None]
    def settle(self,verts,steps=3):
        for _ in range(steps):
            n=self.normals(verts);d=self.field(verts,.2);verts=verts-n*np.clip(d,-.01,.01)[:,None]
        return verts.astype(np.float32)
    def occlusion(self,verts,normals):
        a=np.zeros(len(verts))
        for reach,w in ((.03,.35),(.08,.35),(.18,.3)):
            d=self.field(verts+normals*reach,.3);a+=w*np.clip(d/reach,0,1)
        return a
    def weights(self,verts,faces,soft=.045,rounds=6):
        d,a=self.distances(verts);names=self.order;index={n:i for i,n in enumerate(names)}
        keep=[k for k,m in enumerate(self.meta) if m["sign"]>0 and m["bones"][0][1] is not None]
        d=d[:,keep];a=a[:,keep]
        near=d.min(1,keepdims=True);w=np.exp(-np.clip(d-near,0,None)/soft*2.2)
        out=np.zeros((len(verts),len(names)))
        for j,k in enumerate(keep):
            t=self.meta[k]["bones"];x=a[:,j]
            for i in range(len(t)):
                lo=t[i-1][0] if i>0 else -1e9;hi=t[i+1][0] if i+1<len(t) else 1e9;c=t[i][0]
                left=np.ones(len(x)) if i==0 else np.clip((x-lo)/max(1e-6,c-lo),0,1)
                right=np.ones(len(x)) if i+1==len(t) else np.clip((hi-x)/max(1e-6,hi-c),0,1)
                f=np.minimum(left,right);f=f*f*(3-2*f)
                out[:,index[t[i][1]]]+=w[:,j]*f
        out/=out.sum(1,keepdims=True)
        from scipy.sparse import coo_matrix,diags
        e=np.vstack([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]);e=np.vstack([e,e[:,::-1]])
        A=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(verts),)*2).tocsr();A.data[:]=1
        D=diags(1/np.maximum(1,np.asarray(A.sum(1)).ravel()))
        for _ in range(rounds):out=.5*out+.5*(D@A@out)
        return out/out.sum(1,keepdims=True)

def thin(verts,faces,target):
    """Quadric thinning (Blender's decimate), which keeps the shape evenly."""
    if len(faces)<=target:return verts,faces
    import bpy
    me=bpy.data.meshes.new("t");me.vertices.add(len(verts));me.vertices.foreach_set("co",np.asarray(verts,np.float32).ravel())
    me.loops.add(len(faces)*3);me.loops.foreach_set("vertex_index",np.asarray(faces,np.int32).ravel())
    me.polygons.add(len(faces));me.polygons.foreach_set("loop_start",np.arange(0,len(faces)*3,3,dtype=np.int32));me.update(calc_edges=True)
    ob=bpy.data.objects.new("t",me);bpy.context.scene.collection.objects.link(ob)
    d=ob.modifiers.new("d","DECIMATE");d.ratio=target/len(faces);d.use_collapse_triangulate=True
    ev=ob.evaluated_get(bpy.context.evaluated_depsgraph_get());m=ev.to_mesh();m.calc_loop_triangles()
    v=np.zeros(len(m.vertices)*3,np.float32);m.vertices.foreach_get("co",v);f=np.zeros(len(m.loop_triangles)*3,np.int32);m.loop_triangles.foreach_get("vertices",f)
    ev.to_mesh_clear();bpy.data.objects.remove(ob);bpy.data.meshes.remove(me)
    return v.reshape(-1,3),f.reshape(-1,3).astype(np.int64)
