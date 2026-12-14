"""Portable fittings, ovens and yard equipment for the two early periods."""
from math import sin,cos,pi,tau
from joinery import X,Y,Z,V,SIDES,rot
from housewares import crock

YARDS=['well','cart','ladder','millstone','kiln','oven','bronzeHearth','signpost',
       'post','wheelParts','bronzeCargo','periodFlour','periodFish','periodHarvest',
       'periodStone','periodTimber','hay','logs','bronzeMoulds']

def ropes(m,p,r,k=3):
    for i in range(k):
        m.turn((p[0],p[1]+i*.019,p[2]),[(0,r),(.016,r+.0007)],'rush',10,caps=False)
def wheel(m,p,r,axis):
    with m.at(p,axis,r/.345):
        m.turn((0,0,0),[(-.043,.288),(-.043,.335),(-.032,.344),(.032,.344),(.043,.335),(.043,.288),(-.043,.288)],'walnut',24,caps=False)
        m.turn((0,0,0),[(-.022,.345),(.022,.345)],'bronze',24,caps=False)
        m.turn((0,0,0),[(-.078,.062),(-.06,.08),(.063,.08),(.083,.058)],'oak',12)
        for i in range(10):
            a=tau*i/10
            m.spindle((.056*sin(a),0,.056*cos(a)),(.301*sin(a),0,.301*cos(a)),.021,'cedar',6,.017)
        m.spindle((0,.078,0),(0,.105,0),.043,'bronze')
def baking(m,kind):
    kiln=kind=='kiln'
    smith=kind=='bronzeHearth'
    w=.461 if kiln else .413
    height=1.177 if kiln else .861 if smith else .739
    m.turn((0,0,0),[(0,w*1.082),(.13,w*1.07),(.17,w)],'stone',16)
    if smith:
        m.turn((0,0,0),[(.15,w),(.28,w),(.48,w*.91),(.58,w*.8),(.602,w*.68),(.44,w*.564)],'clay',20)
        m.turn((0,.436,0),[(0,.244),(.065,.24)],'coal',18)
        for j in range(8):
            a=j*2.39
            m.turn((.182*sin(a),.481,.171*cos(a)),[(0,.054),(.068,.073),(.093,.04)],'ember',6)
        for j in range(6):
            a=j*2.4
            m.turn((.117*sin(a),.502,.127*cos(a)),[(0,.073),(.142+.033*sin(j),.038),(.25+.102*cos(j),.005)],'maize' if j%2 else 'ember',6,caps=False)
        for s in SIDES:
            m.plank((s*.401,.332,.0),(.089,.418,.13),'slate')
        m.turn((0,.456,0),[(0,w*.951),(.042,w*.914)],'bronze',18,caps=False)
        m.turn((0,.556,0),[(0,w*.87),(.052,w*.828)],'rush',18,caps=False)
        return
    m.turn((0,0,0),[(.14,w),(.32,w*1.011),(.5*height+.117,w*.942),(.797*height,w*.763),(.92*height,w*.504),(height,w*.214)],'clay',22,jitter=.032)
    m.turn((0,height-.01,0),[(0,.118),(.142,.116),(.167,.136),(.211,.125),(.211,.093),(.04,.087)],'slip',16)
    m.turn((0,height+.092,0),[(0,.091),(.022,.091)],'coal',16)
    m.plank((0,.25,w-.009),(.27,.20,.111),'coal',.026)
    m.spindle((0,.325,w-.016),(0,.325,w+.048),.137,'coal',16)
    for s in SIDES:m.plank((s*.169,.227,w-.007),(.066,.187,.134),'limestone',.012)
    for j in range(9):
        a=(j+.5)*pi/9
        m.plank((.167*cos(a),.318+.167*sin(a),w-.008),(.079,.055,.14),['limestone','stone','slip'][j%3],.007,rot(Z,a))
    for j in range(5):
        m.turn(((j-2)*.049,.163,w+.025),[(0,.031),(.071+.034*cos(j),.019)],'ember' if j%2 else 'maize',6)
    if kiln:
        m.turn((0,.675,0),[(0,.465),(.048,.449)],'carving',22,caps=False)
        m.turn((0,.766,0),[(0,.433),(.028,.423)],'slip',22,caps=False)
def binder(m,x,y,z,w):
    m.turn((x,y,z),[(0,w),(.145,w*.97),(.236,w*.75),(.253,w*.65)],'wicker',14)
    m.turn((x,y+.201,z),[(0,.81*w),(.036,.83*w)],'rush',12,caps=False)
