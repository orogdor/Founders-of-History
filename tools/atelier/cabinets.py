"""Lidded coffers, open shelves for jars and books, and fitted cabinets."""
from math import sin, cos, pi
from joinery import X, Z, SIDES, rot, yaw
from housewares import crock, pull, cloth_roll, book
from beds import foot
from tables import writing


def coffer(m, age, painted):
    wood=['bark','cedar','oak','walnut','cherry','smoked','ash'][age]
    binding=['rush','hide','bronze','iron','bronze','iron','iron'][age]
    with m.at((0,0,0),scale=1. if painted else .528):
        for s in SIDES:
            for t in SIDES:
                m.plank((s*.48,.069,t*.22),(.136,.138,.119),wood,.017)
        m.plank((0,.318,0),(1.095,.424,.549),wood,.026)
        m.plank((0,.123,0),(1.158,.078,.602),wood)
        m.plank((0,.514,0),(1.141,.053,.59),wood)
        front='paint1' if painted else 'carving' if age in [3,4] else wood
        for sign in SIDES:
            m.plank((0,.33,sign*.285),(.718,.31,.043),wood,.017,
                    yaw(0 if sign==1 else pi),panel=front)
            m.plank((sign*.557,.338,0),(.032,.277,.461),wood)
            if age>0:
                with m.at((sign*.576,.385,0),yaw(sign*pi/2)):
                    pull(m,(0,0,0),.108,binding)
        rise=[.152,.197,.238,.255,.119,.177,.04][age]
        for j in range(7):
            a=pi*(j+.5)/7.
            t=.31*cos(a)
            h=.562+rise*sin(a)
            angle=pi/2-a
            slope=rot(X,angle)
            m.plank((0,h,t),(1.16,.071,.14),wood,.011,slope)
            for s in SIDES:
                m.plank((s*.4,h+.038*sin(a),t+.038*cos(a)),(.084,.026,.153),binding,0,slope)
        for i in range(-2,3):
            y=rise*(1-(i*.38)**2)**.5
            m.plank((0,.543+y*.5,i*.114),(1.11,y,.114),wood,0)
        for s in SIDES:
            for t in SIDES:
                m.plank((s*.4,.335,t*.306),(.085,.489,.033),binding,.005)
                if age>=2:
                    for h in [.189,.46]:
                        m.spindle((s*.4,h,t*.32),(s*.4,h,t*.34),.018,'bronze',6)
        if age>=2:
            m.plank((0,.493,.333),(.135,.243,.054),binding)
            m.plank((0,.505,.36),(.065,.067,.021),'smoked',.004)
            pull(m,(0,.453,.369),.068)
        if painted:
            for h in [.161,.494]:
                m.plank((0,h,.309),(.702,.023,.022),'bronze',0)


def tomes(m,x,y,w,age):
    """Irregular rows of sewn bindings, with a second colour for the gilt bands."""
    dyes=['book','smoked','hide','jade','clay','felt1','cherry','walnut']
    count=int(w/.052)
    for i in range(count):
        b=w/count
        h=m.r.uniform(.165,.265)
        c=m.r.choice(dyes)
        p=x+b*(i+.48)
        z=m.r.uniform(.068,.086)
        m.plank((p,y+h*.5,z-.089),(b*.94,h,.178),c,0,top='rice')
        if age in [3,4,5] or i%3==0:
            for dy in [.79,.18]:
                m.plank((p,y+h*dy,z+.002),(b*.88,.009,.006),'bronze',0)


def shelves(m,age,archive):
    w,d=(1.017,.31) if archive else (.847,.348)
    wood=['bark','cedar','oak','walnut','cherry','smoked','ash'][age]
    side='iron' if age==5 else wood
    levels=[2,2,3,3,4,4,4][age]
    step=.341 if archive else .363
    h=.169+step*levels
    if age>=2:
        m.plank((0,h*.53,-d*.437),(w,h*.917,.033),wood,0,tint=.67)
    else:
        for s in SIDES:
            m.bar((s*w*.458,.147,-d*.44),(-s*w*.458,h,-d*.44),.042,wood)
    for s in SIDES:
        if age<=1 or age==5:
            for t in SIDES:
                m.spindle((s*w*.469,0,t*d*.396),(s*w*.469,h+.039,t*d*.398),.028,side)
                if age<2:
                    for j in range(levels+1):
                        m.turn((s*w*.469,.204+j*step,t*d*.398),[(0,.035),(.028,.035)],'rush',7)
        else:
            m.plank((s*w*.469,h*.5,0),(.064,h,d),side)
            if age in [3,4]:
                m.plank((s*w*.469,h*.51,d*.5),(.069,h*.856,.025),wood,.008,panel='carving')
        if age in [3,4]:
            m.turn((s*w*.469,h+.018,0),[(0,.046),(.044,.023),(.079,.045),(.117,.004)],'bronze',7)
    for i in range(levels+1):
        m.plank((0,.15+i*step,0),(w+.03 if i in [0,levels] else w*.913,.045,d+.017),wood,.007)
    if age in [2,3,4]:
        m.plank((0,h+.029,0),(w+.073,.055,d+.039),wood,.011)
        m.plank((0,h-.049,d*.481),(w*.871,.059,.025),wood,.005,panel='border2' if age==2 else 'carving')
    for j in range(levels):
        y=.174+j*step
        if archive and age<3:
            if age==0 or (age==1 and j==0):
                for i in range(5):
                    m.plank((-.34+i*.167,y+.086,0),(.12,.172,.07),'clay' if j==0 else 'limestone',.014,rot(X,-.19),panel='slip')
            else:
                for i in range(8):
                    cloth_roll(m,(-.342+i*.097,y+.043,0),.22,.043,'rice','book',yaw(1.57))
                for i in range(0 if m.reduced else 4):
                    cloth_roll(m,(-.29+i*.097,y+.119,-.011),.241,.046,'parchment','hide',yaw(1.57))
        elif archive:
            if j%2==0:
                tomes(m,-.426,y,.535,age)
                for i in range(3):
                    book(m,(.27,y+.054*i,-.023),(.217,.052,.198),['book','jade','hide'][i],m.r.uniform(-.135,.135))
            else:
                tomes(m,-.428,y,.833,age)
        elif j==0:
            for i in range(3):
                crock(m,(-.249+.242*i,y,0),[.25,.211,.234][i],
                      ['clay','slip','jar0' if age>=1 else 'clay'][i],'jar',int(age>0),9)
        elif j==1:
            for i in range(3):
                crock(m,(.175,y+i*.039,0),.093,'slip' if i%2==0 else 'clay','bowl',0,10)
            crock(m,(-.173,y,0),.252,'jar1' if age>=1 else 'clay','jug',1,10)
        elif j==2:
            for i in range(3):
                m.cushion((-.155,y+.06*i+.036,-.02),(.31,.065,.201),['linen','stripe1','rice'][i],softness=.26,n=8)
            crock(m,(.211,y,0),.201,'jar2','pot',0,10)
        else:
            tomes(m,-.341,y,.397,age)
            crock(m,(.205,y,-.021),.236,'jade','jug',1,9)



