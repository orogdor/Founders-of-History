"""Fires, hand mills, stove fittings and a wash basin with a tipped mirror."""
from math import sin, cos, pi, tau
from joinery import X, Y, Z, SIDES, rot, yaw
from housewares import crock, pull, ring, cloth_roll
from beds import foot


def embers(m,x,z,count):
    for i in range(0 if m.reduced else count):
        radius=.042+.015*m.r.random()
        m.turn((x+.126*cos(2.4*i),.071,z+.126*sin(2.4*i)),[(0,.044),(.023,radius),(.051,.023)],
               'ember' if i%2==0 else 'coal',6,jitter=.123,smooth=False)
    for i in range(4):
        with m.at((x,.103,z),yaw(i*.871)):
            m.spindle((-.168,.053,.025),(.174,.002,-.04),.038,'bark' if i%2 else 'coal',7,.026)
    for i in range(2 if m.reduced else 5):
        h=m.r.uniform(.129,.257)
        with m.at((x+.064*cos(2.4*i),.123,z+.069*sin(2.4*i)),rot(Z,.31*cos(i))):
            m.turn((0,0,0),[(0,.039),(.25*h,.053),(.49*h,.031),(h,.001)],
                   'ember',6,oval=.68,jitter=.162,uv_height=True)


def hearth(m,long):
    if long:
        m.plank((0,.042,0),(1.57,.083,.614),'coal',.034)
        for t in SIDES:
            for i in range(8):
                m.plank(((i-3.5)*.198,.091,t*.302),(.204,.18+m.r.uniform(-.021,.028),.161),
                        'stone' if i%3 else 'limestone',.04,yaw(.103*sin(i+t)))
            for i in range(3):
                m.plank((t*.796,.096,i*.202-.204),(.13,.185,.207),'stone',.034,yaw(-.156))
        for x in [-.42,.02,.427]:
            embers(m,x,0,7)
        for t in SIDES:
            for side in SIDES:
                m.spindle((t*.634,0,.203*side),(t*.618,.88,-.062*side),.034,'walnut',7,.026)
        m.spindle((-.687,.801,0),(.719,.801,0),.028,'oak')
        ring(m,(0,.811,0),.057,.011,'iron',rot(Y,pi*.5)@rot(X,pi*.5))
        m.spindle((0,.776,0),(0,.572,0),.013,'iron')
        ring(m,(0,.468,0),.161,.015,'iron',rot(X,-pi*.5),pi)
        crock(m,(0,.281,0),.207,'iron','pot',0,13)
    else:
        m.turn((0,0,0),[(0,.201),(.043,.229),(.071,.207)],'coal',12)
        for i in range(10):
            a=tau*i/10
            m.turn((.234*cos(a),0,.211*sin(a)),[(0,.06),(.038,.088),(.104,.074),(.139,.035)],
                   'stone' if i%3 else 'limestone',7,yaw(-a),smooth=False,jitter=.099)
        embers(m,0,0,10)


def quern(m,saddle):
    if saddle:
        m.turn((0,0,0),[(0,.251),(.046,.347),(.148,.324),(.196,.273),(.128,.194),(.103,.109)],
               'stone',14,oval=.712,jitter=.063)
        m.turn((-.036,.123,0),[(0,.172),(.01,.161)],'maize',11,oval=.659)
        m.turn((.067,.187,0),[(-.166,.046),(-.143,.066),(.104,.067),(.169,.047)],
               'limestone',9,rot(X,pi*.5)@rot(Z,.22),oval=.889,jitter=.08)
    else:
        m.turn((0,0,0),[(0,.186),(.036,.222),(.129,.215),(.142,.194)],
               'stone',15,jitter=.041)
        m.turn((0,.139,0),[(0,.185),(.024,.205),(.132,.195),(.161,.123),(.176,.079),(.153,.054),(.057,.053)],
               'limestone',16,jitter=.037)
        m.turn((0,.197,0),[(0,.051),(.062,.047)],'maize',10)
        m.turn((.126,.285,0),[(0,.03),(.046,.028),(.137,.025),(.165,.033),(.183,.017)],'oak',8)