def bundle(m,kind):
    if kind=='periodFlour':
        for i in [-1,0,1]:
            x=i*.224
            m.turn((x,0,.0),[(0,.104),(.056,.123),(.24,.112),(.265,.084),(.3,.106),(.3,.077),(.2,.07)],'linen',14,jitter=.05)
            ropes(m,(x,.236,0),.113,2)
            m.turn((x,.274,.0),[(0,.089),(.022,.081),(.047,.01)],'ivory',10)
    elif kind=='periodHarvest':
        binder(m,-.18,.0,0,.164)
        for j in range(10):
            m.turn((-.18+sin(j*2.4)*.085,.192+(j%3)*.033,cos(j*2.4)*.079),[(0,.042),(.053,.056),(.084,.027)],['maize','jade','copper'][j%3],8)
        for i in range(2):
            x=.101+i*.182
            m.turn((x,0,.0),[(0,.112),(.255,.066),(.438,.088)],'straw',10)
            ropes(m,(x,.237,0),.076,2)
            for j in range(10):
                a=tau*j/10
                m.spindle((x+.05*sin(a),.25,.05*cos(a)),(x+.093*sin(a),.47+.053*sin(j*6.8),.093*cos(a)),.019,'maize',5,.009)
    elif kind=='periodFish':
        m.plank((0,.043,0),(.785,.062,.406),'cedar')
        for side in SIDES:
            m.plank((0,.128,side*.205),(.845,.154,.038),'oak')
            m.plank((side*.396,.105,0),(.043,.16,.385),'walnut')
        for j in range(5):
            x=(j-2)*.145
            m.turn((x,.147,.0),[(-.164,.036),(-.103,.063),(.047,.061),(.107,.023),(.154,.036)],'slate' if j%2 else 'jade',8,rot(X,pi/2),oval=.76)
            m.turn((x,.202,-.113),[(0,.011),(.014,.009)],'ivory',6)
    elif kind=='periodStone':
        for j in range(3):
            for i in range(2):
                m.plank(((i-.5)*.367,.081+j*.148,0),(.35,.149,.452),'limestone' if (i+j)%3 else 'stone',.026,rot(Y,.061*sin(i+j*3)))
        for x in [-.255,.255]:m.plank((x,.467,0),(.047,.041,.356),'walnut')
    elif kind=='bronzeCargo':
        for i in range(2):
            x=(i-.5)*.577
            m.plank((x,.225,0),(.552,.441,.674),'walnut',.021)
            for n in range(4):m.plank((x,.46,(n-1.5)*.158),(.537,.033,.154),['cedar','oak'][n%2])
            for s in SIDES:
                m.plank((x,.247,s*.336),(.526,.223,.022),'brocade1')
                for t in SIDES:
                    m.plank((x+.192*t,.231,.352*s),(.036,.458,.026),'rush')
                m.plank((x+.192*s,.481,0),(.038,.021,.691),'rush')
        crock(m,(.27,.493,0),.279,'jar0','jug',1,12)
        crock(m,(-.23,.493,0),.366,'jar1','pot',1,12)
    elif kind=='bronzeMoulds':
        for i in range(3):
            x=(i-1)*.177
            m.plank((x,.056,0),(.17,.101,.253),'stone',.013)
            m.plank((x,.103,0),(.112,.014,.194),'coal',.005)
            if i!=0:m.plank((x,.111,0),(.08,.013,.162),'copper' if i==1 else 'bronze',.005)
    elif kind=='hay':
        for level in range(2):
            for j in range(2-level):
                x=(j-.5+.5*level)*.339;y=.131+.248*level
                m.plank((x,y,.0),(.33,.246,.452),'straw',.046)
                for s in SIDES:
                    m.plank((x+s*.094,y,.0),(.021,.259,.471),'rush',.008)
    else:
        for i in range(3):
            for j in range(3-i):
                y=i*.138+.086;z=(j-1+i*.5)*.157
                length=.759+.047*cos(i*4+j)
                m.spindle((-.5*length,y,z),(.5*length,y,z),.081,'bark',9,.073)
                for s in SIDES:m.spindle((.5*s*length,y,z),((.5*length+.007)*s,y,z),.064,'oakend',9)
        for x in (-.243,.243):
            m.cord([(x,-.0,-.224),(x,.136,-.224),(x,.448,-.067),(x,.448,.067),(x,.136,.224),(x,.0,.224)],.018,'rush',5)

