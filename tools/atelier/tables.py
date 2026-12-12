"""Period joinery for a single place, family tables, work and study."""
from math import sin
from joinery import SIDES, yaw
from beds import foot
from housewares import bread, bowl, pull, book, crock, cloth_roll


def rails(m, x, z, y, height, wood):
    for s in SIDES:
        m.plank((0,y,z*s),(2*x,height,.035),wood,.004)
        m.plank((x*s,y,0),(.035,height,2*z),wood,.004)


def tabletop(m, w, d, h, count, wood, width=.067):
    for i in range(count):
        v=(i-(count-1)*.5)*d/count
        m.plank((0,h-width*.5,v),(w,width,d/count-.003),wood[i%len(wood)],.008,end=True)


def trestles(m,w,d,h,side,wood):
    for s in SIDES:
        x=w*.336*s
        m.plank((x,h-.044,0),(.094,.088,d*.92),wood,.009,end=True)
        for t in SIDES:
            m.plank((x,.039,t*.35*d),(.128,.078,.147),wood,.01)
            m.bar((x,.053,t*.38*d),(x,h-.053,t*.054*d),.08,wood,.083,.009)
        if side:
            m.bar((x,.105,0),(x*.4,h-.03,0),.059,'cedar',.051,.004)
        m.plank((x,.197,0),(.083,.092,d*.64),wood,.008)
        m.spindle((x,.23,0),(x*1.155,.23,0),.026,'bronze')
    m.plank((0,.229,0),(w*.786,.089,.073),'walnut',.008,end=True)


def pedestal(m,x,d,h,wood):
    for s in SIDES:
        m.plank((x,.055,.294*d*s),(.138,.11,.21),wood,.022)
    m.plank((x,.114,0),(.145,.076,d*.84),wood,.011)
    form=[(.137,.079),(.197,.106),(.23,.084),(.36,.059),(.45,.095),(.57,.116),
          (.63,.097),(.71,.059),(.79,.069),(.83,.108),(.89,.106),(1.,.092)]
    m.turn((x,0,0),[(a*h,b) for a,b in form],
           ['bronze' if j in [1,8] else wood for j in range(len(form)-1)],10)
    m.plank((x,h-.036,0),(.136,.072,d*.84),wood)
    for s in SIDES:
        m.bar((x,h*.63,0),(x,h-.06,.34*d*s),.052,wood,.073,.006)


def writing(m, at, modern=False):
    with m.at(at):
        book(m,(.13,0,.043),(.251,.038,.236),'jade' if modern else 'book',-.19)
        if modern:
            crock(m,(-.23,0,-.076),.125,'glaze','cup',1,10)
            for i in range(3):
                m.spindle((-.23,.039,-.076),(-.19-.05*i,.242,-.058),.006,'cedar',5)
            m.plank((-.079,.004,.046),(.196,.007,.21),'ivory',0,yaw(.24))
        else:
            m.plank((-.018,.044,.058),(.25,.006,.187),'parchment',0,yaw(.135))
            m.turn((-.245,0,-.111),[(0,.043),(.015,.058),(.077,.048),(.088,.032),(.097,.036)],'glaze',9)
            m.spindle((-.247,.076,-.111),(-.119,.354,-.116),.006,'ash',5)
            for s in SIDES:
                m.face([(-.208,.156,-.113),(-.145+.034*s,.267,-.11),
                        (-.104,.391,-.111),(-.145,.27,-.112)],'linen')
            cloth_roll(m,(.051,.043,-.19),.253,.043,'rice','book',yaw(.06))