def kettle(m,at):
    with m.at(at):
        m.turn((0,0,0),[(0,.071),(.024,.099),(.094,.108),(.132,.072),(.144,.076),
                        (.149,.055),(.16,.019),(.174,.017),(.182,.024),(.198,.014)],
               ['copper','copper','copper','bronze','copper','copper','iron','walnut','walnut'],14)
        ring(m,(0,.099,0),.122,.013,'iron',rot(X,-pi/2),pi,10)
        m.cord([(.072,.041,.048),(.122,.061,.071),(.141,.116,.085),(.172,.137,.107)],.019,'copper',8)


def stove(m,age):
    tiled=age<=4
    body='jar1' if tiled else 'slate'
    for s in SIDES:
        for t in SIDES:
            if tiled:
                m.plank((s*.242,.084,t*.196),(.114,.162,.116),'stone',.017)
            else:
                m.bar((s*.291,0,t*.226),(s*.227,.192,t*.184),.073,'iron',bevel=.014)
    m.plank((0,.421,0),(.576,.539,.478),body,.031)
    if tiled:
        for t in SIDES:
            for j in range(3):
                for i in range(3):
                    m.plank((t*.288,.249+.139*j,.147*(i-1)),(.044,.136,.146),'jade',.012,
                            yaw(t*pi/2),panel='paint1')
    for h in [.166,.637,.693]:
        m.plank((0,h,0),(.658,.053,.54),'bronze' if tiled and h<.69 else 'iron',.013)
    m.plank((0,.416,.244),(.448,.367,.065),'iron',.025)
    m.plank((0,.439,.277),(.342,.249,.055),'bronze' if tiled else 'slate',.019,panel='iron')
    m.plank((0,.279,.29),(.307,.045,.02),'coal',.006)
    for i in range(-3,4):
        m.plank((i*.033,.279,.304),(.016,.039,.017),'iron',0)
    for t in SIDES:
        m.spindle((-.154,.443+.089*t,.311),(-.154,.443+.089*t,.272),.021,'bronze')
    m.spindle((.105,.453,.297),(.105,.453,.346),.019,'bronze')
    m.spindle((.047,.453,.344),(.183,.453,.344),.019,'walnut')
    for x in [-.146,.146]:
        m.turn((x,.714,.069),[(0,.123),(.021,.116)],'coal',14)
        ring(m,(x,.733,.069),.091,.006,'iron')
    m.turn((0,.698,-.13),[(0,.092),(.064,.091),(.079,.071),(.142,.071),(.156,.081),(.168,.081)],'iron',13)
    kettle(m,(-.133,.735,.074))


def basin(m):
    for s in SIDES:
        for t in SIDES:
            foot(m,s*.314,t*.182,.731,.082,5,'walnut')
    m.plank((0,.167,0),(.678,.048,.419),'walnut')
    m.plank((0,.661,0),(.701,.146,.443),'jade',.019)
    pull(m,(0,.672,.233),.044)
    m.plank((0,.762,0),(.779,.064,.523),'ivory',.014)
    for s in SIDES:
        m.plank((s*.258,1.047,-.209),(.042,.598,.049),'walnut')
        m.spindle((s*.195,1.163,-.209),(s*.291,1.163,-.209),.026,'bronze')
    with m.at((0,1.17,-.206),rot(X,-.129)):
        m.turn((0,0,0),[(-.025,.211),(.013,.218),(.022,.209)],'walnut',18,rot(X,pi*.5),oval=1.28)
        m.turn((0,0,.022),[(0,.194),(.005,.184)],'bronze',18,rot(X,pi*.5),oval=1.281)
        m.turn((0,0,.027),[(0,.172),(.009,.17)],'glass',18,rot(X,pi*.5),oval=1.293)
    crock(m,(-.079,.795,.025),.147,'ivory','bowl',0,16)
    ring(m,(-.079,.935,.025),.20,.008,'glaze',segments=16)
    crock(m,(.238,.797,0),.242,'jar1','jug',1)
    for i in range(2):
        m.cushion((-.101,.225+i*.084,0),(.31,.091,.284),'stripe0' if i else 'linen',n=10)
    cloth_roll(m,(.184,.26,0),.283,.072,'linen','ivory',yaw(pi*.5))


def firework(m,age,kind):
    if kind=='enamelStand':
        basin(m)
    elif kind=='hearthStove':
        stove(m,age)
    elif kind in ['fire','norseHearth']:
        hearth(m,kind=='norseHearth')
    else:
        quern(m,kind=='saddleQuern')
