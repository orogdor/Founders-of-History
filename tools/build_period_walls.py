"""Model 7 m curtains and overview silhouettes in Blender. See docs/WALL_CONSTRUCTION.md.
Run blender -b --factory-startup --python-exit-code 1 --python tools/build_period_walls.py -- /tmp/walls
Optional extra argument: --save to retain an editable Blender library.
Coordinates in the drafting routines are X, up, inward. Dimensions are metres.
"""
import bpy
import random
import sys
from pathlib import Path
import numpy as np
from math import sin, cos, tau, pi
from mathutils import Vector as V

options = sys.argv[sys.argv.index('--')+1:]
out = Path(options[0])
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = random.Random()
u = rng.uniform
# Material channels shared with period_wall.gdshader. All colour mixing is
# baked per corner to keep a complete curtain to one surface.
ROCK, LONG, POST, BOARD, CLAY, SOIL, LIME, METAL, CORD = range(9)
palette = {
    'field': ('b3a389',ROCK), 'chip': ('ab9073',ROCK), 'gap': ('716455',ROCK),
    'ashlar': ('c6ba9e',ROCK), 'cap': ('d8c8a9',ROCK), 'lime': ('e5dac0',LIME),
    'granite': ('a49987',ROCK), 'slate': ('777168',ROCK), 'tile': ('b55535',CLAY),
    'brick': ('99583f',CLAY), 'earth': ('816343',SOIL), 'sod': ('737343',SOIL),
    'bark': ('875338',POST), 'sap': ('bb8050',POST), 'oak': ('965c37',POST),
    'hewn': ('9b6946',LONG), 'beam': ('72432a',LONG), 'plank': ('aa7849',BOARD),
    'rope': ('c49b62',CORD), 'withe': ('925b30',CORD), 'peg': ('5c3a23',LONG),
    'iron': ('464344',METAL), 'steel': ('737c7c',METAL), 'rust': ('724333',METAL),
    'crete': ('ada99c',LIME), 'joint': ('474338',LIME), 'sand': ('9b875d',SOIL)
}
rgb = {k:tuple(bytes.fromhex(c))+(m,) for k,(c,m) in palette.items()}
X,Y,Z = V((1,0,0)),V((0,1,0)),V((0,0,1))


def face(points, mat, outward, light=1.0, shade=None):
    a,b,c = (V(p) for p in points[:3])
    flip = (b-a).cross(c-a).dot(V(outward)) < 0
    base = len(verts)
    col = rgb[mat]
    for i, p in enumerate(points):
        # Blender Z up, Y north. The casting shadow on the return of a
        # dressed block is part of the paint, not a second hidden face.
        verts.append((p[0],-p[2],p[1]))
        f = light * (shade[i] if shade else 1.)
        colors.append((*[min(255,round(v*f)) for v in col[:3]],col[3]))
    order = tuple(range(base,base+len(points)))
    faces.append(order[::-1] if flip else order)
    stages.append(stage)


def box(center, dims, mat, gain=1., bevel=0., basis=(X,Y,Z)):
    origin=V(center)
    hx,hy,hz=(.5*a for a in dims)
    dx,dy,dz=basis
    b=min(hx*.6,hy*.6,hz*.6,bevel) if not far else 0
    # Chamfer all long edges. The local X axis follows the timber.
    rect=[(-hy,-hz),(hy,-hz),(hy,hz),(-hy,hz)]
    if b:
        rect=[(-hy+b,-hz),(hy-b,-hz),(hy,-hz+b),(hy,hz-b),
              (hy-b,hz),(-hy+b,hz),(-hy,hz-b),(-hy,-hz+b)]
    p=[origin+dy*y+dz*z for y,z in rect]
    a=[t-dx*hx for t in p]
    c=[t+dx*hx for t in p]
    face(a,mat,-dx,gain*.91)
    face(c,mat,dx,gain*.91)
    for j in range(len(p)):
        n=(p[j-1]+p[j])*.5-origin
        face([a[j-1],a[j],c[j],c[j-1]],mat,n,gain*(1+.085*n.normalized().y))