def make_yard(m,kind):
    far=getattr(m,'far',False)
    if kind=='well':
        # Taper the stone lining, including the inner face and a recessed water level.
        m.turn((0,.097,0),[(0,.445),(.067,.443)],'jade',18)
        for row in range(4):
            count=10 if not far else 7
            for i in range(count):
                a=tau*(i+.48*(row%2))/count
                radius=.507 if row<3 else .517
                m.plank((radius*sin(a),.089+row*.16,radius*cos(a)),(tau*radius/count+.015,.157,.179 if row<3 else .221),['stone','limestone','stone','slate','limestone'][(row*2+i)%5],.024,rot(Y,a))
        for s in SIDES:
            m.plank((s*.519,.898,0),(.103,1.126,.101),'walnut',.011)
            ropes(m,(s*.519,1.192,0),.074,3)
            m.bar((s*.547,.632,.247),(s*.519,1.043,0.),.071,'cedar',bevel=.012)
        m.spindle((-.595,1.316,0),(.603,1.316,0),.073,'cedar',10)
        m.spindle((.599,1.316,0),(.599,1.109,0),.031,'bronze')
        m.spindle((.599,1.109,0),(.684,1.109,0),.028,'oak')
        for i in range(9):m.spindle((i*.027-.116,1.316,0),(i*.027-.092,1.316,0),.087+.007*sin(i),'rush',10)
        m.spindle((.0,1.316,.082),(.0,.697,.082),.014,'rush')
        m.turn((0,.43,.075),[(0,.102),(.179,.138),(.188,.128),(.05,.101)],'cedar',12)
        m.turn((0,.565,.075),[(0,.135),(.03,.138)],'bronze',12,caps=False)
        m.cord([(-.121,.58,.075),(-.084,.689,.075),(.0,.715,.075),(.084,.689,.075),(.121,.58,.075)],.013,'walnut')
    elif kind in ['signpost','post']:
        m.plank((0,.692,.0),(.117,1.383,.111),'bark',.014)
        m.plank((0,1.389,.0),(.143,.086,.146),'cedar')
        for y in (.22,.94,1.219):ropes(m,(0,y,0),.082,2)
        if kind=='signpost':
            m.plank((0,1.141,.088),(.503,.215,.056),'cedar',.016)
            m.plank((0,1.141,.125),(.393,.144,.029),'carving',.007)
            for x in [-.212,.212]:m.spindle((x,1.149,.113),(x,1.149,.131),.019,'bronze')
    elif kind=='ladder':
        for s in SIDES:
            m.spindle((s*.31,0,.104),(s*.294,1.926,-.104),.036,'bark',8,.029)
        for i in range(8):
            y=.17+i*.227;z=.117-.106*y
            m.spindle((-.345,y,z),(.345,y,z),.029,'cedar')
            if not far:
                for s in SIDES:ropes(m,(s*(.312-y*.008),y-.021,z-.012),.048,3)
    elif kind=='millstone':
        m.turn((0,0,0),[(0,.352),(.098,.381),(.208,.338)],'walnut',15)
        m.turn((0,.139,0),[(0,.346),(.06,.345)],'bronze',16,caps=False)
        m.turn((0,.185,0),[(0,.448),(.133,.448),(.167,.437)],'slate',18)
        m.turn((0,.356,0),[(0,.411),(.127,.427),(.165,.405),(.211,.13),(.197,.073),(.076,.056)],'limestone',22)
        m.spindle((0,.486,0),(0,.597,0),.053,'walnut')
        m.bar((.0,.571,0),(.323,.571,0),.059,'cedar',bevel=.008)
        m.spindle((.322,.558,0),(.322,.806,0),.034,'oak')
        for i in range(14):
            a=i*tau/14
            m.bar((.143*sin(a),.563,.143*cos(a)),(.389*sin(a+.19),.525,.389*cos(a+.19)),.009,'stone')
    elif kind in ['kiln','oven','bronzeHearth']:baking(m,kind)
    elif kind=='cart':
        for s in SIDES:
            wheel(m,(-.143,.314,s*.306),.305,rot(X,pi/2*s))
            m.plank((.022,.374,s*.208),(1.376,.057,.063),'walnut',.012)
            for i in range(3):m.plank((-.16,.47+i*.082,s*.208),(.968,.077,.034),'oak' if i%2 else 'cedar')
            for x in [-.53,.21]:m.plank((x,.532,s*.237),(.042,.357,.043),'bark')
            m.plank((-.16,.417,s*.102),(.965,.046,.2),'cedar')
            m.bar((.606,.374,s*.207),(.611,.0,s*.207),.045,'walnut')
        m.plank((-.625,.551,0),(.039,.248,.42),'cedar')
        m.spindle((-.143,.314,-.386),(-.143,.314,.386),.037,'oak')
        binder(m,-.191,.451,0,.201)
        crock(m,(.114,.441,.0),.253,'jar0','jug',1,12)
    elif kind=='wheelParts':
        wheel(m,(.0,.057,.0),.305,rot(Y,pi/2))
        wheel(m,(.0,.187,.0),.274,rot(Y,pi*.23))
    else:bundle(m,kind)
