"""Hand looms, stretched skins, floor coverings and drying cloths."""
from math import sin, cos, pi
from joinery import Z, SIDES, rot
from housewares import crock, bowl, cloth_roll


def floors(m,kind):
    if kind=='hide':
        # The four legs and scalloped flanks have different outlines on either side.
        border=[(-.47,-.035),(-.436,-.096),(-.362,-.118),(-.397,-.216),
                (-.453,-.301),(-.356,-.274),(-.24,-.198),(-.078,-.186),(.034,-.15),
                (.212,-.17),(.341,-.241),(.452,-.307),(.479,-.252),(.398,-.131),
                (.396,-.058),(.413,.005),(.391,.073),(.407,.158),(.496,.251),(.414,.267),
                (.293,.208),(.163,.19),(.114,.162),(.018,.19),(-.107,.172),
                (-.255,.214),(-.388,.296),(-.444,.26),(-.367,.123),(-.421,.079)]
        for i,(x,z) in enumerate(border):
            a,b=border[i-1]
            m.face([(0,.018,0),(x*.823,.02,z*.823),(a*.823,.019,b*.823)],'fur',
                   [(.5,.5),(.5+x,.5+z*1.52),(.5+a,.5+b*1.52)],.92)
            m.face([(x*.823,.02,z*.823),(x,.005,z),(a,0,b),(a*.823,.019,b*.823)],'wool',
                   [(.21,.21),(.23,.41),(.42,.41),(.42,.21)],1.26)
    else:
        reed=kind=='periodReedMat'
        w,d=(.958,.695) if reed else (1.239,.878)
        def sample(u,v):
            x=(u-.5)*w
            z=(v-.5)*d
            return x+.005*sin(21*v),.014+.003*sin(u*7+v*21)+.003*cos(u*21+v*7),z+.003*sin(u*11)
        m.cloth(sample,12,10,'rush' if reed else 'border0')
        for s in SIDES:
            m.plank((0,.012,s*.496*d),(w,.026,.023),'birch' if reed else 'felt1',.004)
            m.plank((s*w*.498,.014,0),(.03,.022,d),'walnut' if reed else 'stripe1',.005)
            if not reed:
                for j in range(25):
                    z=.033*(j-12)
                    m.spindle((s*w*.495,.013,z),(s*(w*.5+m.r.uniform(.046,.072)),0,z+m.r.uniform(-.011,.011)),
                              .008,'wool' if j%2 else 'rice',4,.012)
        if reed:
            crock(m,(-.241,.026,-.074),.134,'clay','bowl',0,10)
            bowl(m,(.13,.027,.014),.286,'fruit')
        else:
            for i,(tex,r) in enumerate([('wool',.306),('felt1',.279),('brocade1',.226),('paint0',.126)]):
                m.face([(-r,.025+i*.001,0),(0,.025+i*.001,r*.731),(r,.025+i*.001,0),
                        (0,.025+i*.001,-r*.731)],tex)