def brace(p,q,w,d,mat='beam'):
    p,q=V(p),V(q)
    v=(q-p).normalized()
    n=v.cross(Y if abs(v.y)<.9 else X).normalized()
    box((p+q)*.5,((p-q).length,w,d),mat,u(.9,1.04),.016,(v,n,n.cross(v)))


def tube(p,q,r,mat,n=7,top=1.,gain=1.,caps=True):
    p,q=V(p),V(q)
    v=(q-p).normalized()
    s=v.cross(X if abs(v.x)<.94 else Y).normalized()
    t=v.cross(s)
    offsets=[(s*cos(i*tau/n)+t*sin(i*tau/n))*r for i in range(n)]
    a=[p+f for f in offsets]
    b=[q+f*top for f in offsets]
    for j in range(n):
        face([a[j-1],a[j],b[j],b[j-1]],mat,offsets[j]+offsets[j-1],gain)
    if caps:
        face(a,mat,-v,gain*.88)
        face(b,mat,v,gain)


def block(x,y,z,w,h,d,mat,gain=1.,bevel=.014):
    box((x,y,z),(w,h,d),mat,gain,bevel)


def part(i):
    global stage
    stage=i


def weights(count, variation=.2):
    sizes=[u(1-variation,1+variation) for _ in range(count)]
    total=sum(sizes)
    a=-3.5
    for v in sizes:
        b=a+7*v/total
        yield a,b
        a=b


def deck(y,wood=False):
    part(2)
    if far:
        block(0,y-.09,.13 if wood else 0.,7,.18,1.82 if wood else 2.08,'hewn' if wood else 'ashlar')
        return
    block(0,y-.15,.13 if wood else 0.,7,.1,1.79 if wood else 2.01,'beam' if wood else 'gap')
    for row in range(1 if wood else 2):
        for a,b in weights(26 if wood else 8,.16):
            z=.13 if wood else (row-.5)*1.046
            block((a+b)*.5,y-.064,z,b-a-.008,.128,1.82 if wood else 1.04,
                  'plank' if wood else 'ashlar',u(.8,1.04),.009)
            if wood:
                for side in (-1,1):
                    tube(((a+b)*.5,y-.005,.69*side),((a+b)*.5,y+.008,.69*side),
                         .021,'peg',6)


def lash(x,y,z,r,metal=False):
    # Wound lashings, or forged hoops on sawn stock. A knot on the city side.
    if metal:
        tube((x,y-.051,z),(x,y+.051,z),r+.012,'iron',12)
        tube((x,y,z+r),(x,y,z+r+.037),.026,'steel',6,.79)
        return
    for j in range(3):
        at=y+(j-1)*.025
        tube((x,at-.012,z),(x,at+.012,z),r+.013,'rope',12,1.,.91+.06*j,False)
    tube((x-.04,y-.055,z+r),(x+.028,y+.044,z+r),.024,'withe',6)


def stake(x,z,r,high,period):
    n=4 if far else 14
    path=[(-.54,1.),(high-.31,.94),(high,.075)] if far else [
        (-.54,1.04),(.13,1.025),(.37,1.),(high*.56,.975),
        (high-.41,.949),(high-.31,.935),(high-.14,.51),(high,.052)]
    directions=[V((sin(tau*j/n),0,cos(tau*j/n)))*r*u(.963,1.035) for j in range(n)]
    skew=V((u(-.039,.039),0,u(-.04,.04)))
    strips=[u(.86,1.1) for _ in directions]
    tone=u(.87,1.12)
    last=None
    # Hew the end with alternating axe cuts. The sharpened end is slightly
    # off-centre, and each pole has a different cut length.
    apex=V((sin(113*x)*r*.23,0,cos(32*x)*r*.15))
    for k,(at,scale) in enumerate(path):
        ring=[V((x,at,z))+p*scale+skew*(at/high) for p in directions]
        if not far and k>=5:
            for j,v in enumerate(ring):
                v+=(1.-scale)*apex
                if k==5:v.y+=.067*sin(113*x)+.027*cos(j*2.7+x)
                if k==6:v.y+=.023*sin(113*x)+.014*sin(j+x)
        if last:
            for j in range(n):
                tip=at>high-.3
                mat='sap' if tip else 'bark' if period==0 else 'oak'
                shade=.72 if at<.25 else .89 if at<.5 else 1.
                face([last[j-1],last[j],ring[j],ring[j-1]],mat,
                     directions[j]+directions[j-1],tone*strips[j]*shade)
        last=ring
    face(last,'sap',Y,tone)
    if far:return
    # Split bark, sawn-off branch scars and peeled sapwood beneath the point.
    for sign in (-1,1):
        for j in range(3 if period==0 else 2):
            h=u(.23,high-.48)
            t=V((x,h,z+sign*r*.97))+skew*(h/high)
            w=u(.013,.031)
            a=t+X*u(-.045,.045)
            face([a-X*w,a+Y*u(.09,.32),a+X*w,a-Y*u(.11,.26)],
                 'sap' if j==0 else 'peg',Z*sign,.88)
        h=u(.68,high-.4)
        t=V((x,h,z))+skew*(h/high)
        tube(t+Z*(sign*r*.83),t+Z*(sign*(r+.028)),.042,'bark',8,.74)
        if period==0:
            tube(t+Z*(sign*(r+.02)),t+Z*(sign*(r+.032)),.023,'sap',7)


