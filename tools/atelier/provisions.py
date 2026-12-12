"""Pottery, bread, mixing bowls, stores, woven willow and the water stand."""
from joinery import Z, SIDES, rot, yaw
from housewares import crock, bowl, bread, basket, barrel, cloth_roll, ring


def pottery(m, kind,age):
    if kind=='jar':
        if age==0:
            crock(m,(0,0,0),.241,'clay','pot',0,12)
            ring(m,(0,.205,0),.149,.013,'slip',segments=12)
        else:
            crock(m,(0,0,0),.34,['clay','jar0','jar1','clay','jar2','jade','glaze'][age],
                  'jar' if age<4 else 'jug',int(age>=4) or 2)
    elif kind=='householdJar':
        crock(m,(0,0,0),.574,'jar0','jar',2,16)
        m.turn((0,.565,0),[(0,.163),(.026,.168),(.067,.064),(.089,.037),(.102,.054)],'clay',14)
        ring(m,(0,.508,0),.126,.013,'rush')
    elif kind=='jarCradle':
        for s in SIDES:
            for t in SIDES:
                m.bar((s*.569,0,t*.195),(s*.508,.389,t*.144),.072,'walnut',bevel=.007)
            m.plank((s*.537,.304,0),(.079,.067,.439),'oak')
            m.plank((0,.327,s*.184),(1.282,.085,.064),'cedar',.009,panel='carving')
        m.plank((0,.229,0),(1.26,.094,.355),'walnut',.016)
        for i in range(3):
            with m.at(((i-1)*.412,.275,0),yaw((1-i)*.37)):
                crock(m,(0,0,0),[.426,.341,.401][i],['jar0','jar1','jar2'][i],'jar',0 if i==1 else 2,12)
    elif kind=='periodWaterStand':
        m.plank((0,.086,0),(.746,.17,.415),'stone',.026)
        m.plank((0,.196,0),(.809,.078,.469),'limestone',.024)
        crock(m,(-.193,.233,-.016),.394,'clay','jar',2,13)
        crock(m,(.196,.233,-.059),.336,'jar2','jug',1,12)
        crock(m,(.071,.235,.133),.091,'slip','bowl',0,10)
    elif kind=='periodHearthKit':
        crock(m,(-.099,0,-.076),.266,'clay','jar',0,11)
        crock(m,(.112,0,.065),.106,'slip','bowl',0,10)
        m.spindle((.086,.034,.022),(.239,.155,-.175),.021,'oak',7,.016)
        m.spindle((-.248,.018,.129),(.016,.022,.184),.027,'bark',7,.02)
        m.spindle((-.216,.015,.152),(-.035,.029,.094),.017,'cedar',6)


def larder(m):
    for s in SIDES:
        for t in SIDES:
            m.plank((s*.344,.389,t*.149),(.065,.781,.069),'walnut')
        m.bar((s*.348,.247,-.14),(s*.348,.741,.14),.036,'cedar')
    for h in [.18,.546,.789]:
        m.plank((0,h,0),(.791,.053,.364),'oak',.008,end=True)
    crock(m,(-.19,.206,0),.266,'jar0','jar',2,11)
    crock(m,(.146,.206,0),.261,'clay','jar',1,10)
    for i in range(2):
        bread(m,(-.167,.573+i*.079,0),.275-i*.033)
    for i in range(3):
        crock(m,(.164,.575+i*.031,0),.089,'slip' if i%2 else 'clay','bowl',0,9)
    crock(m,(-.199,.817,0),.266,'clay','jug',1,12)
    bowl(m,(.144,.817,0),.286,'fruit')


def crate(m):
    for a,h in [(0,0),(.104,.342)]:
        with m.at((0,h,0),yaw(a),scale=.94 if h else 1.):
            m.plank((0,.169,0),(.534,.314,.402),'walnut',0)
            for s in SIDES:
                for t in SIDES:
                    m.plank((s*.272,.172,t*.204),(.061,.347,.067),'oak',.006)
                for i in range(3):
                    m.plank((0,.07+i*.102,s*.201),(.502,.098,.03),'oak' if i%2 else 'cedar',0)
                m.plank((s*.265,.155,0),(.032,.153,.353),'oak',0)
                m.bar((-.241,.024,s*.221),(.241,.302,s*.221),.041,'walnut',.042)
                m.plank((s*.137,.325,0),(.269,.038,.391),'cedar',.005)


def provision(m,age,kind):
    if kind=='barrel':
        barrel(m,(0,0,0),.188)
    elif kind=='crate':
        crate(m)
    elif kind=='periodPantry':
        larder(m)
    elif kind=='periodWillowBasket':
        basket(m,(0,0,0),.262,True,True)
    elif kind=='grain':
        basket(m,(0,0,0),.213,False,True,True)
    elif kind=='basket':
        basket(m,(0,0,0),.157,False,True)
    elif kind=='scrolls':
        for i,(z,h) in enumerate([(-.096,.045),(.0,.045),(.098,.045),(-.035,.123),(.053,.126)]):
            cloth_roll(m,(m.r.uniform(-.031,.032),h,z),.427,.046,
                       'parchment' if i%2 else 'rice','book' if i%3 else 'jade',yaw(m.r.uniform(-.091,.091)))
    elif kind=='periodWeaving':
        for i in SIDES:
            basket(m,(i*.175,0,-.076),.159,False)
            for j in range(4):
                x=.054*(1 if j%2==0 else -1)
                z=.053*(-1 if j<2 else 1)
                m.turn((i*.175+x,.175,-.076+z),[(-.052,.024),(-.03,.051),(.013,.054),(.049,.031)],
                       ['linen','felt1','felt2','felt0'][j],9,axes=rot(Z,j*1.3))
        cloth_roll(m,(0,.09,.158),.595,.092,'brocade1','rush',yaw(.042))
    else:
        pottery(m,kind,age)
