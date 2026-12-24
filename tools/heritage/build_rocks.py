"""Broken rock for deposits, mines and quarries.

Builds loose stones and crags of jointed rock, lets the stones fall into heaps of three
sizes, and writes them for the game. Needs the bpy module (Blender 5):
    python3 tools/heritage/build_rocks.py            (writes assets/heritage/rock)
"""
import bpy,bmesh,json,math,os,sys
import numpy as np
from mathutils import Vector,Matrix,Euler,noise

ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','heritage','rock')
OUT=sys.argv[1] if len(sys.argv)>1 else ROOT
os.makedirs(OUT,exist_ok=True)

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def cut(bm,co,no):
    """Splits a convex body by a plane and keeps the side the plane faces away from."""
    g=bm.verts[:]+bm.edges[:]+bm.faces[:]
    r=bmesh.ops.bisect_plane(bm,geom=g,plane_co=co,plane_no=no,clear_outer=True,clear_inner=False)
    edges=[e for e in r['geom_cut'] if isinstance(e,bmesh.types.BMEdge)]
    if edges:bmesh.ops.holes_fill(bm,edges=edges,sides=0)

def roughen(bm,seed,amount,scale,passes=2,wide=.045,skip_low=None):
    """Knocks off the edges and breaks the faces the way frost and hammers do."""
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
    sharp=[e for e in bm.edges if len(e.link_faces)==2 and e.calc_face_angle(0)>.32]
    if sharp:bmesh.ops.bevel(bm,geom=sharp,offset=wide,segments=2,profile=.62,affect='EDGES',clamp_overlap=True)
    size=max((v.co.length for v in bm.verts),default=1.)
    for _ in range(passes):
        long=[e for e in bm.edges if e.calc_length()>size*.17]
        if not long:break
        bmesh.ops.subdivide_edges(bm,edges=long,cuts=1,use_grid_fill=True)
        bmesh.ops.triangulate(bm,faces=bm.faces[:])
    bm.normal_update()
    off=Vector((seed*3.17,seed*1.31,seed*7.77))
    moves=[]
    for v in bm.verts:
        p=v.co*scale+off
        # Flat scars with steps between them, and a little grain.
        cell=noise.cell(p*1.5+Vector((noise.noise(p),noise.noise(p*1.3+off),0))*.6)
        rough=noise.fractal(p*2.6,1.,2.1,4)
        moves.append(v.normal*(amount*((cell-.5)*.75+rough*.55)))
    for v,m in zip(bm.verts,moves):v.co+=m

def stone(seed,flat=1.):
    rng=np.random.default_rng(seed)
    bm=bmesh.new()
    bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1.)
    axis=Vector((rng.uniform(.82,1.12),rng.uniform(.66,.92),rng.uniform(.52,.78)*flat))
    for v in bm.verts:v.co=Vector((v.co.x*axis.x,v.co.y*axis.y,v.co.z*axis.z))
    for _ in range(int(rng.integers(9,14))):
        n=Vector(rng.normal(size=3));n.normalize()
        support=max(v.co.dot(n) for v in bm.verts)
        cut(bm,n*support*rng.uniform(.60,.86),n)
    roughen(bm,seed,.045,1.,2,.05)
    return bm

def squared(seed):
    """A block split from its bed: nearly square, with one rough face."""
    rng=np.random.default_rng(seed);bm=bmesh.new();bmesh.ops.create_cube(bm,size=1.)
    for v in bm.verts:v.co=Vector((v.co.x*1.5,v.co.y*.95,v.co.z*.85))
    for _ in range(2):
        n=Vector(rng.normal(size=3));n.normalize()
        cut(bm,n*max(v.co.dot(n) for v in bm.verts)*rng.uniform(.86,.95),n)
    roughen(bm,seed,.022,1.,2,.03)
    return bm

