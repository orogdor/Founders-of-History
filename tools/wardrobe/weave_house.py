"""Model and orthographically bake the Founders textile / inlay masters.

blender --background --factory-startup --python tools/wardrobe/weave_house.py
Append -- --studio /tmp/weave to save an editable .blend and a contact proof.
Run on the authoring machine only; no Blender dependency in the client or CI.
RGB = deep tooling, dyed recess, raised thread. Linear data, not a colour photo.
The 3D masters never ship on a character: one shared lossless texture, no new
skinned vertices, bones or material passes. No external images or plug-ins.
"""
import math
import struct
import sys
import zlib
from pathlib import Path
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = Path(__file__).resolve().parents[2]
TEX = HERE / 'assets/painted/people/weave_house.png'
N = 256
TAU = math.tau
sin, cos = math.sin, math.cos
scene = bpy.context.scene
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
scene.world.color = (.08, .08, .08)
LIGHT = Vector((-.46, .72, .62)).normalized()


def finish(label, col, metal=0, rough=.42):
    m = bpy.data.materials.new(label)
    m.diffuse_color = (*col, 1)
    m.use_nodes = True
    node = m.node_tree.nodes.get('Principled BSDF')
    node.inputs['Base Color'].default_value = (*col, 1)
    node.inputs['Metallic'].default_value = metal
    node.inputs['Roughness'].default_value = rough
    return m


ink = finish('Tooling', (.022, .012, .012))
alloys = [finish('Honey', (.94, .54, .16), .64),
          finish('Moon', (.73, .81, .88), .72),
          finish('Antler', (.88, .69, .36), .3),
          finish('Latten', (.75, .36, .12), .56)]
dyes = [finish('Madder', (.255, .035, .021)),
        finish('Woad', (.028, .108, .165)),
        finish('Juniper', (.028, .135, .091)),
        finish('Umber', (.204, .081, .040))]


def polar(radius, a, centre=(0, 0)):
    return (centre[0] + radius*cos(a), centre[1] + radius*sin(a))


def rot(x, y, a):
    return (x*cos(a) - y*sin(a), x*sin(a) + y*cos(a))