def timber(period,tier):
    y=[2.4,4.3,0.][tier]
    small=tier==2
    high=tier==1
    z=-.57 if small else -.82
    count=[23,21,30][tier]
    spacing=7./count
    r=spacing*.519
    top=1.71 if small else y+(1.33 if high else 1.03)
    part(0)
    block(0,-.17,z,7,.39,r*1.95,'earth')
    if not far:
        for i in range(28):
            x=-3.375+.25*i
            block(x,.039,z-r,.237,u(.09,.24),.135,'chip',u(.65,.94),.03)
    if not small:
        for x in (-3.22,-1.62,0,1.62,3.22):
            tube((x,-.42,.82),(x,y-.24,.82),.128,'oak',5 if far else 11)
            if not far:
                block(x,.04,.82,.39,.22,.41,'slate',1,.04)
                lash(x,y-.51,.82,.133,period==2)
    part(1)
    for i in range(count):
        x=(i+.5)*spacing-3.5
        stake(x,z,r,top+u(-.122,.122),period)
    part(2)
    rails=[.35,1.18] if small else [.52,y-.34]
    if high:rails.insert(1,2.14)
    for h in rails:
        block(0,h,z+r+.049,7,.156,.129,'hewn',1,.022)
    if not small:
        for x in (-3.22,-1.62,0,1.62,3.22):
            block(x,y-.224,.13,.187,.18,1.84,'beam')
            if not far:
                brace((x,y-1.42,z+.15),(x,y-.33,.74),.141,.135)
                if period>0:brace((x,y-1.28,.82),(x,y-.32,-.33),.096,.092)
        block(0,y-.354,.82,7,.21,.23,'beam')
        deck(y,True)
    part(3)
    if far:
        block(0,top-.58,z+.113,7,.109,.126,'beam')
        return
    for j in range(count):
        x=(j+.5)*spacing-3.5
        for h in rails:
            if period<2:
                for s in (-.032,.032):
                    tube((x+s,h-.127,z+r*.67),(x-s,h-.07,z+r+.126),.017,'rope')
                    tube((x-s,h-.07,z+r+.126),(x+s,h+.07,z+r+.126),.017,'rope')
                    tube((x+s,h+.07,z+r+.126),(x-s,h+.13,z+r*.67),.017,'rope')
            else:
                block(x,h,z+r+.12,.086,.14,.017,'iron')
                tube((x,h,z+r+.121),(x,h,z+r+.158),.028,'steel',8,.83)
            # Narrow exterior bindings leave no climbable horizontal beam.
            if j%2==0:lash(x,h+.014,z,r,period==2)
        if period==2:
            for h in [top-.51,.22]:
                lash(x,h,z,r*.97,True)
    if small:
        # Split hazel rods woven between upright stakes.
        for row in range(4):
            h=.68+.058*row
            for j in range(count):
                x=(j+.5)*spacing-3.5
                t=1 if (j+row)%2 else -1
                tube((x-spacing*.5,h,z+r+.051),(x,h,z+r+.05+t*.033),
                     .025,'withe',6,1.,1.,False)
                tube((x,h,z+r+.05+t*.033),(x+spacing*.5,h,z+r+.051),
                     .025,'withe',6,1.,1.,False)
    elif period>0:
        for i in range(4):
            x=(i-2)*1.61
            brace((x,.36,.83),(x+1.61,y-.49,.83),.097,.136)
            if high:brace((x+1.61,.36,.83),(x,y-.49,.83),.095,.14)