def slab(rng,size):
    """One mass of rock: a squarish body that has lost its corners along flat breaks."""
    bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1.)
    for v in bm.verts:
        p=v.co;k=(abs(p.x)**5+abs(p.y)**5+abs(p.z)**5)**-.2
        v.co=Vector((p.x*k*size[0],p.y*k*size[1],p.z*k*size[2]))
    for _ in range(int(rng.integers(8,13))):
        n=Vector((rng.normal(),rng.normal(),rng.normal()*.75+.15));n.normalize()
        cut(bm,n*max(v.co.dot(n) for v in bm.verts)*rng.uniform(.62,.90),n)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    return bm

def crag(seed,wide,deep,high,front,tiers):
    """Rock breaking out of the ground: masses side by side, each tier set back behind the
    one below, all leaning the same way."""
    rng=np.random.default_rng(seed);whole=bmesh.new()
    lean=Euler((rng.uniform(-.16,-.04),rng.uniform(-.16,.16),0)).to_matrix()
    for tier in range(tiers):
        t=tier/max(1,tiers-1) if tiers>1 else 0.
        n=max(1,front-tier);w=wide*(1.-.30*t);top=high*(.46+.54*t)
        for i in range(n):
            u=(i+.5)/n-.5+rng.uniform(-.06,.06)
            peak=top*rng.uniform(.72,1.05)*(1.-.45*abs(u*2)**2*(1 if tier else .7))
            sx=w/n*rng.uniform(.62,.80);sy=deep*rng.uniform(.34,.46);sz=(peak+1.5)*.5
            bm=slab(rng,(sx,sy,sz))
            turn=Euler((rng.uniform(-.10,.10),rng.uniform(-.13,.13),rng.uniform(-.38,.38))).to_matrix()
            at=Vector((u*w,(-.16+.42*t)*deep+rng.uniform(-.1,.1)*deep,peak-sz))
            for v in bm.verts:v.co=lean@(turn@v.co)+at
            me=bpy.data.meshes.new('b');bm.to_mesh(me);whole.from_mesh(me);bpy.data.meshes.remove(me);bm.free()
    return whole

def fuse(bm,seed,voxel):
    """One skin around all blocks, worn along its joints and broken by frost."""
    me=bpy.data.meshes.new('fuse');bm.to_mesh(me);bm.free()
    o=bpy.data.objects.new('fuse',me);bpy.context.scene.collection.objects.link(o)
    m=o.modifiers.new('r','REMESH');m.mode='VOXEL';m.voxel_size=voxel
    m=o.modifiers.new('s','SMOOTH');m.factor=.5;m.iterations=2
    new=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o);bm=bmesh.new();bm.from_mesh(new);bm.normal_update()
    off=Vector((seed*1.7,seed*.9,seed*2.3));moves=[]
    for v in bm.verts:
        p=v.co+off
        warp=Vector((noise.noise(p*.8),noise.noise(p*.8+off),noise.noise(p*.8-off)))*.35
        scar=noise.cell((p+warp)*1.15)-.5;chip=noise.cell((p+warp)*3.1+off)-.5
        d,_=noise.voronoi((p+warp)*.75);joint=max(0.,1.-(d[1]-d[0])/.09)
        rough=noise.fractal(p*2.2,1.,2.1,5)
        moves.append(v.normal*(scar*.13+chip*.045+rough*.035-joint*.07))
    for v,m in zip(bm.verts,moves):v.co+=m
    return bm

def obj(bm,name,faces=None):
    me=bpy.data.meshes.new(name);bm.to_mesh(me);bm.free()
    o=bpy.data.objects.new(name,me);bpy.context.scene.collection.objects.link(o)
    if faces and len(me.polygons)>faces:
        o.modifiers.new('d','DECIMATE').ratio=faces/len(me.polygons)
        dg=bpy.context.evaluated_depsgraph_get()
        new=bpy.data.meshes.new_from_object(o.evaluated_get(dg));o.modifiers.clear();o.data=new
    return o

