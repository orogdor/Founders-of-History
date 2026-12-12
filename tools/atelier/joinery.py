"""Small modelling tools used by the Blender furniture workshop.

Dimensions are in metres in the editor's X, height, Z coordinates. The
Blender basis change is applied once per finished object. Front faces +Z.
"""
from contextlib import contextmanager
from math import cos, sin, tau, copysign
from random import Random

import bpy
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

from pigments import TILE, uv

X, Y, Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
I = Matrix.Identity(3)
SIDES = (-1, 1)
QUAD = ((0,1),(1,1),(1,0),(0,0))


def rot(axis, angle):
    return Matrix.Rotation(angle, 3, axis)


def yaw(a):
    return rot(Y, a)


def power(x, exponent):
    return copysign(abs(x) ** exponent, x)


class Work:
    reduced=False

    def __init__(self, name):
        self.name = name
        self.r = Random(name)
        self.points = []
        self.faces = []
        self.keys = {}
        self.origin = V((0,0,0))
        self.axes = I
        self.scale = 1.
        self.group = 0

    @contextmanager
    def at(self, point, axes=I, scale=1.):
        old = self.origin, self.axes, self.scale
        self.origin = self.origin + self.axes @ V(point) * self.scale
        self.axes = self.axes @ axes
        self.scale *= scale
        try:
            yield
        finally:
            self.origin, self.axes, self.scale = old

    def face(self, points, finish, coords=QUAD, tint=1., smooth=False, reverse=False):
        assert finish in TILE, finish
        assert len(points) == len(coords)
        keys = []
        corners = []
        for i,p in enumerate(points):
            pos = self.origin + (self.axes @ V(p)) * self.scale
            key = (self.group, *[round(t, 6) for t in pos])
            if key not in self.keys:
                self.keys[key] = len(self.points)
                self.points.append(pos)
            index = self.keys[key]
            if index not in keys:
                keys.append(index)
                corners.append(uv(finish, *coords[i]))
        if len(keys) >= 3:
            if reverse:
                keys.reverse()
                corners.reverse()
            self.faces.append((keys, corners, tint, smooth))

    def plank(self, c, size, wood='oak', bevel=.009, axes=I, *, panel=None, top=None,
              end=False, tint=1., grain=None):
        """A board with a broad face, darker returns and a picked-out arris."""
        self.group += 1
        half = V(size)*.5
        b = min(bevel, min(half)*.76)
        inner = half - V((b,b,b))
        center = V(c)
        axes3 = [axes @ v for v in (X,Y,Z)]
        def corner(signs, full):
            p = center.copy()
            for a in range(3):
                p += axes3[a]*signs[a]*(half[a] if a == full else inner[a])
            return p
        long = max(range(3), key=lambda k:size[k]) if grain is None else grain
        for axis in range(3):
            i, j = (axis+1)%3, (axis+2)%3
            for sign in SIDES:
                face = []
                tex = []
                paint = wood
                if end and axis==long:
                    paint = 'oakend'
                if axis==2 and sign>0 and panel:
                    paint = panel
                if axis==1 and sign>0 and top:
                    paint = top
                # Rotate or offset individual grain strips. A seam always
                # follows the grain, even on a raking or vertical member.
                decorated = paint != wood or paint not in ['oak','cedar','walnut','ash','smoked','lime','cherry','birch','bark']
                along = i if size[i]>=size[j] else j
                if long in (i,j):
                    along = long
                across = j if along == i else i
                fraction = max(.13,min(1.,1.43*size[across]/size[along]))
                start = self.r.uniform(0.,1.-fraction)
                flip = self.r.choice(SIDES)
                for u,v in [(-1,-1),(1,-1),(1,1),(-1,1)]:
                    signs=[0,0,0]
                    signs[axis], signs[i], signs[j] = sign,u,v
                    face.append(corner(signs,axis))
                    if decorated:
                        if axis==1:
                            tex.append(((v+1)*.5,(u+1)*.5))
                        else:
                            tex.append(((u+1)*.5,(1-v)*.5))
                    else:
                        tex.append(((signs[along]*flip+1)*.5, start+(1-signs[across])*.5*fraction))
                self.face(face,paint,tex,tint,reverse=sign<0)
        if b<=0:
            return
        for i in range(3):
            j,k=(i+1)%3,(i+2)%3
            for a in SIDES:
                for h in SIDES:
                    strip=[]
                    for u,axis in [(-1,j),(1,j),(1,k),(-1,k)]:
                        signs=[0,0,0]
                        signs[i],signs[j],signs[k]=u,a,h
                        strip.append(corner(signs,axis))
                    self.face(strip,wood,((.02,.36),(.98,.36),(.98,.45),(.02,.45)),
                              tint*(1.24 if (j==1 and a==1 or k==1 and h==1) else 1.07),
                              reverse=a*h>0)
        for a in SIDES:
            for h in SIDES:
                for c1 in SIDES:
                    points=[corner((a,h,c1),axis) for axis in range(3)]
                    self.face(points,wood,((.21,.31),(.26,.31),(.26,.32)),tint*1.12,reverse=a*h*c1<0)

    def bar(self, a, b, w, wood='walnut', depth=None, bevel=0.):
        p,q=V(a),V(b)
        x=(q-p).normalized()
        z=x.cross(Y if abs(x.y)<.96 else X).normalized()
        axes=Matrix((x,z.cross(x),z)).transposed()
        self.plank((p+q)*.5,((p-q).length,w,depth or w),wood,bevel,axes)

    def turn(self, c, profile, finish, n=12, axes=I, *, oval=1., smooth=True,
             tint=1., caps=True, jitter=0., twist=0., uv_height=False):
        """Closed lathe or vessel. Running a profile down the inside makes a lip."""
        self.group += 1
        grids=[]
        profile=list(profile)
        mn=min(z for z,_ in profile)
        mx=max(z for z,_ in profile)
        for j,(y,r) in enumerate(profile):
            ring=[]
            for k in range(n):
                theta=tau*k/n+twist
                grain=1.+jitter*(.73*sin(5*theta+.2*j)+.44*sin(3*theta-.1*j))
                ring.append(V(c)+axes @ V((r*grain*cos(theta),y,oval*r*grain*sin(theta))))
            grids.append(ring)
        for j,(a,b) in enumerate(zip(grids,grids[1:])):
            tex=finish if isinstance(finish,str) else finish[j]
            lower,upper=profile[j],profile[j+1]
            v0,v1=1.,0.
            if uv_height:
                v0,v1=[1.-(z-mn)/(mx-mn) for z in [lower[0],upper[0]]]
            light=tint
            if lower[0]==upper[0]:
                light*=1.08 if lower[1]>upper[1] else .75
            for i in range(n):
                u=i/n
                v=(i+1)/n
                k=(i+1)%n
                self.face([a[i],b[i],b[k],a[k]],tex,[(u,v0),(u,v1),(v,v1),(v,v0)],
                          light,smooth and lower[0]!=upper[0])
        if caps:
            for idx in (0,-1):
                if not profile[idx][1]:
                    continue
                tex=finish if isinstance(finish,str) else finish[idx]
                coords=[(.5+.47*cos(tau*k/n+twist),.5+.47*sin(tau*k/n+twist)) for k in range(n)]
                self.face(grids[idx],tex,coords,tint,reverse=idx==-1)

    def spindle(self, a, b, radius, finish='oak', n=7, end_radius=None):
        p,q=V(a),V(b)
        mat=Y.rotation_difference((q-p).normalized()).to_matrix()
        self.turn(p,[(0,radius),((p-q).length,end_radius if end_radius!=None else radius)],finish,n,mat)

    def cord(self, points, radius, finish, sides=5):
        """Wooden hoops, textile piping, pulls and bent ironwork."""
        self.group+=1
        ps=list(map(V,points))
        closed=(ps[0]-ps[-1]).length<1.e-6
        rings=[]
        last=None
        for j,p in enumerate(ps):
            prev=ps[j-1] if j else (ps[-2] if closed else p)
            nxt=ps[j+1] if j+1<len(ps) else (ps[1] if closed else p)
            axis=(nxt-prev).normalized()
            if last==None:
                last=axis.cross(Y if abs(axis.y)<.91 else X).normalized()
            up=axis.cross(last).normalized()
            last=up.cross(axis).normalized()
            radius_here=radius[j] if isinstance(radius,list) else radius
            rings.append([p+radius_here*(last*cos(tau*i/sides)+up*sin(tau*i/sides)) for i in range(sides)])
        for j,(a,b) in enumerate(zip(rings,rings[1:])):
            f,g=j/(len(ps)-1),(j+1)/(len(ps)-1)
            for i in range(sides):
                k=(i+1)%sides
                self.face([a[i],a[k],b[k],b[i]],finish,[(f,i/sides),(f,(i+1)/sides),
                          (g,(i+1)/sides),(g,i/sides)],smooth=True)

    def cloth(self, sample, cols, rows, fabric, tint=1., reverse=False):
        self.group+=1
        grid=[[sample(i/cols,j/rows) for i in range(cols+1)] for j in range(rows+1)]
        for j in range(rows):
            for i in range(cols):
                corners=((i,j),(i,j+1),(i+1,j+1),(i+1,j))
                self.face([grid[v][u] for u,v in corners],fabric,[(u/cols,v/rows) for u,v in corners],
                          tint,True,reverse)

    def cushion(self, c, size, fabric, trim=None, axes=I, softness=.38, n=16, hollow=0.):
        """Lenticular stuffed pads with a flatter or slightly dished centre."""
        self.group+=1
        a,b,d=V(size)*.5
        loop=[(power(cos(tau*i/n),softness),power(sin(tau*i/n),softness)) for i in range(n)]
        rows=[(-.91,.73),(-.58,.95),(0.,1.),(.64,.95),(.95,.76),(1.-hollow,.35)]
        rings=[]
        uvmap=[]
        for v,r in rows:
            rings.append([V(c)+axes @ V((a*x*r,b*v,d*z*r)) for x,z in loop])
            uvmap.append([(.5+.5*x*r,.5+.5*z*r) for x,z in loop])
        self.face(rings[0],fabric,uvmap[0],.74)
        for j in range(len(rows)-1):
            for i in range(n):
                k=(i+1)%n
                indices=[(j,i),(j+1,i),(j+1,k),(j,k)]
                self.face([rings[r][t] for r,t in indices],fabric,[uvmap[r][t] for r,t in indices],
                          .81 if j<=1 else 1.,True)
        self.face(rings[-1],fabric,uvmap[-1],smooth=True,reverse=True)
        if trim:
            self.cord(rings[2]+[rings[2][0]],min(.009,b*.088),trim,4)

    def occlusion(self):
        # Offline, contact shade in tight joints and under loose objects.
        tree=BVHTree.FromPolygons(self.points,[f[0] for f in self.faces])
        normals=[V() for _ in self.points]
        for face,_,_,_ in self.faces:
            a,b,c=(self.points[k] for k in face[:3])
            normal=(b-a).cross(c-a).normalized()
            for v in face:
                normals[v]+=normal
        shade=[]
        samples=12
        rays=[V((cos(i*2.39996)*(1.-(i/samples)**2)**.5, i/samples+.016,
                 sin(i*2.39996)*(1.-(i/samples)**2)**.5)).normalized() for i in range(samples)]
        for p,n in zip(self.points,normals):
            d=n.normalized() if n.length_squared>1.e-6 else Y
            q=Y.rotation_difference(d)
            p0=p+.0016*d
            occlusion=0.
            for ray in rays:
                hit=tree.ray_cast(p0,q@ray,.157)
                if hit[3]!=None:
                    occlusion+=1.-hit[3]/.157
            shade.append((1.-.72*occlusion/samples)*(.74+.26*min(1.,max(0.,p.y/.24))))
        return shade

    def object(self, mat, group):
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata([(p.x,-p.z,p.y) for p in self.points],[],[f[0] for f in self.faces])
        mesh.materials.append(mat)
        mesh.update()
        uv1=mesh.uv_layers.new(name='Painter')
        colors=mesh.color_attributes.new(name='Patina',type='BYTE_COLOR',domain='CORNER')
        # Adding a colour layer can move the CustomData array.
        uv1=mesh.uv_layers['Painter']
        occlusion=self.occlusion()
        for polygon,(_,uvs,tint,smooth) in zip(mesh.polygons,self.faces):
            polygon.use_smooth=smooth
            for j,texcoord in zip(polygon.loop_indices,uvs):
                uv1.data[j].uv=texcoord[0],1.-texcoord[1]
                strength=min(1.,.79*tint*occlusion[mesh.loops[j].vertex_index])
                colors.data[j].color=(strength,strength**1.06,strength**1.13,1.)
        assert not mesh.validate(), self.name
        ob=bpy.data.objects.new(self.name,mesh)
        group.objects.link(ob)
        return ob