def battered_core(y,bottom,top,mat):
    # Closed end faces remain visible at breaches and construction joints.
    for sign in (-1,1):
        a,b=sign*bottom,sign*top
        face([(-3.5,-.52,a),(3.5,-.52,a),(3.5,y,b),(-3.5,y,b)],mat,
             Z*sign,1.,[.67,.67,1.,1.])
        x=3.5*sign
        face([(x,-.52,-bottom),(x,-.52,bottom),(x,y,top),(x,y,-top)],mat,X*sign)
    face([(-3.5,y,-top),(3.5,y,-top),(3.5,y,top),(-3.5,y,top)],mat,Y)


def stone(x,y,z,sign,w,h,d,mat,ragged=0.,slope=0.,splits=1):
    # A lip, flaked edge and irregular ridged face, all terminating against
    # the recessed core. No back polygons trapped between the two leaves.
    gain=u(.895,1.046)
    cut=.025+ragged*u(.165,.405)
    shape=[(-1+cut,-1),(1-cut,-1),(1,-1+cut),(1,1-cut),
           (1-cut,1),(-1+cut,1),(-1,1-cut),(-1,-1+cut)]
    tilt=rng.uniform(-.135,.135)*ragged**2
    skew=rng.uniform(-.21,.21)*ragged**2
    rim=[]
    for j,(a,b) in enumerate(shape):
        ax,by=shape[j-1]
        for k in range(splits if j%2 else 1):
            t=(k+1)/splits if j%2 else 1.
            dx=(ax+(a-ax)*t)*w*.5
            dy=(by+(b-by)*t)*h*.5
            drift=dy*skew
            if abs(x+dx+drift)>3.495:drift=0.
            rim.append((dx*(1-u(0,.11)*ragged)+drift,dy*(1-u(0,.12)*ragged)+dx*tilt))
    rings=[(1.,-.033,.58),(.984,d*.73,.94),(.933,d,1.)]
    if ragged>.6:
        rings=[(1.,-.03,.55),(.988,d*.56,.83),(.95,d*.84,.98),(.838,d*.955,1.),
               (.574,d,1.),(.278,d*1.015,1.)]
    prev=[]
    for scale,depth,brightness in rings:
        nxt=[]
        for a,b in rim:
            noise=ragged*min(.013,d*.15)
            dy=b*scale
            nxt.append(V((x+a*scale,y+dy,z+sign*(depth-slope*dy+u(-noise,noise)))))
        if prev:
            for j in range(len(nxt)):
                outside=V((nxt[j-1].x+nxt[j].x-2*x,nxt[j-1].y+nxt[j].y-2*y,sign*.15))
                face([prev[j-1],prev[j],nxt[j]],mat,outside,gain*brightness,[.956,.956,1.])
                face([prev[j-1],nxt[j],nxt[j-1]],mat,outside,gain*brightness,[.956,1.,1.])
        prev=nxt
    center=V((x,y,z+sign*d*1.025))
    for j in range(len(prev)):
        face([prev[j-1],prev[j],center],mat,sign*Z,gain)