def arrays(o,smooth=.62):
    """Triangles with normals that are smooth within a scar and hard between scars.
    Colour: r = hollow or open (0..1), g = worn edge."""
    me=o.data;me.calc_loop_triangles()
    v=np.array([x.co for x in me.vertices],dtype=np.float32)
    t=np.array([x.vertices for x in me.loop_triangles],dtype=np.int64)
    fn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]);area=np.linalg.norm(fn,axis=1,keepdims=True);unit=fn/np.maximum(area,1e-9)
    around=[[] for _ in v]
    for i,tri in enumerate(t):
        for k in tri:around[k].append(i)
    n=np.zeros((len(t),3,3),np.float32);bend=np.zeros(len(v),np.float32)
    vn=np.zeros_like(v)
    for k,fs in enumerate(around):
        if fs:
            s=fn[fs].sum(0);vn[k]=s/max(np.linalg.norm(s),1e-9)
    nb=[set() for _ in v]
    for a,b,c in t:nb[a]|={b,c};nb[b]|={a,c};nb[c]|={a,b}
    for k in range(len(v)):
        if nb[k]:
            q=v[list(nb[k])]-v[k];l=np.linalg.norm(q,axis=1)
            bend[k]=np.mean((q@vn[k])/np.maximum(l,1e-6))   # >0 in a hollow, <0 on an edge
    for i,tri in enumerate(t):
        for j,k in enumerate(tri):
            near=[f for f in around[k] if unit[f]@unit[i]>smooth]
            s=fn[near].sum(0);n[i,j]=s/max(np.linalg.norm(s),1e-9)
    return v,t,n,bend

def ambient(v,t,vn_dirs=24,reach=1.6,ground=True):
    """Share of the sky each vertex sees past the rock itself."""
    from mathutils.bvhtree import BVHTree
    tree=BVHTree.FromPolygons([Vector(x) for x in v],[tuple(x) for x in t])
    rng=np.random.default_rng(4);d=rng.normal(size=(vn_dirs*2,3));d/=np.linalg.norm(d,axis=1,keepdims=True)
    fn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]);vn=np.zeros_like(v)
    for k in range(3):np.add.at(vn,t[:,k],fn)
    vn/=np.maximum(np.linalg.norm(vn,axis=1,keepdims=True),1e-9)
    out=np.ones(len(v),np.float32)
    for i in range(len(v)):
        up=d[(d@vn[i])>.12];hit=0
        p=Vector(v[i]+vn[i]*.02)
        for q in up:
            r=tree.ray_cast(p,Vector(q),reach)
            if r[0] is not None:hit+=1-r[3]/reach*.6
            elif ground and q[2]<0 and p.z+q[2]*reach<0:hit+=.35
        out[i]=1-hit/max(1,len(up))
    return out

def pack(o,ao=True,reach=1.6):
    v,t,n,bend=arrays(o)
    a=ambient(v,t,reach=reach) if ao else np.ones(len(v),np.float32)
    worn=np.clip(-bend*2.6-.15,0,1)
    # One vertex per corner, welded where position and normal agree. Godot: y up, x, -z.
    pos=v[t.reshape(-1)];nor=n.reshape(-1,3);col=np.stack([a[t.reshape(-1)],worn[t.reshape(-1)]],1)
    key=np.round(np.concatenate([pos*400,nor*24],1)).astype(np.int64)
    _,first,index=np.unique(key,axis=0,return_index=True,return_inverse=True)
    index=index.reshape(-1,3)[:,[0,2,1]] # Godot winds clockwise
    p=pos[first][:,[0,2,1]]*np.array([1,1,-1]);q=nor[first][:,[0,2,1]]*np.array([1,1,-1])
    return dict(p=np.round(p,3).reshape(-1).tolist(),n=np.round(q,2).reshape(-1).tolist(),c=np.round(col[first],2).reshape(-1).tolist(),i=index.reshape(-1).tolist())

