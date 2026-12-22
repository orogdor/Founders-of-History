"""Lets loose cloth hang on the posed body with Blender's cloth solver, then
returns the points to the rest pose of the skeleton."""
import numpy as np,time
from rig import *
from loft import smooth
POSE={"upperarm_l":rot([0,0,1],-1.17),"upperarm_r":rot([0,0,1],1.17)}

def body_mesh(s,offset,M):
    b=s.b;v=b.v+b.n*offset;return b.skin(v,b.W,M),b.f

def drape(s,pc,frames=26,offset=.006,stiff=18.,bend=.6,mass=.32,extra=None,quality=6,free=1.0):
    """Simulates every part with a `pin` array (1 fixed, 0 free)."""
    import bpy
    b=s.b;M=b.mats(POSE);parts=[p for p in pc.parts if p.get("pin") is not None]
    if not parts:return
    bpy.ops.wm.read_factory_settings(use_empty=True);sc=bpy.context.scene;sc.frame_start=1;sc.frame_end=frames+2;sc.gravity=(0,0,-9.81)
    Z=lambda v:np.stack([v[:,0],-v[:,2],v[:,1]],1)
    Y=lambda v:np.stack([v[:,0],v[:,2],-v[:,1]],1)
    def add(nm,v,f):
        me=bpy.data.meshes.new(nm);me.from_pydata(Z(v).tolist(),[],f.tolist());me.update();o=bpy.data.objects.new(nm,me);sc.collection.objects.link(o);return o
    bv,bf=body_mesh(s,offset,M);col=add("body",bv,bf)
    if extra is not None:pass
    col.modifiers.new("c","COLLISION");col.collision.thickness_outer=.004;col.collision.thickness_inner=.05;col.collision.cloth_friction=12
    objs=[]
    for k,p in enumerate(parts):
        P=p["P"];R,C=P.shape[:2];closed=np.linalg.norm(P[:,0]-P[:,-1],axis=1).max()<1e-6;cc=C-1 if closed else C
        v=P[:,:cc].reshape(-1,3);W=b.weights(v,keep=p["keep"]) if p.get("W0") is None else p["W0"][:,:cc].reshape(-1,b.nj)
        i=np.arange(R-1)[:,None]*cc;j=np.arange(cc if closed else cc-1)[None];j1=(j+1)%cc
        q=np.stack([i+j,i+cc+j,i+cc+j1,i+j1],-1).reshape(-1,4)
        o=add("c%d"%k,b.skin(v,W,M),q);vg=o.vertex_groups.new(name="pin");pin=np.broadcast_to(p["pin"],(R,C))[:,:cc].ravel()
        for val in np.unique(np.round(pin,2)):
            if val>0:vg.add(np.nonzero(np.round(pin,2)==val)[0].tolist(),float(val),"REPLACE")
        m=o.modifiers.new("cl","CLOTH");c=m.settings;c.quality=quality;c.mass=mass;c.vertex_group_mass="pin";c.pin_stiffness=1.
        c.tension_stiffness=c.compression_stiffness=stiff;c.shear_stiffness=stiff*.35;c.bending_stiffness=bend;c.air_damping=2.
        c.tension_damping=c.compression_damping=c.shear_damping=5;c.bending_damping=.5
        m.collision_settings.collision_quality=3;m.collision_settings.distance_min=.004;m.collision_settings.use_self_collision=False
        m.point_cache.frame_end=frames+2;objs.append((o,p,W,cc,closed))
    for fr in range(1,frames+2):sc.frame_set(fr)
    dg=bpy.context.evaluated_depsgraph_get()
    for o,p,W,cc,closed in objs:
        e=o.evaluated_get(dg);a=np.empty(len(e.data.vertices)*3,np.float32);e.data.vertices.foreach_get("co",a);v=Y(a.reshape(-1,3).astype(float))
        v0=p["P"][:,:cc].reshape(-1,3)
        w=b.unskin(v,W,M);d=w-v0;l=np.linalg.norm(d,axis=1,keepdims=True);d*=np.minimum(1,.35/np.maximum(l,1e-9));Q=(v0+d).reshape(p["P"].shape[0],cc,3)
        if closed:Q=np.concatenate([Q,Q[:,:1]],1)
        p["P"]=Q;WW=W.reshape(Q.shape[0],cc,-1)
        p["W"]=(np.concatenate([WW,WW[:,:1]],1) if closed else WW).reshape(-1,b.nj)