def monument(y,strong):
    # Late Bronze Age, Argolid. Broad dry-laid walls with unworked packing
    # between boulders and a simple breastwork instead of later crenels.
    part(0)
    block(0,-.18,0,7,.55,2.1,'gap')
    part(1)
    battered_core(y-.12,.995,.86,'gap')
    if not far:
        rows=round(y/.79)
        for side in (-1,1):
            # Unequal bedding planes; gaps between large stones are pinned
            # with small wedges. Keep end stones flush with the module.
            last=-.18
            for row in range(rows):
                upper=(row+1)*(y-.14)/rows+(u(-.116,.116) if row<rows-1 else 0)
                h=upper-last
                cy=last+h*.5
                z=side*(.995-.135*(cy+.52)/(y+.4))
                for a,b in weights(6 if row%2 else 5,.42):
                    w=b-a
                    stone((a+b)*.5,cy,z,side,w-.031,h-.008,u(.132,.162),
                          rng.choice(['field','field','ashlar','granite']),1.,.135/y,6)
                    for j in range(4):
                        t=(j+.5)/4
                        stone(a+w*t,last+u(-.02,.04),z+side*u(.048,.084),side,w*u(.204,.261),u(.076,.166),
                              .041,'chip',.45)
                    for j in range(3):
                        stone(b-.05,last+(j+.53)*h/3,z+side*.055,side,u(.075,.118),
                              u(.15,.26),.05,'chip',.51)
                last=upper
    deck(y)
    part(3)
    block(0,y+.404,-.85,7,.83,.393,'gap' if not far else 'field')
    if not far:
        for i in range(2):
            for a,b in weights(9+i):
                for s in (-1,1):
                    stone((a+b)*.5,y+.21+i*.416,-.85+s*.196,s,b-a-.008,.415,.066,
                          'field',.93,0,2)
    for a,b in weights(3 if far else 11):
        block((a+b)*.5,y+.916,-.85,b-a-.006,.192,.543,'ashlar',u(.8,1.04),.038)
    if strong:
        for i in range(5):
            block(-2.8+1.4*i,y-.23,-.979,.23,.22,.306,'hewn')


def bond(y,rows,count,mat,bottom,top,side,variation=.2):
    slope=(bottom-top)/(y+.52)
    h=(y+.13)/rows
    for i in range(rows):
        cy=(i+.5)*h-.13
        z=side*(bottom-slope*(cy+.52))
        for a,b in weights(count+i%2,variation):
            stone((a+b)*.5,cy,z,side,b-a-.014,h-.014,u(.039,.071),mat,.27,slope)


def course(y,z,h,d,count,mat):
    if far:
        block(0,y,z,7,h,d,mat)
    else:
        for a,b in weights(count,.08):
            block((a+b)*.5,y,z,b-a-.009,h,d,mat,u(.87,1.06),.016)


def roman(y,strong):
    # Romano-British curtain. Small coursed facing, burnt tile levelling
    # bands and saddle capstones. No medieval arrow loops or corbels.
    part(0)
    block(0,-.22,0,7,.79,2.12,'gap')
    part(1)
    battered_core(y-.12,.975,.921,'gap' if not far else 'ashlar')
    for s in (-1,1):
        if not far:bond(y-.115,round(y/.24),15,'ashlar',.975,.921,s,.16)
        for band in range(1,4 if strong else 3):
            cy=band*(y-.15)/(4 if strong else 3)
            z=s*(1.025-.054*cy/y)
            if far:
                if s<0:block(0,cy,z,7,.127,.069,"tile")
            else:
                for dy in [-.044,.044]:
                    course(cy+dy,z,.079,.096,17 if dy<0 else 16,'tile')
        if far and s>0:continue
        course(.178,1.005*s,.255,.145,10,'granite')
        if not far:course(y-.274,.951*s,.17,.19,11,"cap")
    deck(y)
    part(3)
    block(0,y+.31,-.85,7,.625,.405,'ashlar')
    course(y+.615,-.85,.103,.51,12,'cap')
    for i in range(5):
        x=-2.8+1.4*i
        block(x,y+.92,-.85,.819,.59,.429,'lime',u(.9,1.0))
        if far:
            block(x,y+1.25,-.85,.893,.121,.547,"cap")
            continue
        for sign in (-1,1):
            angle=sign*.29
            box((x,y+1.25,-.85+sign*.122),(.893,.112,.274),'cap',1.,.016,
                (X,V((0,cos(angle),sin(angle))),V((0,-sin(angle),cos(angle)))))