def table(m,age,mode='table'):
    if mode=='desk':
        writing_desk(m,age)
        return
    if mode=='trestleTable':
        trestles(m,1.63,.843,.742,True,'oak')
        tabletop(m,1.63,.843,.814,4,['oak','cedar','oak','oak'],.081)
        # A runner draped over the front and back edges.
        def sample(u,v):
            f=v*2.-1.
            drop=max(0.,(abs(f)-.70)/.30)
            return (-.33+u*.36,.822-.227*drop+.006*sin(12*u+2*v),
                    (.605*f if drop==0 else (.427+.015*drop)*(-1 if f<0 else 1))+.006*sin(12*u))
        m.cloth(sample,8,20,'border0')
        crock(m,(-.145,.826,-.145),.354,'jar1','jug',1)
        bowl(m,(.406,.816,.09),.315,'fruit')
        bread(m,(-.506,.817,.13),.241)
        crock(m,(.169,.817,-.097),.135,'clay','cup',1,9)
        return
    if mode in ['periodMeal','periodWriting','breadBoard','workbench']:
        desk=mode=='periodWriting'
        meal=mode=='periodMeal'
        w,d,h={'periodMeal':(.896,.537,.477),'periodWriting':(.838,.559,.676),
               'breadBoard':(1.09,.612,.713),'workbench':(1.192,.601,.78)}[mode]
        work=mode=='workbench'
        rails(m,w*.41,d*.364,h-.098,.112,'walnut')
        for s in SIDES:
            for t in SIDES:
                foot(m,w*.41*s,d*.364*t,h-.05,.077,1 if meal else 3,'oak')
            m.plank((s*w*.41,.175,0),(.046,.066,d*.85),'cedar')
        tabletop(m,w,d,h,3,['cedar','oak','cedar'],.062)
        if meal:
            crock(m,(-.285,h,-.052),.217,'clay','jug',1)
            bowl(m,(.207,h,.027),.225,'fruit')
            bread(m,(-.046,h,.059),.17)
        elif desk:
            writing(m,(0,h,.01))
        elif work:
            for i in range(3):
                m.plank((.17,h+.022+i*.034,-.142),(.686-.04*i,.042,.093),'ash',.005,yaw(i*.064))
            m.plank((-.30,h+.048,.083),(.222,.098,.161),'walnut',.014)
            m.spindle((-.33,h+.04,.07),(.097,h+.026,.157),.022,'birch')
            for i in range(5):
                m.spindle((.414-.073*i,h,.14),(.414-.073*i,h+.029,.14),.022,'iron',6)
            m.plank((0,.17,0),(.931,.037,.433),'walnut')
            m.plank((-.227,.242,0),(.441,.13,.342),'cedar',.007,top='carving')
        else:
            m.plank((.085,h+.02,0),(.697,.043,.423),'birch',.01)
            for i in range(2):
                bread(m,(.062,h+.043,-.10+i*.19),.264)
            bowl(m,(-.358,h,.0),.237)
            cloth_roll(m,(.03,h+.048,-.24),.426,.036,'ash','oak')
        return
    w,d,h=1.145,.637,[.393,.54,.641,.71,.762,.76,.731][age]
    if age==0:
        for i in SIDES:
            for j in SIDES:
                m.spindle((.397*i,0,.221*j),(.363*i,h-.07,.181*j),.054,'bark',8,.061)
            m.spindle((.354*i,h-.112,-.273),(.354*i,h-.112,.273),.039,'cedar')
        for j in [-1,0,1]:
            m.plank((.015*j,h-.044,j*.195),(1.087-abs(j)*.056,.088,.197),'oak',.019,yaw(.016*j),end=True)
        bread(m,(.29,h,.03),.182)
        m.turn((-.262,h,.037),[(0,.078),(.09,.112),(.105,.1),(.083,.08),(.022,.035)],'walnut',10)
    elif age==2:
        # Three feet and a clipped apron with metal shoes.
        for x,z in [(-.395,-.191),(.395,-.191),(0.,.212)]:
            foot(m,x,z,h-.077,.093,2,'walnut')
        m.turn((0,h-.107,0),[(0,.445),(.036,.493),(.059,.523),(.068,.56),(.107,.56)],
               ['walnut','bronze','walnut','limestone'],16,oval=.552)
        m.turn((0,h+.001,0),[(0,.344),(.004,.344)],'carving',16,oval=.562)
        bowl(m,(-.182,h+.008,-.064),.235,'fruit')
        crock(m,(.213,h+.008,.026),.18,'jar0','cup',1,10)
    else:
        wood=['oak','oak','oak','oak','walnut','cherry','ash'][age]
        if age==3:
            trestles(m,w,d,h-.058,False,wood)
        elif age==4:
            for s in SIDES:
                pedestal(m,s*.363,d,h-.066,wood)
            m.plank((0,.23,0),(.83,.091,.068),'walnut',.008,panel='vine0')
        elif age==6:
            for s in SIDES:
                for t in SIDES:
                    m.spindle((s*.48,0,t*.255),(s*.393,h-.061,t*.19),.025,'oak',8,.043)
                m.plank((s*.395,h-.105,0),(.1,.09,.476),'slate')
        else:
            for s in SIDES:
                for t in SIDES:
                    foot(m,.439*s,.208*t,h-.045,.069,age,wood)
            rails(m,.438,.206,h-.098,.102,wood)
        if age==4:
            m.plank((0,h-.079,0),(1.08,.055,.591),'cedar',.011)
            m.plank((0,h-.032,0),(w,.066,d),wood,.012,top='carving')
        elif age==6:
            m.plank((0,h-.027,0),(w,.054,d),'birch',.013)
        else:
            tabletop(m,w,d,h,4,[wood,wood,'cedar' if age!=5 else wood],.061)
        if age in [1,3]:
            crock(m,(-.373,h,-.084),.22,'clay' if age==1 else 'jar0','jug',1)
            bread(m,(.245,h,.037),.246)
            bowl(m,(-.096,h,.077),.201)
        elif age==4:
            book(m,(.221,h,-.01),(.294,.059,.236),'book',.134)
            crock(m,(-.31,h,0),.164,'jar1','cup',1)
        else:
            m.plank((-.243,h+.006,-.03),(.392,.012,.444),'stripe1' if age==5 else 'rush',.002)
            bowl(m,(-.233,h+.016,-.028),.267,'fruit')
            crock(m,(.336,h,-.093),.136,'ivory' if age==5 else 'glaze','cup',1,10)


def writing_desk(m,age):
    w,d,h=.786,.515,.712
    wood='walnut' if age<5 else 'cherry' if age==5 else 'lime'
    if age in [1,2,3]:
        trestles(m,w,d,h-.063,False,wood)
    else:
        for s in SIDES:
            for t in SIDES:
                foot(m,.307*s,.192*t,h-.062,.06,age,wood)
        rails(m,.311,.193,h-.124,.139,wood)
        for s in SIDES:
            m.plank((s*.174,h-.129,.22),(.324,.103,.026),wood,.006)
            pull(m,(s*.174,h-.114,.239),.032,'bronze' if age!=6 else 'iron')
    m.plank((0,h-.034,0),(w,.068,d),'oak' if age<6 else 'birch',.012)
    if age<=2:
        cloth_roll(m,(.13,h+.04,.126),.253,.037,'rice','hide',yaw(-.19))
        for i in range(2):
            m.plank((-.14+.026*i,h+.018+.031*i,.017),(.24,.033,.171),'clay',.01,yaw(.13*i),top='parchment')
    else:
        writing(m,(0,h,0),age==6)
