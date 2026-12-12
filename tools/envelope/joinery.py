"""Blender 4.3. Rebuild the game's modular doors, stonework and eaves.

blender --background --factory-startup --python joinery.py -- OUTPUT [SOURCE.blend]
Local X runs across the wall, Y is up and +Z faces the street in Godot.
Every exported component occupies a unit box to fit editable spans at runtime.
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index('--') + 1:]
out = Path(args[0]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
data = bpy.data
scene = bpy.context.scene
pi, sin, cos = math.pi, math.sin, math.cos
(OAK, CEDAR, WALNUT, TEAL, LIMESTONE, GRANITE, TERRACOTTA, CHALK,
 IRON, BRASS, ZINC, VERDIGRIS, RUSH, EARTH, FLAX, RED) = range(16)

paint = data.materials.new('Pigment and depth')
paint.use_nodes = True
nodes = paint.node_tree.nodes
links = paint.node_tree.links
pigment = nodes.new('ShaderNodeTexImage')
pigment.image = data.images.load(str(out/'joinery.png'))
pigment.image.alpha_mode = 'CHANNEL_PACKED'
pigment.image.pack()
pigment.location = (-590, 290)
bump = nodes.new('ShaderNodeBump')
bump.location = (-275, 40)
bump.inputs['Distance'].default_value = .012
links.new(pigment.outputs['Alpha'], bump.inputs['Height'])
surface = nodes.get('Principled BSDF')
links.new(pigment.outputs['Color'], surface.inputs['Base Color'])
links.new(bump.outputs['Normal'], surface.inputs['Normal'])

parts = []
points, faces, tiles = [], [], []


def section(name):
    global group
    group = data.collections.new(name)
    scene.collection.children.link(group)


def sweep(sections, tile, loop=False):
    """Connect corresponding edges of successive closed profiles."""
    n = len(sections[0])
    start = len(points)
    for row in sections:
        assert len(row) == n
        points.extend(row)
    if not loop:
        faces.append(list(range(start+n-1, start-1, -1)))
        tiles.append(tile)
    for i in range(len(sections) if loop else len(sections)-1):
        a = start + i*n
        b = start + ((i+1) % len(sections))*n
        for j in range(n):
            k = (j+1) % n
            faces.append((a+j, a+k, b+k, b+j))
            tiles.append(tile)
    if not loop:
        end = start+len(sections)*n
        faces.append(list(range(end-n, end)))
        tiles.append(tile)


def prism(shape, back, front, tile):
    sweep([[(x,y,z) for x,y in shape] for z in [back,front]], tile)


def block(x,y,z,w,h,d,tile,bevel=0):
    # Clip vertical arrises, preserving a completely flat back for the socket.
    a,b=w/2,d/2
    r=min(bevel,.9*a,.9*b)
    polygon=[(-a,-b),(a,-b),(a,b),(-a,b)]
    if r>0:
        polygon=[(-a,-b),(a,-b),(a,b-r),(a-r,b),(-a+r,b),(-a,b-r)]
    sweep([[(x+dx,yy,z+dz) for dx,dz in polygon] for yy in (y-h/2,y+h/2)],tile)


def lathe(rows,tile,n=10):
    sweep([[(r*cos(2*pi*i/n),y,r*sin(2*pi*i/n)) for i in range(n)]
           for y,r in rows],tile)


def peg(x,y,z,r,d,tile,n=8):
    sweep([[(x+a*cos(2*pi*i/n),y+a*sin(2*pi*i/n),zz) for i in range(n)]
           for zz,a in [(z,r),(z+d*.72,r),(z+d,r*.70)]],tile)


def piece(name):
    low = [min(vals) for vals in zip(*points)]
    extent = [hi-lo for hi,lo in zip(map(max,zip(*points)),low)]
    assert min(extent)>1e-5
    def unit(p):
        x,y,z = ((a-b)/c-.5 for a,b,c in zip(p,low,extent))
        return x,-z,y
    mesh=data.meshes.new(name)
    mesh.from_pydata([unit(p) for p in points], [], faces)
    bm=bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    assert not mesh.validate(), name
    uv=mesh.uv_layers.new(name="Paint")
    for polygon,tile in zip(mesh.polygons,tiles):
        normal=polygon.normal
        axis=max(range(3),key=lambda j:abs(normal[j]))
        for li in polygon.loop_indices:
            x,y,z=mesh.vertices[mesh.loops[li].vertex_index].co
            u,v=[(-y,z),(x,z),(x,-y)][axis]
            uv.data[li].uv=((tile%4+.5+u*.88)/4.,1.-(tile//4+.5-v*.88)/4.)
    mesh.materials.append(paint)
    obj=data.objects.new(name,mesh)
    group.objects.link(obj)
    parts.append(obj)
    points.clear()
    faces.clear()
    tiles.clear()


section("01  Timber and casings")
for name,tile in [('OakRail',OAK),('CedarStile',CEDAR),('Heartwood',WALNUT),
                  ('VerdigrisPaint',TEAL),('OxidePaint',RED),('OakBat',CEDAR),
                  ('Fieldstone',GRANITE),('CaenStone',LIMESTONE),('Brick',TERRACOTTA),
                  ('Adobe',EARTH),('Whitewash',CHALK),('Steel',ZINC),('Iron',IRON),
                  ('Rushwork',RUSH),('Rope',FLAX),('Copper',VERDIGRIS)]:
    block(0,0,0,1,1,1,tile,0 if name in ['OakBat','Iron','Steel','Rope'] else .13)
    piece(name)
for name,tile in [('SplitLog',OAK),('ReedBundle',FLAX)]:
    peg(0,0,0,.5,1,tile,9)
    piece(name)
# Stopped chamfers lie between the square ends of the post.
for name,tile in [('HewnPost',OAK),('Mullion',CHALK),('Pier',LIMESTONE)]:
    def post(y,r):
        return [(x,y,z) for x,z in [(-.5,-.5),(.5,-.5),(.5,.5-r),(.5-r,.5),
                                     (-.5+r,.5),(-.5,.5-r)]]
    sweep([post(y,r) for y,r in [(-.5,.012),(-.4,.012),(-.36,.18),(.35,.18),
                                 (.40,.012),(.5,.012)]],tile)
    piece(name)
lathe([(-.5,.5),(-.4,.47),(-.37,.3),(-.26,.24),(.22,.31),(.28,.44),
       (.35,.44),(.38,.34),(.43,.5),(.5,.5)],OAK,8)
piece('TurnedPost')
# Mouldings run the whole width. Profile vertices are (height, projection).
def mould(name,profile,tile):
    sweep([[(x,y,z) for y,z in profile] for x in [-.5,.5]],tile)
    piece(name)
mould('DripSill',[(0,0),(0,.68),(.18,.75),(.10,.86),(.10,.94),
                  (.25,1),(.74,1),(.97,.38),(1,0)],LIMESTONE)
mould('Cornice',[(0,0),(0,.49),(.13,.49),(.16,.62),(.37,.63),(.54,.91),
                 (.7,.92),(.72,1.),(.9,1.),(1,.86),(1,0)],LIMESTONE)
mould('Weatherboard',[(0,.15),(0,1),(1,.49),(1,0)],CEDAR)
mould('BeamCap',[(0,0),(0,.58),(.38,.65),(.49,.84),(.55,.95),
                 (.9,1),(1,.94),(1,0)],OAK)
mould('PressedSteel',[(0,0),(0,.43),(.36,.43),(.36,.93),(.44,1),(.97,1),
                      (1,.94),(.88,.81),(.52,.81),(.5,.12),(.14,.12),(.14,0)],ZINC)
# Bracket cut from a single piece, including the ogee foot.
sweep([[(x,y,z) for y,z in [(0,0),(0,.16),(.12,.25),(.26,.26),(.46,.37),
                            (.66,.6),(.72,.83),(.78,.94),(.96,1),(1,.86),(1,0)]]
       for x in [-.5,.5]],OAK)
piece('Knee')
sweep([[(x,y,z) for y,z in [(0,0),(0,.31),(.16,.34),(.2,.48),(.44,.49),
                            (.62,.83),(.72,.83),(.74,1.),(1,1),(1,0)]]
       for x in [-.5,.5]],GRANITE)
piece('Corbel')

section("02  Openings and hardware")
# Tapered keyed blocks for the crown of the arch.
for name,tile in [('Key',LIMESTONE),('RedKey',TERRACOTTA)]:
    prism([(-.31,-.5),(.31,-.5),(.5,.4),(.45,.5),(-.45,.5),(-.50,.4)],0,.42,tile)
    piece(name)
for name,tile in [('Shutter',TEAL),('RedShutter',RED),('OiledShutter',OAK)]:
    for i in range(3):
        block((i-1)/3,0,0,.319,1,.08,tile,.023)
    for y in [-.33,.33]:
        block(0,y,.057,.96,.092,.057,WALNUT,.013)
    piece(name)
for name,tile in [('Louvre',TEAL),('Screen',CEDAR),('ZincVent',ZINC)]:
    for x in [-.45,.45]:
        block(x,0,0,.10,1,.12,tile)
    for y in [-.452,.452]:
        block(0,y,0,.8,.096,.12,tile)
    for i in range(5):
        h=(i-2)*.16
        sweep([[(x,y+h,z) for y,z in [(-.08,.04),(-.042,.09),(.084,-.014),(.056,-.059)]]
               for x in [-.408,.408]],tile)
    piece(name)
for name,tile in [('ClenchedDoor',OAK),('PlankDoor',CEDAR),('FramedDoor',TEAL),
                  ('PaintedDoor',RED),('PanelDoor',WALNUT)]:
    if name in ['ClenchedDoor','PlankDoor']:
        for i in range(5):
            block((i-2)*.2,0,0,.198,1,.061,tile,.012)
        for y in [-.35,.35]:
            block(0,y,.039,.978,.067,.039,OAK)
            block(0,y,-.038,.974,.074,.032,WALNUT)
    else:
        for x in [-.426,.426]:
            block(x,0,0,.148,1,.1,tile,.015)
        for y in [-.454,-.033,.452]:
            block(0,y,0,.706,.092,.1,tile,.013)
        for y,h in [(-.245,.34),(.21,.41)]:
            block(0,y,0,.74,h+.018,.052,tile)
            for sign in [-1,1]:
                block(0,y,.028*sign,.59,h-.064,.029,tile,.013)
    piece(name)
block(0,0,0,1,1,.045,RUSH)
for x in [-.47,.47]:
    block(x,0,.023,.058,1,.06,WALNUT)
for y in [-.46,.46]:
    block(0,y,.025,1,.06,.07,OAK)
piece('PlaitedDoor')
# A tied-up hide, narrow at the waist, with an uneven hem.
sweep([[(x*w,y+h*sin(x*11),z+w*.034*cos(x*14)) for x,z in
        [(-.5,0),(-.33,.05),(-.1,.005),(.11,.055),(.32,.021),(.5,.06),(.49,-.07),(-.48,-.07)]]
       for y,h,w in [(-.50,.033,.82),(-.17,0,.52),(.36,0,.84),(.5,.015,1)]],EARTH)
block(0,-.17,.014,.61,.039,.155,FLAX,.036)
piece('TiedHide')
prism([(-.45,-.44),(-.26,-.44),(-.02,-.16),(.3,-.13),(.44,-.33),(.51,0),
       (.44,.33),(.3,.13),(-.02,.16),(-.26,.44),(-.45,.44)],0,.06,IRON)
block(-.45,0,.04,.13,1,.14,IRON,.04)
peg(-.26,0,.06,.084,.06,BRASS,6)
peg(.28,0,.06,.064,.06,BRASS,6)
piece('Strap')
prism([(-.45,-.28),(-.31,-.48),(.26,-.48),(.41,-.22),(.41,.19),
       (.21,.45),(-.29,.45),(-.45,.23)],0,.04,IRON)
peg(0,0,.04,.21,.23,BRASS)
piece('Knob')
peg(0,.35,0,.24,.14,BRASS)
ring=[]
for i in range(14):
    ang=2*pi*i/14
    ring.append([((.322+.05*cos(t*pi/2.5))*cos(ang),
                  (.322+.05*cos(t*pi/2.5))*sin(ang),.14+.05*sin(t*pi/2.5)) for t in range(5)])
sweep(ring,BRASS,True)
block(0,.326,.128,.14,.234,.19,IRON,.03)
piece('RingPull')
block(-.25,0,.05,.22,.71,.10,ZINC,.036)
block(-.25,.04,.17,.13,.14,.16,IRON)
block(.01,.04,.26,.68,.125,.11,ZINC,.042)
piece('Lever')
peg(0,0,0,.47,.21,IRON)
peg(0,0,.21,.27,.11,BRASS)
piece('Stud')

section("03  Masonry and eaves")
for name,tile in [('RidgeTile',TERRACOTTA),('SlateCap',GRANITE),('MetalCap',ZINC)]:
    arc=[(cos(pi*j/6),sin(pi*j/6)) for j in range(7)]
    sweep([[(x,v,u) for u,v in arc+[(a*.76,b*.76) for a,b in reversed(arc)]]
           for x in [-.5,.5]],tile)
    piece(name)
# Ceramic outlet and splayed stone water throw.
for name,tile in [('Spout',EARTH),('Scupper',GRANITE)]:
    sweep([[(x*w,y,z) for x,y in [(-.5,1),(-.5,.1),(-.42,0),(.42,0),(.5,.1),
                                    (.5,1),(.29,1),(.27,.29),(-.27,.29),(-.29,1)]]
           for z,w in [(0,1),(.86,.78),(.88,.9),(1,.9)]],tile)
    piece(name)
for name,tile in [('HewnQuoin',GRANITE),('Quoin',LIMESTONE),('EarthBlock',EARTH)]:
    # Broken edges catch sunlight without increasing tessellation on the wall.
    shape=[(-.5,-.35),(-.43,-.5),(.36,-.46),(.5,-.32),(.46,.43),(.24,.5),(-.43,.48),(-.49,.33)]
    sweep([[(x*w,y*w,z) for x,y in shape] for z,w in [(-.5,1),(.25,.98),(.5,.82)]],tile)
    piece(name)
# Terracotta interlocking eaves, one repeat of four channel tiles.
for i in range(4):
    x=(i-1.5)*.25
    block(x,0,0,.248,.041,.88,TERRACOTTA)
    arc=[(x+.093+.032*cos(pi*j/5),.05*sin(pi*j/5)) for j in range(6)]
    sweep([[(u,v+.019,z) for u,v in arc+[(a,b-.012) for a,b in reversed(arc)]]
           for z in [-.44,.47]],TERRACOTTA)
piece('Imbrices')
# A shallow overlapping course of split boards with irregular ends.
for i,tip in enumerate([.48,.44,.49,.5,.46,.485]):
    block((i-2.5)/6,0,(tip-.50)/2,.162,1,.5+tip,OAK,.014)
piece('ShingleEnds')

section("04  Through arches and window tracery")
# The head sits inside a rectangular opening, between the spring line
# and the lintel. Back and front intrados share the exact same curve.
for name,tile in [('BrickHaunch',TERRACOTTA),('StoneHaunch',LIMESTONE),
                  ('RoundHaunch',TERRACOTTA)]:
    def arc_point(t):
        if name=='RoundHaunch':
            return .5*sin(pi*t/2),cos(pi*t/2)
        return .5*t,1-t*t
    for j in range(12):
        a,b=[arc_point(t/6-1) for t in (j,j+1)]
        prism([a,b,(b[0],1.022),(a[0],1.022)],-.5,.5,tile)
    piece(name)
for name,tile in [('StoneHead',LIMESTONE),('BrickHead',TERRACOTTA)]:
    # Slightly recessed joints, keystone proud on both faces.
    for j in range(9):
        def stone(t):
            return (.5*t,1.-t*t),(.65*t,1.48*(1.-t*t))
        inner_a,outer_a=stone(2*(j+.026)/9.-1.)
        inner_b,outer_b=stone(2*(j+.974)/9.-1.)
        shape=[inner_a,inner_b,outer_b,outer_a]
        width=.5 if j==4 else .453
        prism(shape,-width,width,GRANITE if j==4 and tile==LIMESTONE else tile)
    piece(name)
# Stacked planks just inside a raised loading door, the lower one worn and
# iron-bound. This part takes only the upper strip of the opening.
for j in range(4):
    block(0,j*.24,0,1,.228,.098,OAK if j%2 else WALNUT,.016)
for x in [-.44, .44]:
    block(x,.36,.065,.052,.979,.072,IRON,.016)
    for y in [.08,.66]:
        peg(x,y,.10,.018,.016,BRASS)
block(0,-.116,0,1,.068,.168,IRON)
piece('RaisedDoor')
# Small triangular recess above a dressed lintel. The side courses corbel
# inward, with a much darker back face.
prism([(-.5,0),(.5,0),(0,1)],-.5,-.4,WALNUT)
for j in range(3):
    half=.5-j*.13
    for sign in [-1,1]:
        a=sign*half
        prism([(a,j*.326),(a-sign*.168,j*.326),(a-sign*.26,(j+1)*.326),
               (a-sign*.129,(j+1)*.326)],-.48,.5,GRANITE)
piece('CorbelHead')


bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(out/'joinery.glb'), use_selection=True,
                          export_format='GLB', export_materials='NONE',
                          export_animations=False, export_cameras=False, export_lights=False,
                          export_yup=True, export_skins=False, export_morph=False)
print('COMPONENTS',len(parts),'TRIANGLES',sum(sum(len(f.vertices)-2 for f in obj.data.polygons) for obj in parts))

if len(args)>1:
    # Keep unit-size geometry and position each component for browsing and reuse.
    for i,obj in enumerate(parts):
        obj.location = ((i%8)*1.45,0,-(i//8)*1.45)
    for screen in data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.region_3d.view_distance=15
                space.region_3d.view_location=(4.8,0,-4.75)
                space.region_3d.view_rotation=Vector((.4,-1,.27)).to_track_quat('Z','Y')
                space.region_3d.view_perspective='ORTHO'
                space.shading.color_type='TEXTURE'
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(args[1]).resolve()),compress=True)
