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
            # Align wood fibres with the stiles on vertical door planks.
            if name in ("TuscanPanel","OakWicket","ChestnutLeaf","RebatedCedar","Linenfold") and tile in (WALNUT,OAK) and axis!=2:
                u,v=v,-u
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



# Door hardware and loose tools use the same material islands as the existing
# kit. One Blender unit is a metre here, before piece() fits the socket.
def rod(a, b, r, tile, end=None, n=7):
    start, stop = Vector(a), Vector(b)
    axis = (stop - start).normalized()
    u = axis.orthogonal().normalized()
    v = axis.cross(u)
    rings = []
    for p, radius in [(start, r), (stop, end or r)]:
        rings.append([tuple(p + radius*(cos(i*2*pi/n)*u + sin(i*2*pi/n)*v)) for i in range(n)])
    sweep(rings, tile)


def band(x, y, z, radius, strand, tile, vertical=False, n=12):
    rows = []
    for i in range(n):
        a = i*2*pi/n
        row = []
        for j in range(5):
            r = radius+strand*cos(j*2*pi/5)
            d = strand*sin(j*2*pi/5)
            row.append((x+r*cos(a), y+(r*sin(a) if vertical else d),
                        z+(d if vertical else r*sin(a))))
        rows.append(row)
    sweep(rows, tile, True)


def pot(x, y, z, scale, tile, accent):
    old = len(points)
    lathe([(0,.10),(.045,.127),(.22,.172),(.28,.155),(.35,.076),(.38,.083),
           (.412,.085),(.413,.053),(.365,.051),(.31,.065)], tile, 12)
    for h,r in [(.198,.166),(.255,.163),(.38,.081)]:
        band(0,h,0,r,.009,accent)
    for sign in (-1,1):
        for a,b in [((.073,.35),(.173,.337)),((.173,.337),(.148,.248))]:
            rod((sign*a[0],a[1],0),(sign*b[0],b[1],0),.017,tile)
    for i in range(old,len(points)):
        px,py,pz = points[i]
        points[i]=(x+scale*px,y+scale*py,z+scale*pz)


section("07  Bound joints, bosses, hinges and screens")
for i in range(4):
    band(0,i*.022,0,.075,.014,RUSH if i%2 else FLAX,n=9)
rod((-.056,-.015,.076),(.04,.09,.079),.013,FLAX)
rod((.044,-.033,.079),(.005,.046,.078),.008,EARTH)
piece("LinenLashing")

for name,metal in [("BronzePin",BRASS),("IronPin",IRON)]:
    # Domed heads in a raised collar with a square backing plate.
    block(0,0,0,.087,.087,.012,metal,.006)
    peg(0,0,.003,.038,.019,metal)
    peg(0,0,.021,.022,.018,BRASS if metal==IRON else VERDIGRIS)
    piece(name)

for name,tile in [("CedarBolt",CEDAR),("ForgedBolt",IRON)]:
    block(0,0,0,.27,.036,.035,tile,.007)
    for x in [-.081,.067]:
        block(x,0,.017,.024,.094,.035,WALNUT if tile==CEDAR else IRON,.006)
        for y in [-.036,.036]:
            peg(x,y,.032,.008,.009,BRASS if tile==IRON else OAK,6)
    rod((.012,0,.016),(.012,.036,.067),.011,tile,.017)
    piece(name)

prism([(-.18,-.045),(-.11,-.037),(-.058,-.017),(.054,-.014),
       (.095,-.036),(.18,0),(.095,.036),(.054,.014),(-.058,.017),(-.11,.037),(-.18,.045)],-.01,.01,IRON)
for x in [-.12,-.04,.04,.11]:
    peg(x,0,.01,.011,.009,BRASS,6)
rod((-.18,-.047,0),(-.18,.047,0),.017,IRON)
piece("LilyHinge")

for name,tile in [("SunDisk",BRASS),("CarvedRose",OAK)]:
    peg(0,0,0,.1,.017,WALNUT,12)
    for i in range(8):
        a = i*pi/4
        poly = [(r*cos(a+b),r*sin(a+b)) for b,r in [(0,.014),(.34,.055),(0,.095),(-.34,.055)]]
        prism(poly,.012,.026,tile)
    peg(0,0,.02,.025,.023,tile)
    piece(name)

for name,col in [("RushBlind",FLAX),("MadderBlind",RED)]:
    for i in range(8):
        y=.013*i
        rod((-.36,y,0),(.36,y,.005*cos(i)),.008,col if i in (1,5,6) else RUSH,n=5)
    for x in [-.257,.236]:
        rod((x,0,.008),(x,.094,.008),.006,WALNUT)
    rod((-.39,-.017,0),(.39,-.017,0),.021,OAK)
    piece(name)

# Pegged shutters with individual boards, rails and a stopped edge.
for name,tile in [("OchreLeaf",CEDAR),("PompeiiLeaf",RED),("WoadLeaf",TEAL),("ChestnutLeaf",WALNUT)]:
    for i in range(4):
        block((i-1.5)*.084,0,0,.083,.80-.004*(i%2),.034,tile,.005)
    for sign in [-1,1]:
        block(0,sign*.285,.024,.33,.063,.029,OAK if tile==CEDAR else tile,.007)
        for x in [-.125,.125]:
            peg(x,sign*.285,.035,.01,.009,WALNUT if tile==CEDAR else IRON,6)
    prism([(-.15,-.25),(-.114,-.25),(.15,.25),(.114,.25)],.017,.033,tile)
    piece(name)