def heap(seed,plan,shapes,ground=None,frames=150):
    """Drops stones over a spot and returns where they came to rest.
    plan: list of (count, smallest, largest, spread, first height); the first group lies still."""
    clear();sc=bpy.context.scene;rng=np.random.default_rng(seed)
    bpy.ops.rigidbody.world_add();sc.rigidbody_world.point_cache.frame_end=frames
    sc.rigidbody_world.substeps_per_frame=12;sc.rigidbody_world.solver_iterations=16
    def body(o,kind,shape='CONVEX_HULL'):
        bpy.context.view_layer.objects.active=o;bpy.ops.object.select_all(action='DESELECT');o.select_set(True)
        bpy.ops.rigidbody.object_add();o.rigid_body.type=kind;o.rigid_body.collision_shape=shape
        o.rigid_body.friction=.92;o.rigid_body.restitution=.02;o.rigid_body.linear_damping=.12;o.rigid_body.angular_damping=.35
        o.rigid_body.use_margin=True;o.rigid_body.collision_margin=.004
    bpy.ops.mesh.primitive_plane_add(size=80);body(bpy.context.object,'PASSIVE','BOX' if False else 'MESH')
    if ground:
        r,h=ground
        bm=bmesh.new();bmesh.ops.create_cone(bm,segments=28,radius1=r,radius2=r*.12,depth=h,cap_ends=True)
        for v in bm.verts:v.co.z+=h*.5-.02;f=1+.10*math.sin(3*math.atan2(v.co.y,v.co.x)+seed);v.co.x*=f;v.co.y*=f*.88
        o=obj(bm,'core');body(o,'PASSIVE','MESH')
    meshes=[]
    for s in shapes:
        me=bpy.data.meshes.new('s');me.from_pydata([tuple(x) for x in s],[],[]);bm=bmesh.new();bm.from_mesh(me);bmesh.ops.convex_hull(bm,input=bm.verts);bm.to_mesh(me);bm.free();meshes.append(me)
    items=[]
    for g,(count,small,large,spread,start) in enumerate(plan):
        for i in range(count):
            k=int(rng.integers(len(meshes)));size=small*(large/small)**(rng.random()**1.7)
            if g==0 and start<=0.:
                a=rng.uniform(0,2*math.pi);d=spread*math.sqrt(rng.random())
                at=(d*math.cos(a),d*math.sin(a)*.8,size*rng.uniform(.05,.28));turn=Euler((rng.uniform(-.25,.25),rng.uniform(-.25,.25),rng.uniform(0,6.28)))
            else:
                a=rng.uniform(0,2*math.pi);d=spread*rng.random()**.8
                at=(d*math.cos(a),d*math.sin(a)*.85,start+i*max(.10,size*.55));turn=Euler(tuple(rng.uniform(0,6.28,3)))
            o=bpy.data.objects.new('r',meshes[k]);sc.collection.objects.link(o);o.scale=(size,)*3;o.location=at;o.rotation_euler=turn
            body(o,'PASSIVE' if g==0 and start<=0. else 'ACTIVE');items.append((o,k,size))
    for f in range(1,frames+1):sc.frame_set(f)
    dg=bpy.context.evaluated_depsgraph_get();out=[]
    for o,k,size in items:
        m=o.evaluated_get(dg).matrix_world
        p=m.translation
        if p.z<-1 or p.xy.length>14:continue
        q=m.to_quaternion()
        # Godot axes: (x, z, -y)
        out.append([k,round(p.x,3),round(p.z,3),round(-p.y,3),round(q.x,4),round(q.z,4),round(-q.y,4),round(q.w,4),round(size,3)])
    return out