def loom(m,norse):
    h=1.521 if norse else 1.316
    def z(y):
        return (.209-.431*y/h) if norse else (.062-.113*y/h)
    for s in SIDES:
        x=.485*s
        m.bar((x,0,z(0)),(x,h+.07,z(h+.07)),.079,'walnut',.083,.009)
        m.plank((x,.035,0),(.142,.075,.689 if norse else .464),'oak')
        m.bar((x,.03,-.28 if norse else -.18),(x,h*.36,z(h*.36)),.064,'cedar',bevel=.004)
    for y in [h,.69]:
        m.spindle((-.572,y,z(y)),(.572,y,z(y)),.051 if y==h else .035,'oak',9)
        for t in SIDES:
            m.spindle((t*.401,y,z(y)),(t*.456,y,z(y)),.055 if y==h else .041,'rush',9)
    if not norse:
        m.spindle((-.52,.303,z(.303)),(.52,.303,z(.303)),.054,'cedar',9)
    def sample(u,v):
        y=h-.04-v*(h-.831)
        return (u-.5)*.803,y,z(y)+.041+.011*sin(u*24.7+v*.853)
    m.cloth(sample,16,6,'border0' if norse else 'brocade1')
    cloth_roll(m,(0,h,z(h)),.807,.069,'stripe2' if norse else 'felt1')
    for s in SIDES:
        x=s*.399
        m.cord([(x,.831,z(.831)+.042),(x,h-.092,z(h-.092)+.041),(x,h,z(h)+.05)],.012,'rice',5)
    for i in range(-5,6):
        x=i*.072
        y=.322+.047*cos(i*4.02)
        for j in [-1,0,1]:
            q=x+j*.023
            m.cord([(q,.839,z(.836)+.039),(q,.679,z(.679)+.046),
                    (x+.003*j if norse else q,y if norse else .303,z(.303)+.03)],
                   .004,'rice' if (i+j)%3 else 'wool',4)
        if norse:
            m.turn((x,y-.091,z(.303)+.031),[(0,.023),(.014,.032),(.063,.028),(.092,.012)],'stone',7)
    m.spindle((-.597,.781,z(.78)+.054),(.563,.675,z(.675)+.069),.013,'birch')
    m.plank((-.028,.749,z(.739)+.083),(.345,.056,.031),'cedar',.009,rot(Z,-.064))


def hanging(m,at,w,h,fabric,side,hide=False):
    with m.at(at):
        def sample(u,v):
            # One warp direction goes over the line, the other forms the hem.
            d=max(0.,(v-.212)/.788)
            arch=min(1.,v/.212)*pi
            x=(u-.5)*w+.024*d*sin(5*u+side)
            hem=h+.023*sin(14*u)+(.062*sin(u*19+.3) if hide else .017*cos(3*u+side))
            y=-d*hem+.04*sin(arch)
            z=-.04*cos(arch)+.029*d*sin(u*16+side+v*2.)+.057*d*d
            return x,y,z
        m.cloth(sample,10,9,fabric)
        m.cord([sample(i/10.,1.) for i in range(11)],.008,'hide' if hide else 'rice',4)
        for s in SIDES:
            x=s*w*.349
            m.bar((x,-.06,.058),(x,.078,.031),.022,'birch',.032)


def dry(m,kind):
    skins=kind in ['rack','periodDrying']
    line=kind=='dryingFrame'
    w,h={'rack':(1.09,1.103),'periodDrying':(.813,.889),
         'dryingFrame':(1.813,1.505),'clothRack':(1.357,1.299)}[kind]
    d=.154 if line else .229
    for s in SIDES:
        x=s*w*.5
        m.plank((x,.063,0),(.136,.117,d*2.),'oak')
        m.bar((x,0,0),(x,h+.103,0),.074,'walnut',bevel=.009)
        for t in SIDES:
            m.bar((x,.086,t*d*.87),(x,.355,0),.045,'cedar')
        if line:
            m.turn((x,h+.084,0),[(0,.035),(.064,.061),(.112,.026)],'oak',8)
        m.turn((x,h-.044,0),[(0,.054),(.089,.054)],'rush',7)
    if line:
        m.cord([(w*(i/12.-.5),h-.058*sin(i*pi/12.),0) for i in range(13)],.014,'rush')
    else:
        m.spindle((-w*.58,h,0),(w*.58,h,0),.042,'oak')
        m.spindle((-w*.523,.323,-.023),(w*.523,.323,-.023),.029,'cedar')
    for i in range(3):
        x=(i-1)*w*.301
        tint=['fur','hide','wool'][i] if skins else ['stripe1','linen','border0'][i]
        with m.at((x,h-(.058*cos(.927*(i-1)) if line else 0),0),rot(Z,(i-1)*.063 if line else 0.)):
            hanging(m,(0,0,0),w*.266,h*[.521,.633,.485][i],tint,i,skins)


def clothwork(m,age,kind):
    if kind in ['wovenCarpet','periodReedMat','hide']:
        floors(m,kind)
    elif kind in ['norseLoom','loom']:
        loom(m,kind=='norseLoom')
    else:
        dry(m,kind)