# Socket -Z is the face seen from the road when an open leaf folds back.
# The shallow tongue below each chamfer prevents pinholes between boards.
for name,body,brace,count in [
        ("PeggedPanel",CEDAR,OAK,5), ("TuscanPanel",WALNUT,OAK,5),
        ("OakWicket",OAK,WALNUT,6), ("WoadWicket",TEAL,WALNUT,6),
        ("RedWicket",RED,OAK,5)]:
    block(0,0,0,.977,.976,.022,WALNUT)
    seams=[-.5+i/count+.012*sin(i*1.6) for i in range(count)]+[.5]
    for i,(l,r) in enumerate(zip(seams,seams[1:])):
        z=-.04+.002*sin(i*1.72)
        ridge=[(l+.002,z+.011),(l+.017,z),(r-.018,z),(r-.002,z+.011),
               (r-.002,.026),(l+.002,.026)]
        sweep([[(x,y,d) for x,d in ridge] for y in [-.5,.5]],body)
    for sign in (-1,1):
        block(0,sign*.339,.042,.974,.071,.047,brace,.009)
        # Narrow foot and head boards shield the end-grain from rain.
        block(0,sign*.472,-.048,.989,.047,.034,brace,.006)
        for x in [-.397,.397]:
            peg(x,sign*.47,-.062,.014,-.011,EARTH if name=="PeggedPanel" else IRON)
    if name.endswith("Wicket"):
        prism([(-.461,-.304),(-.346,-.304),(.454,.306),(.341,.306)],.026,.061,brace)
        for x in [-.464,.464]:
            block(x,0,-.041,.051,.906,.027,brace)
    piece(name)

section("08  Household work and crafts")
for age, edge in enumerate([GRANITE,BRASS,IRON,ZINC]):
    # Hewing block with cut marks, chips and a hafted celt or socketed axe.
    lathe([(0,.202),(.055,.185),(.33,.17),(.367,.165)],WALNUT,9)
    rod((0,.365,0),(0,.376,0),.164,OAK,n=9)
    rod((-.08,.356,.025),(.418,.752,.02),.026,CEDAR,.019)
    prism([(-.14,.47),(-.111,.53),(.02,.498),(.069,.411),(.047,.368),
           (-.038,.365),(-.082,.425)],-.012,.057,edge)
    if age==0:
        for i in range(3):
            band(-.011,.437+i*.014,.02,.056,.009,FLAX,n=7)
    for i in range(5):
        a=i*1.72
        rod((.245*cos(a),.009,.24*sin(a)),(.301*cos(a+.17),.014,.305*sin(a+.17)),.015,OAK,.004,4)
    piece("ChoppingBlock"+str(age))

# A stationary saddle quern with a handstone, and its later rotary counterpart.
for rotary in [False,True]:
    if rotary:
        lathe([(0,.277),(.095,.288),(.114,.28)],GRANITE,14)
        lathe([(.121,.278),(.21,.261),(.25,.147),(.21,.085),(.14,.059)],LIMESTONE,14)
        rod((.19,.18,0),(.18,.454,0),.024,CEDAR,.017)
    else:
        sweep([[(x,y,z) for z,y in [(-.18,.018),(-.215,.13),(0,.095),(.21,.13),(.178,0)]]
               for x in [-.31,-.23,.27,.33]],GRANITE)
        rod((.035,.166,-.168),(.084,.166,.18),.064,LIMESTONE,.058,9)
    pot(-.394,0,.145,.71,TERRACOTTA,EARTH)
    piece("RotaryMill" if rotary else "SaddleMill")

for name,clay,trim in [("CoarsePots",EARTH,FLAX),("SlipPots",TERRACOTTA,CHALK),
                       ("Amphorae",TERRACOTTA,WALNUT),("GlazedPots",TEAL,EARTH)]:
    pot(-.15,0,-.045,1.12,clay,trim)
    pot(.192,0,.033,.78,EARTH,clay)
    pot(.05,0,.193,.48,clay,trim)
    piece(name)

# Drying rack, net floats and small fish.
for x in [-.56,.56]:
    for z in [-.23,.23]:
        rod((x,0,z),(x,1.14,-z*.11),.034,WALNUT,.022)
    band(x,1.03,0,.055,.019,FLAX,n=8)
rod((-.69,1.035,0),(.69,1.035,0),.031,OAK)
for i in range(6):
    x=(i-2.5)*.163
    y=.841-.078*(i%3)
    rod((x,1.04,0),(x,y,0),.007,FLAX,n=4)
    prism([(x,y),(x-.046,y-.11),(x-.014,y-.231),(x-.052,y-.297),
           (x+.052,y-.297),(x+.014,y-.231),(x+.044,y-.11)],-.016,.016,ZINC if i%2 else GRANITE)
piece("CatchRack")

for age in range(4):
    blade=[GRANITE,BRASS,IRON,ZINC][age]
    for x in [-.45,.45]:
        for z in [-.168,.168]:
            block(x, .32,z,.079,.64,.078,WALNUT,.01)
    for i in range(3):
        block(0,.657,(i-1)*.172,1.17,.071,.168,OAK,.016)
    block(0,.25,0,.948,.112,.081,CEDAR)
    # Offcut, mallet, two chisels and a notched blank.
    block(-.36,.782,-.045,.24,.18,.247,LIMESTONE,.03)
    rod((-.15,.72,.16),(.23,.72,.102),.02,CEDAR)
    rod((.206,.756,-.005),(.242,.756,.194),.063,WALNUT,.058,8)
    for i in range(2):
        rod((.19,.704,-.17+i*.06),(.347,.704,-.17+i*.06),.011,blade,.018,5)
        rod((.34,.71,-.17+i*.06),(.504,.71,-.17+i*.06),.016,OAK,.022)
    piece("CarversBench"+str(age))

