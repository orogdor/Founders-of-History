"""Seats from split logs to curved bolsters and sprung upholstery."""
from math import cos, pi
from joinery import X, Z, SIDES, rot, yaw
from beds import foot, cover
from housewares import cloth_roll


def bench(m, age):
    w=.638
    if age==0:
        for i in SIDES:
            m.plank((.216*i,.104,0),(.09,.209,.204),'bark',.024,rot(Z,.09*i))
        m.plank((0,.239,0),(w,.099,.23),'oak',.028,end=True)
        for i in SIDES:
            for j in range(2):
                m.cord([(i*(.25-.03*j),.212,-.116),(i*(.24-.03*j),.289,-.09),
                        (i*(.24-.03*j),.289,.09),(i*(.25-.03*j),.212,.116)],.007,'rush',4)
        return
    top=[.28,.335,.384,.415,.426,.443,.418][age]
    finish=['bark','cedar','walnut','oak','walnut','iron','slate'][age]
    if age in [3,6]:
        for side in SIDES:
            m.plank((.227*side,top*.468,0),(.05,top*.928,.211),finish,.007,
                    rot(Z,.055*side if age==3 else 0.),end=True)
            if age==3:
                m.plank((.227*side,.022,0),(.086,.042,.237),'walnut',.008)
                m.plank((.223*side,.299,0),(.058,.096,.219),'cedar',.008)
        m.plank((0,.169,0),(.546,.062,.047),'walnut',.004)
    elif age==2:
        for s in SIDES:
            for z in SIDES:
                m.bar((s*.255,.022,z*.104),(s*.135,top-.049,-z*.101),.037,'walnut',.043,.005)
                m.turn((s*.255,0,z*.103),[(0,.031),(.043,.024)],'bronze',7)
        m.spindle((-.266,.165,0),(.266,.165,0),.017,'bronze')
    else:
        for s in SIDES:
            for t in SIDES:
                foot(m,.247*s,.082*t,top-.034,.045,age,finish)
            m.plank((s*.252,.131,0),(.037,.045,.214),finish,.004)
        m.plank((0,.136,0),(.511,.037,.034),finish,.004)
    wood='birch' if age==6 else ('cherry' if age==5 else finish)
    m.plank((0,top-.035,0),(w,.068,.242),wood,.012,end=True)
    if age==1:
        m.plank((0,top+.001,0),(.52,.018,.238),'rush',.004)
    if age in [2,4,6]:
        m.cushion((0,top+.021,0),(.61,.054,.236),{2:'stripe2',4:'brocade0',6:'felt1'}[age],
                  'rice' if age==4 else None,softness=.295)
    if age==4:
        m.plank((0,top-.081,.087),(.518,.073,.023),'walnut',.004,panel='vine0')
    if age==5:
        for x in [-.254,.254]:
            m.bar((x,top-.038,-.07),(x,top+.256,-.11),.033,'iron')
        for i in range(2):
            m.plank((0,top+.144+i*.085,-.082-i*.01),(.603,.075,.028),'cherry',.006,rot(X,-.125))


def stool(m, narrow):
    w=.466 if not narrow else .39
    for s in SIDES:
        for t in SIDES:
            a=(.218*s,0,.202*t)
            b=(.158*s,.352,.151*t)
            m.spindle(a,b,.028,'oak',7,.039)
            m.turn((.165*s,.31,.155*t),[(0,.039),(.021,.042)],'rush',7)
        m.spindle((-.2,.152,s*.179),(.2,.152,s*.179),.019,'cedar')
        m.spindle((.206*s,.107,-.187),(.206*s,.107,.187),.017,'cedar')
    m.plank((0,.361,0),(w,.074,.389),'walnut',.021)
    m.cushion((0,.402,0),(w-.015,.064,.369),'rush','wool',softness=.25)
    for s in SIDES:
        for j in range(-2,3):
            m.cord([(.065*j,.42,s*.138),(.065*j,.395,s*.196),(.065*j,.352,s*.194),
                    (.065*j,.335,s*.166)],.009,'birch',4)
    if narrow:
        from housewares import basket
        for p in m.points:
            p.x=p.x*.9-.134
            p.z*=.86
        basket(m,(.196,0,.042),.121)