def medieval(y,strong):
    part(0)
    block(0,-.16,0,7,.716,2.13,'slate')
    part(1)
    battered_core(y-.12,.99,.875,'gap' if not far else 'granite')
    for s in [-1,1]:
        if not far:bond(y-.11,round(y/.35),10,'granite',.99,.875,s,.37)
        course(.24,1.014*s,.22,.15,9,'ashlar')
        course(y-.256,.917*s,.168,.235,9,'ashlar')
        if strong:course(.384*y,.959*s,.156,.186,11,'ashlar')
    if not far:
        for i in range(10):
            x=-3.15+.7*i
            for j in range(3 if strong else 2):
                block(x,y-.423-.175*j,-1.03+.048*j,.246-.026*j,.19,
                      .393-.06*j,'ashlar',.9,.024)
            # Projecting stone rainwater spouts below the wall walk.
            if i%5==1:
                block(x,y-.19,-1.138,.19,.12,.429,'slate')
                for s in (-1,1):block(x+s*.11,y-.146,-1.138,.053,.18,.429,'cap')
    deck(y)
    part(3)
    # Built jambs form a real cross-loop with a splayed reveal on the city side.
    block(0,y+.26,-.906,7,.53,.42,'granite')
    course(y+.524,-.906,.089,.51,12,'cap')
    for i in range(4):
        x=-2.625+i*1.75
        if far:
            block(x,y+.99,-.906,1.015,.867,.43,'granite')
        else:
            for sign in [-1,1]:
                for j,(low,high,slit) in enumerate([(.56,.72,.036),(.73,.91,.036),
                                                     (.91,.987,.166),(.987,1.213,.036)]):
                    a,b=slit,.51
                    cy=y+(low+high)*.5
                    block(x+sign*(a+b)*.5,cy,-1.016,b-a,high-low-.004,.22,'ashlar',
                          u(.87,1.01),.011)
                    block(x+sign*(.353+slit*.5),cy,-.797,.317-slit,
                          high-low-.004,.219,'granite',.96,.008)
            block(x,y+1.311,-.906,1.028,.187,.435,'ashlar',1.,.021)
            for s in (-1,1):
                for j in range(2):
                    for k in range(3):
                        stone(x+(k-1)*.579,y+.128+j*.25,-.906+s*.208,s,.562,.24,
                              .045,'granite',.18)
        block(x,y+1.461,-.906,1.129,.149,.551,'cap',1.,.024)


def artillery(y,strong):
    # Early modern scarp, projecting stringcourse (cordon), turf crest and
    # a flared opening. Only a section of a bastion, never a miniature castle.
    part(0)
    block(0,-.224,0,7,.68,2.1,'granite')
    part(1)
    battered_core(y-.089,.99,.745,'earth')
    if not far:
        bond(y-.216,round(y/.319),11,'brick' if strong else 'ashlar',.99,.745,-1,.1)
        bond(y-.25,round(y/.42),9,'earth',.99,.745,1)
    else:
        face([(-3.5,-.35,-1.),(3.5,-.35,-1.),(3.5,y,-.76),(-3.5,y,-.76)],
             'brick' if strong else 'ashlar',-Z)
    for s in [-1,1]:
        course(.085,.982*s,.156,.141,9,'slate')
        course(y-.19,.832*s,.203,.297,8,'ashlar')
    tube((-3.5,y-.137,-.97),(3.5,y-.137,-.97),.099,'cap',5 if far else 12)
    part(2)
    block(0,y-.06,0,7,.12,2.03,'earth')
    if not far:
        for i in range(24):
            block(-3.353+i*.2916,y-.037,-.106,.281,.082,1.34,'plank',u(.8,1.01))
    part(3)
    count=2 if strong else 1
    step=7/count
    block(0,y+.171,-.798,7,.356,.586,'earth')
    course(y+.325,-.794,.093,.624,11,'granite')
    for j in range(count):
        cx=-3.5+(j+.5)*step
        for sign in (-1,1):
            # The gun opening widens to the field, its cheeks are retained
            # by stone and the turf slopes downward to drain off rain.
            x=cx+sign*step*.5
            p=cx+sign*.835
            q=cx+sign*.403
            a,b,c,d=V((p,y+.34,-1.092)),V((q,y+.34,-.503)),V((x,y+.34,-.503)),V((x,y+.34,-1.092))
            cap=[v+Y*rise for v,rise in zip((a,b,c,d),(.52,.793,.793,.52))]
            for i,n in enumerate([X*sign,Z,-X*sign,-Z]):
                face([(a,b,c,d)[i-1],(a,b,c,d)[i],cap[i],cap[i-1]],
                     'earth' if i!=1 else 'ashlar',n,.92)
            face(cap,'sod',Y,1.)
            if not far:
                for i in range(3):
                    brace(a+Y*(.109+i*.17),b+Y*(.126+i*.223),.117,.12,'granite')
                for i in range(7):
                    tx=p+(x-p)*(i+.5)/7
                    block(tx,y+.843,-1.07,abs(p-x)/7-.006,.103,.119,'sod',u(.81,1.04))