# A compact smith's stump. No modern horned anvil in early workshops.
for age in [1,2,3]:
    lathe([(0,.285),(.1,.26),(.485,.223),(.504,.211)],WALNUT,10)
    if age>=2:band(0,.408,0,.238,.024,IRON)
    if age==3:
        prism([(-.25,.515),(.20,.515),(.115,.577),(.142,.658),(.226,.716),
               (.44,.79),(-.24,.79),(-.24,.703),(-.145,.668),(-.118,.57)],-.109,.109,IRON)
    else:
        block(0,.59,0,.38,.186,.235,GRANITE if age==1 else IRON,.037)
    for side in (-1,1):
        rod((side*.082,.025,.36),(-side*.031,.519,.198),.012,IRON if age>=2 else WALNUT)
    rod((-.296,.03,.095),(-.209,.481,.141),.022,CEDAR)
    block(-.205,.461,.141,.201,.081,.099,BRASS if age==1 else IRON,.016)
    piece("SmithStump"+str(age))

for sign in [-1,1]:
    rod((sign*.58,0,.196),(sign*.58,1.29,-.079),.042,CEDAR)
    rod((sign*.58,0,-.23),(sign*.58,.97,0),.028,WALNUT)
for y in [1.206,.52]:
    rod((-.679,y,0),(.679,y,0),.047,OAK)
for i in range(15):
    x=(i-7)*.065
    rod((x,1.23,.02),(x,.266,.083),.007,FLAX,n=4)
    rod((x,.27,.083),(x,.194,.082),.016,EARTH,.028,5)
for i in range(10):
    block(0,1.178-i*.047,.057,.95,.046,.033,RED if i in [1,3,8] else FLAX if i<5 else TEAL)
piece("WeightedWarp")

for i in range(6):
    x=(i-2.5)*.164
    y=.81+.061*(i%3)
    rod((x-.043,0,-.015),(x+.015,y,.008),.091,RUSH,.043,8)
    band(x,.373,0,.071,.016,WALNUT,n=7)
    for j in [-1,0,1]:
        rod((x,.54,0),(x+j*.054,y+.08,.042*j),.023,FLAX,.009,5)
for x in [-.482,.482]:
    rod((x-.06,0,.20),(x+.067,1.118,.19),.021,OAK,.016)
for j in range(6):
    rod((-.532+j*.021,.782,.188),(-.615+j*.039,1.13,.185),.013,CEDAR,.006)
rod((-.356,.75,.19),(.498,.78,.19),.024,WALNUT)
piece("HarvestSheaves")

section("09  Trade, stores and specialist work")

# A stretched hide laced to a free-standing frame. Leave a gap all the
# way round so the lacing casts a shadow through the frame.
for x in [-.61,.61]:
    rod((x,0,.015),(x,1.35,0),.041,OAK,.033)
    block(x,.039,0,.112,.078,.592,WALNUT,.013)
    rod((x,.06,.244),(x,.396,0),.024,CEDAR)
for y in [.139,1.268]:
    rod((-.684,y,0),(.684,y,0),.038,OAK)
    for x in [-.61,.61]:
        band(x,y,0,.056,.013,FLAX,n=8)
rim=[(-.404,.235),(-.236,.362),(-.324,.517),(-.358,.81),
     (-.249,.927),(-.419,1.122),(-.281,1.16),(-.142,1.045),
     (-.084,1.19),(.114,1.17),(.178,1.041),(.316,1.158),
     (.433,1.098),(.249,.94),(.351,.792),(.299,.545),(.205,.372),
     (.372,.245),(.28,.217),(.082,.304),(-.044,.225),(-.184,.331)]
prism(rim,-.015,.009,EARTH)
for x,y in rim:
    at=(x,1.267,0) if y>1.02 else (x,.14,0) if y<.29 else ((-.6 if x<0 else .6),y+.025,0)
    rod((x,y,0),at,.009,FLAX,n=4)
piece("StretchingHide")

# Wheel under repair. Felloes, spokes, nave and loose lengths of timber.
for age in (1,2,3):
    band(0,.503,0,.46,.046,OAK,True,24)
    if age>1:
        band(0,.503,0,.5,.017,IRON,True,24)
    peg(0,.503,-.107,.11,.235,CEDAR,10)
    peg(0,.503,.124,.06,.023,IRON if age>=2 else WALNUT)
    spokes=6 if age==1 else 10 if age==2 else 12
    for i in range(spokes):
        a=i*2*pi/spokes
        rod((.08*cos(a),.503+.08*sin(a),0),(.46*cos(a),.503+.46*sin(a),0),.029,OAK,.018,6)
    for k in [-1,1]:
        rod((k*.18,.026,-.175),(k*.064,.68,-.051),.033,WALNUT)
    for i in range(3):
        rod((-.426,.026,.13+i*.057),(.449-i*.091,.025,.146+i*.062),.026,CEDAR,.021)
    piece("WrightsWheel"+str(age))

# Steelyard predecessor: equal arms, two suspended dishes, counterweights.
for x in [-.46,.46]:
    for z in [-.181,.181]:
        block(x,.331,z,.079,.662,.074,WALNUT,.012)
for i in [-1,0,1]:
    block(0,.695,i*.166,1.084,.071,.16,OAK,.012)