class Master:
    def __init__(self, label, slot):
        self.label = label
        self.slot = slot
        self.v = []
        self.f = []
        self.mat = []

    def facet(self, pts, mat):
        face = []
        for p in pts:
            face.append(len(self.v))
            self.v.append(p)
        self.f.append(face)
        self.mat.append(mat)

    def jewel(self, pts, z, rise, mat=2, centre=None):
        # Split each convex leaf into planes with a hand-set ridge.
        if centre is None:
            centre = tuple(sum(p[k] for p in pts)/len(pts) for k in (0,1))
        for a,b in zip(pts, pts[1:] + pts[:1]):
            self.facet([(*a,z), (*b,z), (*centre,z+rise)], mat)

    def bead(self, p, radius, z, mat=2, sides=12):
        self.jewel([polar(radius, TAU*i/sides, p) for i in range(sides)],
                   z, .62*radius, mat, p)

    def cord(self, pts, width, z, mat=2, closed=False):
        # One continuous bevel on either side of the crest, including bends.
        rows = []
        for i,p in enumerate(pts):
            prev = pts[i-1] if closed or i else p
            nxt = pts[(i+1) % len(pts)] if closed or i+1<len(pts) else p
            tx,ty = nxt[0]-prev[0], nxt[1]-prev[1]
            r = width / max(1e-6, math.hypot(tx,ty))
            h = z if len(p)<3 else z+p[2]
            rows.append([(p[0]-r*ty*k,p[1]+r*tx*k,h+width*.73*(1-abs(k)))
                         for k in (-1,0,1)])
        for a, b in zip(rows, rows[1:] + (rows[:1] if closed else [])):
            for k in range(2):
                self.facet([a[k],b[k],b[k+1],a[k+1]], mat)

    def ring(self, r, w, z, mat=2):
        self.cord([polar(r,TAU*i/96) for i in range(96)],w,z,mat,True)

    def build(self):
        mesh = bpy.data.meshes.new(self.label)
        mesh.from_pydata(self.v, [], self.f)
        mesh.update()
        for m in (ink,dyes[self.slot%4],alloys[self.slot%4]):
            mesh.materials.append(m)
        for face,mid in zip(mesh.polygons,self.mat):
            face.material_index = mid
        # The sculpt is viewed straight on. Mirrored feathers still face up.
        for face in mesh.polygons:
            if face.normal.z < 0:
                face.flip()
        mesh.update()
        ob = bpy.data.objects.new(self.label,mesh)
        scene.collection.objects.link(ob)
        ob.location = (2.18*(self.slot%4-1.5), 1 if self.slot<4 else -.98, 0)
        self.ob = ob

    def bake(self):
        mesh = self.ob.data
        bvh = BVHTree.FromPolygons([v.co for v in mesh.vertices],
                                   [p.vertices[:] for p in mesh.polygons])
        down = Vector((0,0,-1))
        tile = bytearray()
        for j in range(N):
            for i in range(N):
                r=g=b=0
                for di,dj in ((.25,.25),(.75,.25),(.25,.75),(.75,.75)):
                    x,y = 2*(i+di)/N-1, 1-2*(j+dj)/N
                    pos,norm,index,_ = bvh.ray_cast((x,y,1.),down)
                    if index is None:
                        # Recess follows the silhouette, not the rectangular UV.
                        if bvh.ray_cast((x-.009,y+.014,1.),down)[2] is not None:
                            r += 221
                        continue
                    k = self.mat[index]
                    lambert = max(0.,norm.dot(LIGHT))
                    if k == 2:
                        b += int(109+146*lambert)
                        r += 156
                    elif k == 1:
                        g += int(132+123*lambert)
                        r += 165
                    else:
                        r += 250
                tile.extend(((r+2)//4,(g+2)//4,(b+2)//4))
        return tile


sun, bird, grove, yoke, saw, eye, curl, seam = masters = [
    Master(label,i) for i,label in enumerate(('Amber noon','Winter raven',
        'Three boughs','Gorget','Mountain path','Loom eye','Coiled bronze','Running flax'))]

# Sun. Eight longer amber rays and an inner corona of recessed wedges.
sun.bead((0,0),.715,-.31,0,64)
sun.ring(.642,.051,.014,1)
sun.ring(.698,.015,.022)
sun.ring(.558,.019,.012)
for i in range(16):
    a = TAU*i/16
    length = .903 if i%4==0 else .798 if i%2==0 else .535
    w = .123 if i%2==0 else .056
    sun.jewel([rot(x,y,a) for x,y in [(length,0),(.409,w),(.212,0),(.409,-w)]],
              .114,.112,2,polar(.455,a))
    if i%2: sun.bead(polar(.642,a),.036,.073)
sun.ring(.252,.043,.202)
sun.bead((0,0),.217,.206,1,16)
sun.jewel([(0,.145),(-.106,0),(0,-.145),(.106,0)],.347,.07)

# Raven. Slender, asymmetric head; mirrored swept feathers, individually faceted.
bird.ring(.595,.025,.004,1)
bird.ring(.648,.012,.007)
for sign in [1,-1]:
    def fan(points,z=.08,h=.082,mat=2):
        bird.jewel([(sign*x,y) for x,y in points],z,h,mat)
    for i in range(4):
        x,y = .926-.089*i,.687-.233*i
        py = .17-.143*i
        fan([(.063,py),(x*.60,y*.50+.043),(x,y),(x*.78,y-.207),(.23,py-.14)],.056)
        bird.cord([(sign*.14,py-.07),(sign*x*.67,y-.158)],.009,.143,1)
    fan([(.036,-.10),(.148,-.298),(.39,-.641),(.157,-.558)],.09)
    bird.cord([(sign*.099,.18),(sign*.382,.324),(sign*.646,.46)],.024,.171)
bird.jewel([(0,-.856),(-.152,-.153),(-.109,.343),(.104,.344),(.15,-.15)],.173,.11)
bird.jewel([(-.115,.32),(-.056,.478),(.093,.49),(.278,.303),(.048,.344)],.234,.066)
bird.bead((.055,.415),.037,.30,0)
bird.bead((.055,.415),.015,.33)
bird.jewel([(0,.189),(-.093,-.055),(0,-.364),(.093,-.055)],.284,.041,1)
bird.bead((0,-.05),.038,.329)

# One closed, over-and-under trefoil, rather than three rings pasted together.
grove.ring(.651,.019,.018)
grove.ring(.618,.032,.014,1)
trefoil = []
for i in range(288):
    a = TAU*i/288
    trefoil.append((.29*sin(a)+.535*sin(2*a),.29*cos(a)-.535*cos(2*a),
                    .062*sin(3*a)))
grove.cord(trefoil,.091,.109,0,True)
grove.cord(trefoil,.071,.131,2,True)
grove.cord(trefoil,.013,.185,1,True)
for i in range(3):
    a = TAU*i/3
    for s in (-1,1):
        grove.jewel([rot(s*x,y,a) for x,y in ((.025,.439),(.186,.552),(.242,.738),(.064,.652))],.205,.072)
    grove.bead(rot(0,.728,a),.058,.199)
grove.bead((0,0),.133,.171,1,6)
grove.bead((0,0),.072,.272,2,6)

# Upper yoke. Empty centre leaves room for a different house mark.
for sign in (-1,1):
    for y,width,mat in ((.0,.068,1),(.064,.014,2),(-.061,.012,2)):
        yoke.cord([(sign*x,h+y) for x,h in ((.0,.475),(.31,.597),(.595,.796),(.822,.689))],width,.066,mat)
    for i in range(5):
        x = .18+.119*i
        y = .394+.063*i
        yoke.jewel([(sign*x,y),(sign*(x+.035),y+.078),(sign*(x+.086),y+.041),(sign*(x+.038),y-.067)],.091,.028)
    yoke.cord([(sign*.665,.548),(sign*.591,-.157),(sign*.471,-.543),(0,-.829)],.042,.011,1)
    yoke.cord([(sign*.719,.53),(sign*.636,-.148),(sign*.52,-.582),(0,-.89)],.014,.016)
    for t in range(6):
        yoke.bead((sign*(.648-.010*t),.41-.095*t),.019,.089)

# Continuous woven selvedges. All repeats meet at the left/right boundary.
for strip in (saw, eye, curl, seam):
    for s in (-1,1):
        strip.cord([(-1.1,s*.604),(1.1,s*.604)],.037,.009)
        strip.cord([(-1.1,s*.517),(1.1,s*.517)],.015,.009,1)
        for i in range(10):
            x=-.94+i*.20
            strip.cord([(x,s*.694),(x+.09,s*.694)],.021,.009)
for side in (-1,1):
    saw.cord([(-1.05,side*.038),(-.5,-side*.409),(0,0),(.5,side*.409),(1.05,-side*.038)],.071,.035 if side>0 else .005,2 if side>0 else 1)
    saw.bead((side*.5,0),.083,.062)
    eye.bead((side*.83,0),.066,.018)
eye.cord([(-.72,0),(0,.442),(.72,0),(0,-.442)],.069,.021,2,True)
eye.jewel([(-.454,0),(0,.24),(.454,0),(0,-.24)],.04,.10,1)
eye.bead((0,0),.107,.145)
for s in (-1,1):
    curl.cord([(s*(.45+(.039+.031*a)*cos(a)),s*(.039+.031*a)*sin(a))
               for a in [i*.072 for i in range(176)]],.055,.056)
    curl.bead((s*.44,0),.072,.095)
for i in range(4):
    x=-.97+i*.50
    seam.cord([(x,-.166),(x+.346,.166)],.076,.042)
    seam.cord([(x,-.322),(x+.284,-.085)],.035,.007,1)


def png_chunk(tag, data):
    return struct.pack('>I',len(data))+tag+data+struct.pack('>I',zlib.crc32(tag+data))


def bake():
    for m in masters: m.build()
    tiles=[m.bake() for m in masters]
    raw = bytearray()
    for row in (0,4):
        for j in range(N):
            raw.append(0)
            for tile in tiles[row:row+4]: raw.extend(tile[j*N*3:(j+1)*N*3])
    TEX.parent.mkdir(parents=True,exist_ok=True)
    TEX.write_bytes(b'\x89PNG\r\n\x1a\n'+
                    png_chunk(b'IHDR',struct.pack('>2I5B',N*4,N*2,8,2,0,0,0))+
                    png_chunk(b'IDAT',zlib.compress(raw,9))+png_chunk(b'IEND',b''))
    print('Blender weave house:',TEX,TEX.stat().st_size)


def studio(path):
    path.mkdir(parents=True,exist_ok=True)
    ground = finish('Dark slate',(.013,.023,.032))
    bpy.ops.mesh.primitive_cube_add(location=(0,0,-.23))
    ob=bpy.context.object
    ob.scale=(6,4,.12)
    ob.data.materials.append(ground)
    for m in masters:
        x,y,_=m.ob.location
        bpy.ops.mesh.primitive_cube_add(location=(x,y,-.066))
        ob=bpy.context.object
        ob.dimensions=(2.056,1.93 if m.slot<4 else 1.58,.079)
        bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        bevel=ob.modifiers.new('Worn selvedge','BEVEL')
        bevel.width=.035
        bevel.segments=3
        ob.data.materials.append(dyes[m.slot%4])
    bpy.ops.object.camera_add(location=(0,0,12))
    scene.camera=bpy.context.object
    scene.camera.data.type='ORTHO'
    scene.camera.data.ortho_scale=9.33
    for at,power,size,col in [((-3.5,4,5),820,4,(1.,.88,.75)),((4,2,6),520,3,(.8,.89,1.)),
                              ((1,-3,3),245,2,(1.,.77,.5))]:
        bpy.ops.object.light_add(type='AREA',location=at)
        key=bpy.context.object
        key.rotation_euler=(-key.location).to_track_quat('-Z','Y').to_euler()
        key.data.energy,key.data.size,key.data.color=power,size,col
    scene.render.engine='CYCLES'
    scene.cycles.samples=40
    scene.view_settings.exposure=-1.05
    scene.cycles.use_denoising=False
    scene.render.resolution_x,scene.render.resolution_y=1536,768
    scene.render.resolution_percentage=100
    scene.render.filepath=str(path/'weave-house.png')
    bpy.ops.wm.save_as_mainfile(filepath=str(path/'weave-house.blend'))
    bpy.ops.render.render(write_still=True)


if __name__ == '__main__':
    bake()
    if '--studio' in sys.argv:
        studio(Path(sys.argv[sys.argv.index('--studio')+1]).resolve())