def industrial(y,strong):
    # Nineteenth-century brick revetment with cut-stone dressings,
    # iron tie-plates and a grassy parapet. Concrete crown on the later type.
    part(0)
    block(0,-.173,0,7,.587,2.138,'granite')
    part(1)
    battered_core(y-.12,.99,.836,'earth')
    if not far:
        bond(y-.152,round(y/.133),24,'brick',.99,.836,-1,.025)
        bond(y-.148,round(y/.27),11,'granite',.99,.836,1,.059)
    else:
        face([(-3.5,-.47,-1.),(3.5,-.47,-1.),(3.5,y,-.845),(-3.5,y,-.845)],'brick',-Z)
    if not (far and strong):course(.154,-.998,.234,.173,12,'granite')
    for i in range(4):
        x=-2.625+i*1.75
        block(x,y*.47,-.983,.268,y*.956,.204,'brick')
        if not far or not strong:block(x,y-.145,-.977,.317,.168,.251,'cap')
        if not far:
            for h in [.352,.702]:
                block(x,h*y,-1.09,.177,.168,.022,'iron',.95,.008)
                tube((x,h*y,-1.096),(x,h*y,-1.144),.036,'rust',6,.79)
            # Drain mouths between the buttresses
            xx=x+.57
            block(xx,.367,-1.031,.252,.14,.046,'joint')
            block(xx,.476,-1.057,.36,.078,.115,'ashlar')
            for j in range(-2,3):
                tube((xx+.045*j,.29,-1.06),(xx+.045*j,.448,-1.06),.009,'iron',5)
    part(2)
    block(0,y-.072,0,7,.146,2.042,'earth')
    course(y-.066,-.921,.239,.279,13,'ashlar')
    part(3)
    block(0,y+.305,-.821,7,.61,.486,'crete' if strong else 'earth')
    course(y+.64,-.825,.14,.539,10,'crete' if strong else 'sod')
    if strong:
        if far:block(0,y+1.129,-.821,7,.155,.527,"crete")
        for i in range(5):
            x=-2.8+1.4*i
            block(x,y+.897,-.821,1.004,.443,.473,'crete',1.,.04)
            if not far:block(x,y+1.129,-.821,1.4,.155,.527,'crete',.95,.027)
    elif not far:
        for a,b in weights(26):
            block((a+b)*.5,y+.701,-.824,b-a-.005,u(.119,.215),.52,'sod',u(.8,1.12),.026)


def modern(y,strong):
    # Precast retaining slabs, haunches, tie sockets and anti-climb wire.
    # No combat mechanics depend on the decorative wire.
    part(0)
    block(0,-.185,0,7,.721,2.075,'crete')
    part(1)
    block(0,y*.5,0,7,y,1.746,'joint')
    for i in range(5):
        cx=(i-2)*1.4
        for side in (-1,1):
            block(cx,y*.5,side*.901,1.385,y,.115,'crete',u(.88,1.09),.021)
            if not far:
                for col in [-.516,.516]:
                    for row in [.176,.417,.641,.892]:
                        h=y*row
                        tube((cx+col,h,side*.954),(cx+col,h,side*.965),.022,'joint',8,.93)
                for dy in [.326,.771]:
                    block(cx,y*dy,side*.959,1.359,.013,.008,'slate')
        if strong:
            block(cx,y*.5,-1.015,.204,y,.186,'crete',.9,.032)
    part(2)
    block(0,y-.071,0,7,.142,2.07,'crete',1.,.021)
    course(y+.367,-.884,.734,.362,5,'crete')
    part(3)
    for i in range(5):
        x=-2.8+1.4*i
        if not far:block(x,y+.766,-.896,.225,.079,.253,'iron')
        tube((x,y+.74,-.896),(x,y+1.42,-1.09),.037,'steel',5 if far else 9)
        if not far:
            for dx in [-.081,.081]:
                tube((x+dx,y+.79,-.903),(x+dx,y+.836,-.903),.021,'iron',6)
    for j in range(2 if far else 4):
        dy=j*(.329 if far else .11)
        tube((-3.5,y+.995+dy,-.967-dy*.31),(3.5,y+.995+dy,-.967-dy*.31),
             .017 if far else .009,'iron',4 if far else 6)
        if not far:
            for k in range(30):
                p=V((-3.385+k*.2333,y+.995+dy,-.967-dy*.31))
                for side in (-1,1):
                    delta=V((.031,side*.033,.013))
                    tube(p-delta,p+delta,.0065,'steel',4,.68,1.,False)


