"""Fittings for the threshold, vine canopy and kitchen garden."""
from math import sin, cos, tau
from joinery import Z, V, SIDES, rot, yaw
from housewares import crock, basket, ring


def leaf(m,point,length,width,angle,pitch,finish='leaf',tone=1.):
    # Three lobes, folded across the midrib. Top and bottom use the same pigment.
    with m.at(point,yaw(angle)@rot(Z,pitch)):
        for t in SIDES:
            mid=(length*.53,-.006,0)
            a=(.218*length,.117*width,.92*width*t)
            b=(.601*length,.18*width,.734*width*t)
            m.group+=1
            m.face([(0,0,0),a,b,mid],finish,[(0,.5),(.218,.5+.483*t),(.601,.5+.381*t),(.53,.5)],
                   tone,smooth=True,reverse=t<0)
            m.face([mid,b,(length,-width*.141,0)],finish,[(.53,.5),(.601,.5+.381*t),(.988,.5)],tone,
                   smooth=True,reverse=t<0)


def vine(m):
    for x in [-.941,.941]:
        for z in [-.482,.482]:
            m.plank((x,.128,z),(.181,.251,.18),'stone',.026)
            m.plank((x,1.024,z),(.105,1.854,.104),'walnut',.011)
            m.plank((x,1.822,z),(.156,.128,.156),'cedar',.011)
            m.bar((x,1.461,z),(.565*x,1.884,z),.054,'oak',bevel=.004)
            m.bar((x,1.504,z),(x,1.944,z*.29),.058,'cedar',bevel=.005)
    for t in SIDES:
        m.plank((0,1.92,t*.482),(2.302,.131,.105),'oak',.011,end=True)
        for i in range(2):
            x=.941*t
            z=(2*i-1)*.482
            m.cord([(x+.081*cos(j*2.7),.13+j*.236,z+.081*sin(j*2.7)) for j in range(9)],
                   .028,'bark',6)
            for k in range(5 if m.reduced else 9):
                a=k*2.7
                leaf(m,(x+.081*cos(a),.13+.236*k,z+.081*sin(a)),.221,.084,-a,.2+.43*sin(a))
    for j in range(-3,4):
        x=j*.307
        m.plank((x,2.018,0),(.081,.092,1.346),'cedar',.009,end=True)
        for i in range(-1,2):
            z=i*.389
            p=V((x,2.048,z))
            for k in range(4 if m.reduced else 8):
                leaf(m,p,.18+m.r.random()*.16,.131,k*2.399,m.r.uniform(-.231,.653),
                     'moss' if m.r.random()<.184 else 'leaf',.77+m.r.random()*.41)
            if (j*2+i)%4==1 and not m.reduced:
                grapes=p+V((.098,-.152,.061))
                m.spindle(p,grapes,.017,'moss',6)
                for k in range(5 if m.reduced else 9):
                    s=.051*(1.-k*.09)
                    v=V((cos(k*2.399)*s,-k*.016,sin(k*2.399)*s))
                    m.turn(grapes+v,[(-.037,.018),(.0,.038),(.033,.016)],
                           'book' if k%4 else 'clay',5)


def herbs(m):
    for t in SIDES:
        m.plank((t*.621,.066,0),(.164,.126,.738),'walnut',.008)
        for h in [.173,.31]:
            m.plank((0,h,t*.283),(1.546,.138,.081),'cedar' if h<.2 else 'oak',.009)
            m.plank((t*.734,h,0),(.083,.138,.564),'cedar',.007)
        for x in [-.713,0,.713]:
            m.plank((x,.245,t*.319),(.066,.308,.066),'walnut',.009)
            m.spindle((x,.267,t*.343),(x,.267,t*.365),.018,'bronze',6)
    m.plank((0,.24,0),(1.508,.197,.566),'smoked')
    for j in range(5):
        for i in SIDES:
            x=(j-2)*.279
            z=.13*i
            stem=m.r.uniform(.165,.394)
            m.spindle((x,.306,z),(x,.34+stem,z),.012,'moss',5,.005)
            for k in range(5 if m.reduced else 9):
                a=k*2.399
                leaf(m,(x,.347+k*stem*.097,z),.176-.008*k,.045+.012*sin(a),a,
                     m.r.uniform(.144,.574),'moss' if j==1 else 'leaf',.79+m.r.random()*.463)
            if (j in [1,3] or i==1) and not m.reduced:
                p=(x,.337+stem,z)
                for k in range(6):
                    a=tau*k/6
                    leaf(m,p,.069,.021,a,.36,['ivory','honey','clay'][j%3],1.27)
                m.turn(p,[(0,.023),(.029,.013)],'honey',6)


def threshold(m,age,kind):
    if kind=='herbTrough':
        herbs(m)
    elif kind=='arbor':
        vine(m)
    elif kind=='periodGarden':
        basket(m,(.168,0,.027),.172)
        crock(m,(-.152,0,-.045),.391,'clay','jar',0,13)
        crock(m,(-.018,0,.128),.189,'slip','jug',1,10)
    elif kind=='periodPottery':
        for s in SIDES:
            for t in SIDES:
                m.spindle((s*.317,0,t*.154),(s*.31,.741,t*.154),.029,'walnut',6)
            m.bar((s*.305,.036,-.151),(s*.305,.686,.155),.038,'oak')
        for i in range(3):
            y=.082+i*.321
            m.plank((0,y,0),(.799,.042,.391),'cedar',.007)
            for j in range(3):
                crock(m,((j-1)*.223,y+.022,0),.21+i*.015,'clay' if j%2 else 'slip',
                      'jug' if i==2 else 'jar',int(i==2),9)
    elif kind=='periodCargo':
        from provisions import crate
        with m.at((-.064,0,-.06),yaw(.044),.806):
            crate(m)
        for j in range(5):
            ring(m,(.196,.028+j*.042,.09),.128-.005*j,.023,'rush',segments=12)
        m.cord([(.274,.189,.007),(.348,.135,.04),(.333,.04,.176),(.278,.021,.252)],.02,'rush')