def drawer(m,x,y,w,h,wood,face,depth=.296):
    m.plank((x,y,depth),(w,h,.072),wood,.015,panel=face)
    for s in SIDES:
        pull(m,(x+w*.298*s,y+.012,depth+.036),.051)


def cabinet(m,age,kind):
    if kind in ['chest','paintedCoffer']:
        coffer(m,age,kind=='paintedCoffer')
        return
    if kind in ['shelf','bookshelf']:
        shelves(m,age,kind=='bookshelf')
        return
    desk=kind=='writingBureau'
    archive=kind=='scrollPress'
    wood='cedar' if archive else 'cherry' if desk else 'walnut'
    height=.779 if desk else 1.52
    for s in SIDES:
        for t in SIDES:
            foot(m,s*.525,t*.234,.197,.128,2,wood)
        m.plank((.574*s,(height+.155)*.5,0),(.096,height-.132,.559),wood)
        m.plank((.579*s,(height+.155)*.5,.269),(.089,height-.153,.083),wood,.009,panel='carving')
    m.plank((0,(height+.158)*.5,-.257),(1.142,height-.152,.052),wood,0,tint=.67)
    for y in [.178,height]:
        m.plank((0,y,0),(1.296,.086,.649),wood,.015)
        m.plank((0,y-.048,0),(1.247,.019,.585),'bronze',.004)
    if desk:
        m.plank((0,.501,0),(1.085,.572,.533),'smoked')
        for i in range(3):
            drawer(m,0,.307+i*.175,1.032,.164,wood,'cherry')
        m.plank((0,.935,-.226),(1.233,.338,.161),wood)
        for i in [-2,-1,0,1,2]:
            m.plank((i*.239,.951,-.125),(.222,.207,.108),'walnut',.011,panel='carving')
            pull(m,(i*.239,.96,-.071),.037)
        m.plank((0,1.121,-.186),(1.28,.067,.284),wood)
        with m.at((-.21,.825,.144),scale=.87):
            writing(m,(0,0,0))
        book(m,(.311,.821,.114),(.287,.067,.271),'book',.129)
        book(m,(.338,.89,.147),(.223,.052,.203),'jade',-.08)
    elif archive:
        for i in range(3):
            m.plank((0,.531+i*.313,0),(1.052,.045,.565),wood)
        for s in SIDES:
            m.plank((s*.18,.854,0),(.033,1.286,.48),wood)
        for i in range(4):
            for j in range(3):
                if (i,j)==(1,1):
                    continue
                count=3 if (i+j)%3==0 and not m.reduced else 2
                for n in range(count):
                    x=.353*(j-1)+[-.073,.072,.0][n]
                    h=.287+.313*i+(.114 if n==2 else .0)
                    with m.at((x,h,m.r.uniform(.012,.088)),yaw(pi*.5)):
                        m.turn((0,0,0),[(-.21,.066),(.21,.066)],'parchment' if (n+j)%2 else 'rice',8,rot(Z,-pi/2))
                        m.spindle((-.201,0,0),(-.222,0,0),.032,'hide',7)
                        m.plank((-.198,.0,.0),(.045,.136,.029),'book' if i%2 else 'jade',0)
    else:
        m.plank((0,.835,0),(1.09,1.214,.522),'smoked')
        for i in range(2):
            drawer(m,0,.319+.193*i,1.032,.181,wood,'oak')
        for s in SIDES:
            m.plank((s*.264,1.045,.289),(.512,.842,.091),'oak',.019)
            for i in range(2):
                m.plank((s*.264,.858+i*.376,.335),(.423,.337,.036),wood,.014,panel='carving')
            pull(m,(s*.077,1.031,.355),.052)
            for h in [.755,1.363]:
                m.plank((s*.501,h,.356),(.096,.079,.023),'bronze',.005)
        m.plank((0,1.588,0),(1.206,.059,.572),wood)
        m.plank((0,1.63,0),(1.284,.04,.624),'oak')
        for i in range(3):
            m.cushion((-.319,1.683+.063*i,0),(.464,.082,.351),'linen' if i%2==0 else 'stripe1',n=10)
        cloth_roll(m,(.286,1.746,.038),.463,.098,'brocade0')