block(0,.781,-.082,.275,.10,.264,WALNUT,.028)
rod((0,.776,-.12),(0,1.412,-.12),.026,WALNUT)
rod((0,1.36,-.134),(0,1.36,.096),.027,BRASS)
rod((-.336,1.32,.08),(.336,1.32,.08),.018,BRASS,.016)
for side in [-1,1]:
    x=side*.303
    for i in range(3):
        a=2*pi*i/3
        rod((x,1.328,.08),(x+.137*cos(a),.989,.08+.137*sin(a)),.006,FLAX,n=4)
    rod((x,.947,.08),(x,.986,.08),.074,BRASS,.141,10)
    band(x,.985,.08,.139,.009,BRASS,n=10)
    for j in range(3):
        rod((side*(.244+.078*j),.73,-.125),(side*(.244+.078*j),.782+.027*j,-.125),.025,GRANITE,.031,7)
piece("BeamScales")

# Hooped storage cask on skids, bung, tap and a cooper's hammer.
for style in [0,1]:
    for z in [-.178,.178]:
        block(0,.047,z,1.014,.094,.096,WALNUT,.012)
    for i in range(12):
        a=i*pi/6
        stave=[]
        for y,r in [(.084,.27),(.435,.319),(.799,.27)]:
            stave.append([(t*cos(a+s),y,t*sin(a+s)) for t,s in
                          [(r,-.258),(r,.258),(r-.046,.258),(r-.046,-.258)]])
        sweep(stave,CEDAR if i%3==0 else OAK)
    rod((0,.744,0),(0,.779,0),.248,OAK,n=12)
    for h,r in [(.145,.277),(.318,.307),(.594,.303),(.733,.282)]:
        band(0,h,0,r,.019,IRON if style else WALNUT)
    peg(0,.245,.283,.046,.102,WALNUT)
    rod((0,.213,.361),(0,.289,.361),.015,OAK)
    rod((-.492,.015,.04),(-.283,.578,-.06),.021,OAK)
    rod((-.345,.523,-.124),(-.298,.524,.043),.047,WALNUT)
    piece("TapCask" if style else "WickerCask")