def tipped(seed,r,h,small,large):
    """Stones that cover a tipped heap, and those that rolled to its foot."""
    rng=np.random.default_rng(seed);out=[];mean=(small+large)*.5
    turn=0.;t=0.
    wob=lambda a:1+.10*math.sin(3*a+seed)+.05*math.sin(7*a+2*seed)
    n=int(1.9*r*math.hypot(r,h)*math.pi/(math.pi*(mean*.80)**2)*.62)
    for i in range(n):
        d=math.sqrt((i+.5)/n)*1.04;a=i*2.399963+rng.uniform(-.25,.25)
        size=small*(large/small)**(rng.random()**(1.5-.9*d))
        y=h*max(0.,1.05-math.sqrt(d*d+.012))
        q=Euler(tuple(rng.uniform(0,6.28,3))).to_quaternion();w=wob(a)
        out.append([int(rng.integers(9)),round(r*d*w*math.cos(a),3),round(y+size*.10,3),round(r*d*w*math.sin(a)*.9,3),round(q.x,4),round(q.y,4),round(q.z,4),round(q.w,4),round(size,3)])
    for i in range(int(10+r*9)):
        a=rng.uniform(0,6.28);d=r*(1.05+rng.exponential(.20));size=small*rng.uniform(.7,1.5);q=Euler(tuple(rng.uniform(0,6.28,3))).to_quaternion()
        out.append([int(rng.integers(9)),round(d*math.cos(a),3),round(size*.25,3),round(d*math.sin(a)*.9,3),round(q.x,4),round(q.y,4),round(q.z,4),round(q.w,4),round(size,3)])
    return out

# width, depth, height, masses in front, tiers
CRAGS=[(5.6,3.2,3.9,3,2),(7.0,3.0,2.9,4,2),(4.0,3.0,5.0,2,3),(4.4,2.6,2.2,2,2),(8.0,3.8,4.7,4,3)]

def main():
    clear();rocks=[];far=[];hulls=[]
    for i in range(9):
        o=obj(stone(100+i*7,1. if i<6 else .62),'stone%d'%i,460);rocks.append(pack(o))
        v=np.array([x.co for x in o.data.vertices]);hulls.append(v[::2].tolist())
        far.append(pack(obj(stone(100+i*7,1. if i<6 else .62),'f%d'%i,84),False))
        print('stone',i,len(rocks[-1]['i'])//3,len(far[-1]['i'])//3,flush=True)
    blocks=[pack(obj(squared(500+i),'block%d'%i,360)) for i in range(4)]
    crags=[];cfar=[]
    for i,(w,d,h,b,j) in enumerate(CRAGS):
        bm=fuse(crag(40+i*13,w,d,h,b,j),i+3,.085);copy=bm.copy()
        crags.append(pack(obj(bm,'crag%d'%i,2600),True,2.6));cfar.append(pack(obj(copy,'cf%d'%i,300),True,2.6))
        print('crag',i,len(crags[-1]['i'])//3,len(cfar[-1]['i'])//3,flush=True)
    json.dump(dict(blocks=blocks,stones=rocks,stones_far=far,crags=crags,crags_far=cfar),open(os.path.join(OUT,'rocks.json'),'w'),separators=(',',':'))
    heaps={}
    # A deposit: rock that stands in the ground, and what has broken from it.
    P={'deposit':[[(4,.55,.85,.75,0.),(10,.22,.42,1.0,1.2),(16,.10,.20,1.5,1.6)],
                  [(7,.80,1.35,1.7,0.),(18,.32,.68,1.7,2.0),(34,.13,.28,2.6,2.6)],
                  [(12,1.05,2.05,3.1,0.),(30,.45,1.00,2.7,3.2),(60,.16,.38,4.3,4.0)]],
       }
    core={}
    for kind,plans in P.items():
        for size,plan in enumerate(plans):
            for variant in range(2):
                heaps['%s_%d_%d'%(kind,size,variant)]=heap(900+size*17+variant*5+len(kind),plan,hulls,core[kind][size] if kind in core else None,110+40*size)
                print(kind,size,variant,len(heaps['%s_%d_%d'%(kind,size,variant)]),flush=True)
    for size,(r,h,a,b) in enumerate([(1.05,.62,.12,.24),(1.9,1.10,.15,.34),(2.9,1.70,.18,.46)]):
        for variant in range(2):
            heaps['tip_%d_%d'%(size,variant)]=tipped(70+size*5+variant,r,h,a,b);print('tip',size,len(heaps['tip_%d_%d'%(size,variant)]))
    json.dump(heaps,open(os.path.join(OUT,'heaps.json'),'w'),separators=(',',':'))
main()