def export(name):
    # Store a real, editable Blender mesh with a colour and build-stage
    # attribute. Blender performs triangulation and computes split normals.
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(preview)
    obj.location=(9*(serial%5),6*(serial//5),0)
    paint=mesh.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='POINT')
    data=np.array(colors,np.float32)/255
    data[:,3]=1
    paint.data.foreach_set('color_srgb',data.reshape(-1))
    for label,domain,values in [('Phase','FACE',stages),('Finish','POINT',[c[3] for c in colors])]:
        attr=mesh.attributes.new(label,'INT',domain)
        attr.data.foreach_set('value',np.array(values,np.int32))
    mesh.calc_loop_triangles()
    tris=np.empty((len(mesh.loop_triangles),3),np.int32)
    mesh.loop_triangles.foreach_get('vertices',tris.ravel())
    ids=np.empty(len(tris),np.int32)
    mesh.loop_triangles.foreach_get('polygon_index',ids)
    tris=tris[:,[0,2,1]]  # Godot front faces are clockwise
    # All polygons flat shaded. Record one normal per corner, weld only
    # corners identical in position, normal, tint and channel, per phase.
    pos=np.empty((len(verts),3),np.float32)
    mesh.vertices.foreach_get('co',pos.ravel())
    pos=pos[:,[0,2,1]];pos[:,2]*=-1
    normal=np.empty((len(faces),3),np.float32)
    mesh.polygons.foreach_get('normal',normal.ravel())
    normal=normal[:,[0,2,1]];normal[:,2]*=-1
    normal[np.abs(normal)<.00001]=0
    phase=np.array(stages)[ids]
    normals=np.zeros_like(pos)
    normals[tris]=normal[ids,None,:]
    rgba=np.array(colors,np.uint8)
    counts=[]
    with (out/(name+'.bin')).open('wb') as stream:
        for group in range(4):
            t=tris[phase==group]
            vi,indices=np.unique(t.ravel(),return_inverse=True)
            assert len(vi) and len(indices)
            np.array([len(vi),len(indices)],'<i4').tofile(stream)
            pos[vi].astype('<f4').tofile(stream)
            normals[vi].astype('<f4').tofile(stream)
            rgba[vi].tofile(stream)
            indices.astype('<i4').tofile(stream)
            counts.append(len(t))
    print('MESH',name,len(tris),counts,flush=True)


def build(label,fn,*args):
    global far,stage,verts,faces,colors,stages,serial
    for far in [False,True]:
        verts,faces,colors,stages=[],[],[],[]
        rng.seed(6251+serial)
        fn(*args)
        export(label+('_map' if far else ''))
        serial+=1


preview=bpy.data.materials.new('Wall pigments')
preview.use_nodes=True
nodes=preview.node_tree.nodes
paint_node=nodes.new("ShaderNodeVertexColor")
paint_node.layer_name="Paint"
paint_node.location=(-350,250)
shader=nodes.get("Principled BSDF")
shader.inputs["Roughness"].default_value=.9
preview.node_tree.links.new(paint_node.outputs["Color"],shader.inputs["Base Color"])
bpy.context.scene.display.shading.color_type='VERTEX'
serial=0
for period in range(3):
    for tier in range(3):
        build('wood%d_%d'%(period,tier+1),timber,period,tier)
for age,fn in enumerate([monument,roman,medieval,artillery,industrial,modern],1):
    for strong,h in enumerate([(3.8,6.4),(3.8,5.4),(4.6,6.4),(2.4,3.5),(1.8,2.8),(2.2,3.)][age-1]):
        build(('rampart' if strong else 'curtain')+str(age),fn,h,strong)
if '--save' in options:
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Curtains.blend'),compress=True)