def couch(m,kind):
    modern=kind=='springSofa'
    antique=kind=='diningCouch'
    garden=kind=='gardenSeat'
    wood='walnut' if antique or modern else 'oak'
    width=1.582
    z=.257 if garden or kind=='panelSettle' else .338
    for x in SIDES:
        for side in SIDES:
            foot(m,x*.687,z*side*.848,.225 if modern else .33,.094,6 if modern else 2 if antique else 3,wood)
    m.plank((0,.271 if modern else .308,0),(width-.067,.179 if modern else .124,2*z),
            'felt1' if modern else wood,.026,panel='vine0' if antique else None)
    if garden:
        for i in range(5):
            m.plank((0,.396+(.012 if i in [0,4] else 0),(i-2)*.107),(1.593,.054,.102),'cedar' if i in [0,4] else 'oak',.009)
        for s in SIDES:
            m.plank((s*.68,.636,-.251),(.072,.711,.069),'walnut',.009,rot(X,-.137))
            m.plank((s*.69,.536,.201),(.065,.259,.065),'oak',.009)
            m.plank((s*.688,.673,-.012),(.108,.058,.551),'cedar',.014)
        for j in range(3):
            m.plank((0,.587+.141*j,-.228-.021*j),(1.471,.124,.047),'oak',.008,rot(X,-.137))
        arc=[(i*.123,.935+.091*cos(i*.234),-.298) for i in range(-6,7)]
        m.cord(arc,.048,'cedar',7)
        return
    if modern:
        m.cushion((0,.696,-.31),(1.558,.637,.243),'felt1',softness=.283)
        for s in SIDES:
            m.cushion((s*.34,.447,.072),(.683,.201,.726),'felt1','silk2',softness=.275,hollow=.19)
            m.cushion((s*.34,.805,-.174),(.69,.472,.246),'felt1','silk2',rot(X,-.145),softness=.387,hollow=.16)
            m.cushion((s*.716,.485,.0),(.224,.557,.836),'felt1',softness=.303)
            m.cushion((s*.716,.746,.005),(.236,.118,.838),'silk0','felt1',softness=.348)
        m.cushion((-.442,.672,.151),(.344,.161,.356),'border2','ivory',rot(Z,.159) @ rot(X,1.14),softness=.505,hollow=.16)
        m.cushion((.492,.703,.109),(.323,.156,.371),'silk2','ivory',rot(Z,-.277) @ rot(X,1.11),softness=.518)
        return
    if antique:
        m.cushion((0,.438,0),(1.524,.182,.658),'linen','bronze',softness=.24)
        for s in SIDES:
            # S-curved end supports with bronze finials.
            high=.802 if s<0 else .667
            for t in SIDES:
                points=[(.613*s,.39,t*.299),(.74*s,.46,t*.299),(.754*s,high-.156,t*.299),
                        (.73*s,high-.076,t*.299),(.764*s,high-.015,t*.299)]
                m.cord(points,.036,'walnut',8)
                m.turn((.764*s,high,t*.299),[(-.033,.036),(.002,.047),(.044,.014)],'bronze',9)
            cloth_roll(m,(s*.748,high-.043,0),.572,.047,'walnut','bronze',yaw(pi/2))
        cloth_roll(m,(-.548,.628,0),.578,.119,'border1','bronze',yaw(pi/2))
        cover(m,.72,.765,.551,'stripe0','brocade0',center=.07)
        return
    # Panelled settle with a scalloped crest, fielded panels and small drawers.
    for s in SIDES:
        m.plank((s*.712,.675,-.236),(.09,.82,.086),'walnut',.012)
        m.plank((s*.705,.517,.204),(.08,.437,.071),'oak',.011)
        m.plank((s*.708,.714,0),(.124,.077,.583),'cedar',.015)
        m.plank((0,.685+s*.237,-.228),(1.44,.092,.073),'walnut',.01)
    for i in range(-2,3):
        m.plank((i*.259,.681,-.239),(.253,.428,.053),'cedar',.012,panel='carving')
        h=.968+.046*cos(.93*i)
        m.plank((.259*i,h,-.229),(.256,.133,.067),'oak',.016)
    for s in SIDES:
        m.plank((.346*s,.281,.245),(.649,.157,.065),'walnut',.006)
        m.plank((.346*s,.284,.278),(.593,.117,.037),'cedar',.008)
        from housewares import pull
        pull(m,(s*.345,.302,.303),.044)
        m.cushion((s*.343,.431,.033),(.688,.139,.441),'felt0','rice',softness=.276)
    m.cushion((-.489,.624,-.009),(.325,.142,.333),'border1','rice',rot(Z,.126) @ rot(X,1.17))


def seat(m,age,kind):
    if kind=='bench':
        bench(m,age)
    elif kind in ['reedStool','periodSeat']:
        stool(m,kind=='periodSeat')
    elif kind=='periodYardBench':
        for s in SIDES:
            m.plank((.339*s,.179,0),(.113,.348,.296),'oak',.014)
            m.plank((.339*s,.053,0),(.149,.091,.369),'walnut',.012)
        m.plank((0,.172,0),(.891,.085,.077),'walnut',.007)
        m.plank((0,.389,0),(1.,.092,.408),'cedar',.016,end=True)
        m.plank((.094,.445,0),(.345,.023,.404),'rush',.004)
    else:
        couch(m,kind)