# Pick and ore beside a low carrying trough. Materials follow the tool age.
for age in range(4):
    block(0,.042,0,.93,.079,.52,WALNUT,.026)
    for i in [-1,1]:
        block(0,.156,i*.229,.92,.16,.047,CEDAR,.01)
        block(i*.415,.156,0,.068,.168,.418,OAK,.01)
    for k in range(14):
        x,z=(k%5-2)*.141, (k//5-1)*.124
        r=.084+.016*sin(k*9)
        rod((x,.102,z),(x+.013,.245+.067*cos(k*8.01),z),r,GRANITE if k%4 else LIMESTONE,r*.71,5)
    rod((-.287,.029,.335),(.386,.585,.159),.023,OAK,.021)
    edge=[GRANITE,BRASS,IRON,IRON][age]
    if age<1:
        rod((.45,.448,.165),(.215,.636,.165),.074,edge,.035,6)
        for h in [.49,.51,.53]:
            band(.322,h,.166,.064,.012,FLAX,n=8)
    else:
        rod((.338,.542,.159),(.538,.396,.159),.045,edge,.007)
        rod((.338,.542,.159),(.204,.738,.16),.046,edge,.019)
    piece("OreTrough"+str(age))

# Arrow practice. Straw rope coil backed by wicker on a tripod.
for x,z in [(-.31,.172),(.31,.172),(0,-.328)]:
    rod((x,0,z),(0,1.13,0),.032,OAK,.023)
peg(0,.885,.027,.378,.087,RUSH,16)
for j in range(6):
    band(0,.885,.117,.072+j*.054,.029,RED if j in (0,3) else FLAX,True,15)
peg(0,.885,.13,.062,.025,EARTH)
for x,y in [(.118,.846),(-.057,1.024)]:
    rod((x,y,.11),(x-.086,y+.057,.485),.01,WALNUT,n=5)
    rod((x-.086,y+.057,.485),(x-.079,y+.05,.418),.023,FLAX,.011,4)
piece("StrawButt")

section("10  Hand tools in the plan editor")
# The socket sits inside the original tool, spear or scroll footprint.
# Small lenticular blades deliberately show a polished edge in the light.
def blade(x, y, z, size, tile):
    rings = []
    for h, w, thick in [(0,.75,.22),(.40,1,.29),(.68,.66,.20),(1.6,.026,.026)]:
        rings.append([(x+a*size,y+h*size,z+b*size) for a,b in
                      [(w,0),(0,thick),(-w,0),(0,-thick)]])
    sweep(rings,tile)


def tray():
    for i in [-1,0,1]:
        block(0,.026,.116*i,.55,.051,.114,WALNUT if i==0 else CEDAR,.007)
    for sign in (-1,1):
        block(0,.083,sign*.172,.573,.097,.034,OAK,.007)
        block(sign*.277,.086,0,.033,.126,.343,CEDAR,.005)


def haft(x,z,h,tile):
    rod((x,.055,z),(x,h,z),.018,tile,.014)
    for j in range(3):
        band(x,h-.056+j*.016,z,.018,.006,FLAX,n=7)


for era,material in enumerate((GRANITE,BRASS,IRON,IRON)):
    tray()
    # Adze, chisel, mallet and a wedge. A bound head on a wooden crook
    # precedes the socket, then the iron cross-peen and its steel face.
    haft(-.129,-.054,.459,CEDAR)
    if era==0:
        rod((-.206,.472,-.054),(-.082,.418,-.054),.03,GRANITE,.059,6)
        for j in (0,1):
            band(-.123,.43+j*.016,-.054,.059,.009,FLAX,n=8)
    else:
        prism([(-.24,.354),(-.211,.401),(-.151,.438),(-.138,.468),
               (-.056,.467),(-.056,.418),(-.113,.414),(-.189,.341)],-.082,-.029,material)
    haft(.075,-.094,.364,OAK)
    rod((-.005,.35,-.091),(.178,.35,-.091),.04,WALNUT if era<2 else IRON,.053,8)
    if era==3:
        rod((.173,.35,-.091),(.196,.35,-.091),.049,ZINC,.043,8)
    for x in (-.166,.021,.184):
        rod((x,.039,.096),(x-.016,.213,.137),.018,material,.011,5)
        rod((x-.016,.21,.137),(x-.028,.29+.23*x,.123),.021,OAK,.029)
    piece("HandTools"+str(era))

    # Crop knives with short handles, dibble and a forked digging stick.
    tray()
    haft(-.213,-.111,.556,OAK)
    rod((-.26,.548,-.106),(-.141,.548,-.106),.021,WALNUT)
    haft(.096,-.091,.39,CEDAR)
    prism([(-.035,.379),(.166,.379),(.196,.436),(.123,.512),
           (.038,.547),(-.093,.509),(-.003,.508),(.082,.462),
           (.102,.42),(-.035,.415)],-.105,-.077,material)
    if era==0:
        for i in range(4):
            rod((.081-.039*i,.459+.013*i,-.102),(.071-.041*i,.47+.016*i,-.1),.012,GRANITE,n=4)
    for i in [-1,0,1]:
        rod((-.064+i*.061,.05,.058),(-.05+i*.052,.22,.059),.015,OAK,.013)
    rod((-.151,.216,.054),(.046,.216,.054),.016,WALNUT)
    rod((-.05,.209,.061),(-.062,.492,.013),.022,CEDAR,.016)
    piece("GardenTools"+str(era))

    # Open-sided stand of hunting or watch weapons. No pole can extend
    # above the short wall when this kit is used inside a low dwelling.
    for sign in [-1,1]:
        block(sign*.318,.041,0,.083,.082,.408,WALNUT,.009)
        rod((sign*.318,.061,0),(sign*.318,.828,0),.026,CEDAR)
    for y in (.09,.697):
        block(0,y,-.021,.76,.074,.065,OAK,.009)
        block(0,y,.077,.76,.049,.043,OAK,.006)
    for i in range(4):
        x=(i-1.5)*.136
        h=1.169+.086*sin(i*1.65)
        rod((x,.037,.048),(x,h,.033),.019,OAK,.014)
        band(x,h-.04,.033,.017,.007,FLAX,n=6)
        blade(x,h-.016,.033,.049,material)
    piece("SpearRest"+str(era))

# Bowls of dye, tablets and styli, or rolls with end caps on a low stand.
for era in range(4):
    block(0,.031,0,.501,.061,.356,WALNUT,.012)
    for i in range(3):
        block(0,.097+.038*i,-.061,.29,.038,.171,
              EARTH if era<2 else CEDAR if i%2 else WALNUT,.013)
    for i in range(5):
        block(-.104+i*.048,.193,-.061,.022,.008,.113,FLAX if era>0 else CHALK)
    rod((-.16,.085,.081),(.085,.085,.142),.011,OAK,.003,5)
    rod((.165,.052,.066),(.165,.157,.066),.042,EARTH if era<2 else IRON,.051,9)
    rod((.161,.123,.066),(.099,.331,.033),.008,FLAX,.004,5)
    if era==3:
        prism([(.124,.255),(.092,.263),(.038,.396),(.092,.36)],.026,.035,CHALK)
    piece("TabletSet"+str(era))

for era in (1,2,3):
    tray()
    for i in range(4):
        x=(i-1.5)*.111
        top=.292+.079*sin(i*1.84)
        rod((x,.058,-.043),(x,top,-.043),.047,FLAX if i%2 else CHALK,n=10)
        rod((x,.059,-.043),(x,top+.018,-.043),.015,OAK,n=6)
        band(x,.191,-.043,.044,.008,RED if era==3 else EARTH,n=9)
    rod((-.21,.115,.096),(.156,.115,.096),.046,FLAX,n=9)
    piece("ScrollChest"+str(era))

section("11  Window and stall joinery")
# The outside frame and woven infill share the same clear span. Leave
# open diamonds, not an opaque painted lattice across the hole.
for title,wood in [("CrossCasement",WALNUT),("RedCasement",RED)]:
    for side in (-1,1):
        block(side*.477,0,0,.046,1,.081,wood,.007)
        block(0,side*.475,0,.918,.05,.083,OAK,.01)
    for k in (-1,1):
        for j in range(-3,4):
            offset=j*.267
            lo,hi=max(-.466,-.466-offset),min(.466,.466-offset)
            rod((lo,k*(lo+offset),.012*k),(hi,k*(hi+offset),.012*k),.016,wood,n=4)
    for x in [-.477,.477]:
        for y in [-.414,.414]:
            peg(x,y,.035,.017,.016,OAK)
    piece(title)

# Projecting drip with a groove and chamfered ends.
block(0,.026,0,.98,.076,.25,OAK,.019)
block(0,-.021,-.021,.94,.045,.186,WALNUT,.013)
block(0,-.009,.105,.954,.038,.027,CEDAR,.007)
for sign in [-1,1]:
    prism([(sign*.367,-.042),(sign*.422,-.042),(sign*.41,-.112),
           (sign*.382,-.12)],-.083,.065,CEDAR)
piece("CarvedSill")

# High-set screened openings and rope loops in hot regions.
for i in [-2,-1,0,1,2]:
    rod((i*.159,-.128,0),(i*.159,.128,0),.014,OAK,n=5)
for j in [-1,1]:
    rod((-.36,j*.137,.01),(.36,j*.137,.01),.025,WALNUT,n=6)
    for x in [-.31,.31]:
        band(x,j*.128,.003,.026,.008,FLAX,True,7)
piece("BoundGrille")

# Chamfered elbows and iron nails below a fold-out merchant's counter.
for i in range(4):
    block(0,0,(i-1.5)*.123,.976,.052,.121,OAK if i%2 else CEDAR,.008)
for sign in (-1,1):
    x=sign*.403
    block(x,-.047,0,.062,.047,.492,WALNUT,.007)
    rod((x,-.313,-.164),(x,-.055,.186),.029,WALNUT,n=5)
    block(x,-.168,-.186,.071,.328,.059,OAK,.007)
    peg(x,-.265,-.157,.013,.028,IRON)
    for z in [-.182,.175]:
        rod((x,.023,z),(x,.034,z),.014,IRON,n=6)
piece("HatchCounter")

# A pair of short pivoting leaves, folded shut in sheltered bays.
for name,tile in [("BluePale",TEAL),("SiennaPale",RED),("BrownPale",OAK)]:
    for i in range(3):
        block((i-1)*.117,0,0,.115,.72,.045,tile,.006)
    for sign in (-1,1):
        block(0,.234*sign,.036,.356,.049,.034,WALNUT,.008)
        for x in [-.118,.118]:
            peg(x,.234*sign,.051,.011,.012,IRON,6)
    piece(name)

section("12  Windows by trade")
# Two pointed lights inside a rectangular reveal. The opening above
# the central shaft is a real oculus through the frame.
for name,tile,trim in [("StoneLights",LIMESTONE,CHALK),("TimberLights",OAK,WALNUT)]:
    for side in (-1,1):
        block(side*.469,0,0,.062,1,.092,tile,.014)
        block(0,side*.472,0,.886,.056,.084,tile,.01)
    block(0,-.214,0,.051,.568,.092,tile,.018)
    block(0,.06,.008,.087,.055,.13,trim,.012)
    for sign in (-1,1):
        x=.235
        # Steeper at the crown than a round Roman head.
        for k in (-1,1):
            arc=[]
            for i in range(7):
                a=i/6
                u=k*.207*(1-a*a)
                y=.061+.354*a
                arc.append([(sign*(x+u+k*dx),y+dy,z)
                            for dx,dy,z in [(-.022,-.021,-.035),(.021,.021,-.035),
                                            (.021,.021,.039),(-.022,-.021,.039)]])
            sweep(arc,trim)
        block(sign*.23,-.196,0,.405,.032,.036,trim)
        block(sign*.23,-.106,-.027,.023,.7,.033,trim)
    band(0,.333,0,.091,.022,tile,True,10)
    piece(name)

# Horizontal oak transom with three vertical slots. Smithies ventilate
# through wider openings than a scriptorium.
for x in [-.48,0,.48]:
    block(x,0,0,.047,1,.125,WALNUT,.009)
for y in [-.473,.185,.473]:
    block(0,y,.009,1,.054,.132,OAK,.01)
    for x in [-.48,0,.48]:
        peg(x,y,.072,.014,.017,IRON,6)
for x in [-.33,-.176,.176,.33]:
    block(x,.334,0,.032,.267,.071,CEDAR,.007)
piece("OakTransom")

# A diagonal wooden transenna with a small bronze centre, clipped
# to the reveal. For classical shop and house windows.
for k in [-1,1]:
    block(k*.475,0,0,.05,.916,.077,RED,.009)
    block(0,k*.475,0,1,.05,.088,WALNUT,.009)
    rod((-.46,k*.46,.016),(.46,-k*.46,.016),.029,OAK,n=4)
    for sign in (-1,1):
        rod((0,.46*k,-.015),(.46*sign,0,-.015),.025,WALNUT,n=4)
peg(0,0,.019,.064,.038,BRASS,8)
piece("Transenna")

section("13  Communal courtyards")
# Willow gathering basket with a split stave handle and gathered roots.
lathe([(0,.17),(.093,.229),(.32,.288),(.348,.273),(.33,.24),(.22,.216)],RUSH,12)
for h,r in [(.08,.226),(.177,.25),(.26,.281),(.331,.286)]:
    band(0,h,0,r,.014,CEDAR)
for i in range(12):
    a=pi*i/6
    rod((.192*cos(a),.018,.192*sin(a)),(.289*cos(a),.346,.289*sin(a)),.013,FLAX,n=4)
for j in range(8):
    a,b=j*pi/8,(j+1)*pi/8
    rod((.272*cos(a),.31+.253*sin(a),0),(.272*cos(b),.31+.253*sin(b),0),.018,WALNUT,n=5)
for i in range(7):
    a=pi*i*2/7
    rod((.09*cos(a),.223,.09*sin(a)),(.158*cos(a),.359+.033*cos(a),.158*sin(a)),
        .022,TERRACOTTA if i%2 else EARTH,.068,n=6)
    prism([(.158*cos(a),.35),(.21*cos(a)+.045,.446),(.188*cos(a)-.043,.41)],
          .158*sin(a),.158*sin(a)+.015,VERDIGRIS)
piece("HarvestBasket")

# Water carriers at the well. One rope and two buckets grouped under
# a bent shoulder yoke, packed flat for the next trip.
for sign in [-1,1]:
    x=sign*.25
    old=len(points)
    lathe([(0,.126),(.304,.159),(.305,.14),(.037,.112)],OAK,10)
    for y,r in [(.052,.134),(.259,.16)]:
        band(0,y,0,r,.015,WALNUT,False,10)
    for i in range(6):
        a,b=i*pi/6,(i+1)*pi/6
        rod((.155*cos(a),.26+.174*sin(a),0),(.155*cos(b),.26+.174*sin(b),0),.013,FLAX,n=5)
    for j in range(old,len(points)):
        px,py,pz=points[j]
        points[j]=(px+x,py,pz)
for sign in [-1,1]:
    rod((0,.082,-.195),(sign*.478,.026,-.183),.035,CEDAR,n=6)
for i in range(4):
    band(0,.018+i*.024,.083,.086,.016,FLAX,False,9)
piece("WellYoke")

# A rope-bound pell with a practice shield. No weapon, functional
# workstation, or new target for combat is placed in the simulation.
for age in range(4):
    rod((0,0,0),(0,1.34,0),.085,WALNUT,.068,n=8)
    for sign in [-1,1]:
        rod((0,.19,0),(sign*.28,.039,-.202),.038,OAK,n=5)
        rod((0,.16,0),(0,.035,.231*sign),.035,OAK,n=5)
    for i in range(6):
        band(0,1.06+i*.041,0,.077,.022,FLAX,False,8)
    if age<3:
        peg(0,.626,.033,.308,.085,RUSH if age==0 else RED if age==2 else EARTH,12)
        band(0,.626,.094,.291,.022,WALNUT if age==0 else BRASS,True)
        peg(0,.626,.116,.077,.068,OAK if age==0 else BRASS if age==1 else IRON)
        if age>0:
            for j in range(8):
                a=j*pi/4
                peg(.228*cos(a),.626+.228*sin(a),.106,.02,.025,BRASS,6)
    else:
        prism([(-.27,.981),(.27,.981),(.238,.529),(.128,.376),(0,.306),(-.128,.376),
               (-.238,.529)],.036,.12,WALNUT)
        prism([(-.238,.95),(.238,.95),(.21,.552),(.108,.403),(0,.344),(-.108,.403),
               (-.21,.552)],.115,.139,TEAL)
        prism([(-.215,.684),(0,.85),(.215,.684),(.209,.604),(0,.771),(-.209,.604)],.139,.152,CHALK)
        peg(0,.531,.133,.066,.044,BRASS,8)
    piece("TrainingPost"+str(age))

# Low bench for a small gathering. Keep small spaces and teaching yards
# usable even where there is no room for an entire workstation.
for sign in [-1,1]:
    block(sign*.412,.19,0,.113,.38,.312,WALNUT,.018)
    block(sign*.412,.334,0,.162,.062,.357,CEDAR,.01)
block(0,.169,0,.95,.077,.062,OAK,.011)
for z in [-.093,.093]:
    block(0,.408,z,1.14,.074,.183,OAK if z>0 else CEDAR,.018)
    for sign in (-1,1):
        rod((sign*.412,.444,z),(sign*.412,.453,z),.014,WALNUT,n=5)
piece("SchoolBench")

section("14  Street doors")
# Broad uprights, battens and mortised rails. The porch-facing side
# is the -Z face after the leaf is folded against the wall.
for name,body,stile in [("RebatedCedar",CEDAR,WALNUT),("Cinnabar",RED,WALNUT),
                        ("Cypress",TEAL,OAK),("Linenfold",OAK,WALNUT)]:
    block(0,0,.009,.982,.976,.022,WALNUT)
    for sign in (-1,1):
        block(sign*.444,0,-.014,.112,1,.088,stile,.008)
        block(0,sign*.453,-.019,.789,.093,.076,stile,.01)
        block(0,sign*.331,.028,.954,.054,.037,body,.007)
        for t in [-.45,0,.45]:
            peg(sign*.45,t,-.053,.017,-.022,OAK if name=="RebatedCedar" else BRASS)
    block(0,-.051,-.017,.818,.085,.084,stile,.007)
    for y,h in [(-.25,.32),(.201,.423)]:
        if name=="Linenfold":
            for sign in (-1,1):
                # Alternating flutes model folded cloth carved in oak.
                x=sign*.191
                pleat=[(x+u*.036,-.018-.036*cos(pi*u/2)**2) for u in range(-5,6)]
                pleat.extend([(x+.18,.011),(x-.18,.011)])
                sweep([[(px,py,pz) for px,pz in pleat] for py in (y-h*.5,y+h*.5)],body)
            block(0,y,-.021,.031,h,.08,stile)
        else:
            block(0,y,-.003,.794,h,.043,body)
            # Stepped recessed panels with moulded shoulders.
            for sign in [-1,1]:
                block(sign*.36,y,-.031,.057,h,.027,body,.008)
                block(0,y+sign*(h*.5-.014),-.032,.664,.029,.03,body,.008)
            if name=="Cinnabar":
                for sign in [-1,1]:
                    block(sign*.297,y,-.028,.018,h-.082,.012,EARTH)
                    block(0,y+sign*(h*.5-.04),-.028,.609,.013,.012,EARTH)
            elif name=="RebatedCedar":
                for sign in [-1,1]:
                    block(.126*sign,y,-.028,.021,h-.025,.01,OAK)
    piece(name)

# Roman bronze discs and a plain reinforcement strap use the pivot end.
prism([(-.22,-.045),(-.116,-.032),(.147,-.028),(.21,0),
       (.147,.028),(-.116,.032),(-.22,.045)],-.01,.01,EARTH)
for x in [-.159,-.031,.097]:
    peg(x,0,.009,.019,.017,BRASS,8)
piece("PivotBand")
peg(0,0,0,.111,.011,EARTH,12)
band(0,0,.014,.1,.011,BRASS,True)
peg(0,0,.006,.064,.043,BRASS,10)
for j in range(8):
    a=j*pi/4
    peg(.081*cos(a),.081*sin(a),.009,.008,.013,BRASS,5)
piece("BossPlate")

# Paired forged scrolls outside a narrow medieval strap.
block(-.048,0,0,.397,.036,.023,IRON,.003)
for y in [-.023,.023]:
    rod((-.232,0,0),(-.232,y*3,0),.017,IRON,n=6)
    pts=[(.017,0,.0),(.086,y*2,.0),(.145,y*3,.0),
         (.193,y*2,.0),(.186,y,.0),(.157,y*.79,0)]
    for a,b in zip(pts,pts[1:]):
        rod(a,b,.012,IRON,n=5)
for x in [-.168,-.072,.022,.111]:
    peg(x,0,.009,.013,.019,ZINC,6)
piece("ScrollHinge")

section("15  Pits, windlasses and sorting floors")


def fracture(x, y, z, w, h, d, tile, seed):
    """Broken stone with a flattish bedding plane and uneven working face."""
    n = 6
    phase = .66 * seed
    rows = []
    for level, scale in [(0, .87), (.39, 1.), (1., .71)]:
        ring = []
        for i in range(n):
            a = i*2*pi/n + phase
            r = scale*(.464 + .036*sin(1.63*i + seed + level))
            ring.append((x + w*(r*cos(a) + .061*level*cos(phase)),
                         y + h*level, z + d*(r*sin(a) - .066*level)))
        rows.append(ring)
    sweep(rows, tile)


# Wooden windlass over a cribbed shaft. The near rim and the open space
# between the uprights remain visible from a street-level camera.
block(0, .073, 0, 2.67, .106, 1.77, IRON)
for i in range(3):
    y = .09 + .165*i
    for s in (-1, 1):
        block(s*1.29, y, 0, .18, .16, 1.96, OAK, .02)
        block(0, y, s*.915, 2.42, .16, .15, WALNUT if i == 0 else CEDAR, .018)
for s in (-1, 1):
    x = s*1.45
    block(x, 1.035, 0, .22, 2.07, .29, WALNUT, .025)
    block(x, 1.98, 0, .26, .08, .33, IRON, .02)
    block(x, .12, 0, .39, .24, 2.18, OAK, .03)
    for side in (-1, 1):
        rod((x,.18,side*.95), (x,1.52,side*.10), .119, CEDAR, .094, 5)
        peg(x, .15, side*1.08, .048, side*.05, IRON)
    peg(x, 1.45, .133, .052, .043, IRON)
    rod((s*1.11,1.78,0), (s*1.21,1.78,0), .21, IRON, n=10)
rod((-1.75,1.78,0), (1.79,1.78,0), .15, OAK, n=12)
for i in range(12):
    x = -.48 + i*.064
    rod((x,1.78,0), (x+.055,1.78,0), .177, RUSH if i%3 else EARTH, n=10)
rod((.243,1.79,.15), (.243,.95,.15), .026, RUSH)
for s in (-1, 1):
    rod((.243,.98,.15),(.243+s*.244,.81,.15), .017, IRON)
rod((.243,.472,.15), (.243,.83,.15), .20, CEDAR, .245, 10)
for y, r in [(.51,.21),(.79,.24)]:
    band(.243, y, .15, r, .023, IRON)
rod((1.74,1.78,0), (1.74,1.34,.33), .056, IRON)
rod((1.69,1.34,.33), (2.03,1.34,.33), .051, CEDAR, .069)
for x in (-.99, -.56):
    rod((x,.13,.22), (x,.96,.79), .045, OAK)
for i in range(4):
    y = .29 + .20*i
    z = .33 + .137*i
    rod((-1.03,y,z), (-.52,y,z), .031, CEDAR)
piece("PitWindlass")

# Hand-sorted concentrate in shallow timber trays, before smelting.
for name, stone, vein in [
        ("Ironstone", EARTH, TERRACOTTA), ("Cassiterite", IRON, GRANITE),
        ("Copperstone", GRANITE, VERDIGRIS), ("GemGravel", GRANITE, TEAL),
        ("Saltpetre", EARTH, CHALK), ("PitCoal", IRON, IRON)]:
    block(0,.044,0,.92,.088,.72,WALNUT)
    for s in (-1,1):
        block(s*.443,.113,0,.045,.18,.72,OAK,.01)
        block(0,.113,s*.336,.841,.18,.045,CEDAR,.012)
        for x in (-.378,.378):
            peg(x,.121,s*.354,.018,s*.023,IRON,6)
    for i in range(20):
        x, z = (i%5-2)*.15, (i//5-1.5)*.136
        h = .12 + .15*cos(x*3)*cos(z*4) + .059*sin(10*i)
        fracture(x,.08,z,.218,h,.184,vein if i%3 == 0 else stone,i)
    piece(name)

for name, rock, seam, rubble in [
        ("SplitLedge", GRANITE, LIMESTONE, GRANITE),
        ("ClayBank", EARTH, TERRACOTTA, EARTH)]:
    for i in range(4):
        x = i - 1.55
        y = 0.
        for course in range(3 if i in (1,2) else 2):
            height = .57 + .11*cos(1.7*i + course)
            fracture(x, y, -.21-course*.165, 1.73, height,
                     1.69, rock if course != 1 else seam, i+course)
            y += height*.91
    for i in range(15):
        fracture(1.93*sin(3.43*i), 0, .76+.35*cos(9.2*i), .44+.19*sin(i),
                 .26+.16*cos(i*2), .48, rubble if i%4 else seam, i)
    if name == "SplitLedge":
        block(-.36,.225,.84,1.28,.45,.6,LIMESTONE,.03)
        for i in range(5):
            block(-.83+i*.23,.47,.86,.046,.16,.106,IRON,.008)
    else:
        for i in range(3):
            block(.65+i*.28,.14,.94,.25,.28,.46,TERRACOTTA,.025)
    piece(name)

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
