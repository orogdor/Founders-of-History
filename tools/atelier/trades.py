"""Small-scale joinery that previously lived outside the household collections."""
from math import sin,cos,pi,tau
from joinery import X,Y,Z,V,SIDES,rot
from housewares import crock
KINDS=['sawBench','bronzeToolBench','bronzeCrucibleRack','bronzeQuenchTrough','manger',
       'trough','periodMarket','periodCraft','stall','bronzePaintedJar','tanningVat',
       'aegeanAmphoraRack','jewelBench','labCabinet','storagePithos']
def frame(m,w,d,h):
    for i in SIDES:
        for j in SIDES:
            x=i*(w*.5-.058);z=j*(d*.5-.061)
            m.bar((x+.018*i,0,z+.01*j),(x,h,z),.063,'bark',bevel=.008)
            m.spindle((x,h-.168,z),(x,h-.133,z),.051,'rush')
        m.plank((0,h-.097,i*(d*.5-.062)),(w-.066,.091,.046),'walnut')
        m.plank((i*(w*.5-.063),.174,0),(.038,.044,d-.064),'oak')
        m.plank((i*(w*.5-.063),h-.059,0),(.081,.056,d-.032),'cedar')
    for n in range(4):
        m.plank((0,h-.026,(n-1.5)*(d/4)),(w,.052,d/4-.002),['oak','ash','oak','cedar'][n],.006,end=True)
def goods(m,y,w,d,merchant=False):
    for i in [-1,0,1]:
        s=.162+.025*sin(i*1.1)
        p=(w*.292*i,y,-d*.188)
        crock(m,p,s,('jar1' if merchant else 'clay') if i else 'jar0','jug' if i else 'pot',1,12)
        m.turn((p[0],y,d*.169),[(0,.063),(.025,.081),(.046,.089),(.052,.08),(.01,.06)],'wicker',11)
        for j in range(5):
            m.turn((p[0]+.038*sin(j*tau/5),y+.025+(j%3)*.008,d*.169+.035*cos(j*tau/5)),[(0,.013),(.016,.023),(.037,.012)],['honey','maize','jade'][i+1] if merchant else 'copper',6)
def craft(m,kind):
    if kind=='storagePithos' or kind=='bronzePaintedJar':
        h=.734 if kind=='storagePithos' else .582
        crock(m,(0,0,0),h,'jar1' if kind=='bronzePaintedJar' else 'jar0','jar',2,20)
        return
    if kind in ['manger','trough','bronzeQuenchTrough']:
        w,d=(1.27,.422) if kind=='manger' else (.945,.397) if kind=='trough' else (.704,.45)
        for s in SIDES:
            for j in SIDES:
                m.bar((s*w*.342,.016,j*(d*.5-.033)),(s*w*.342,.358,-j*.148),.043,'bark',bevel=.007)
            m.plank((0,.241,s*(d*.5-.043)),(w,.23,.041),'cedar',.009,rot(X,.191*s))
            m.plank((s*(w*.5-.038),.242,0),(.048,.22,d-.072),'walnut')
        m.plank((0,.137,0),(w-.084,.046,d-.076),'oak')
        m.plank((0,.302,0),(w-.121,.025,d-.112),'straw' if kind=='manger' else 'jade')
        if kind=='manger':
            for j in range(29):
                x=(j/29-.5)*1.07
                m.spindle((x,.284,.061*sin(j)),(x+.086*cos(j),.421+.064*sin(j*9),.141*cos(j)),.016,'straw',5,.005)
        return
    if kind=='tanningVat':
        m.turn((0,0,0),[(0,.377),(.36,.394),(.37,.354),(.10,.302)],'walnut',24)
        for i in range(18):
            r=i*tau/18
            m.plank((sin(r)*.39,.206,cos(r)*.39),(.129,.409,.037),'oak' if i%3 else 'cedar',.005,rot(Y,r))
        for y in [.086,.321]:m.turn((0,y,0),[(0,.422),(.034,.422)],'bronze',23,caps=False)
        m.turn((0,.266,0),[(0,.352),(.012,.352)],'hide',21)
        return
    if kind in ['bronzeCrucibleRack','aegeanAmphoraRack','labCabinet']:
        vertical=kind=='bronzeCrucibleRack'
        w=1.006 if vertical else 1.49 if kind=='aegeanAmphoraRack' else 1.244
        h=1.025 if vertical else 1.16 if kind=='aegeanAmphoraRack' else 1.53
        with m.at((0,0,0),rot(Y,pi*.5 if vertical else 0)):
            for a in SIDES:
                for s in SIDES:m.plank((a*(w/2-.046),h/2,s*.144),(.062,h,.062),'walnut')
            for n in range(3):
                y=.097+n*h*.303
                m.plank((0,y,0),(w,.051,.365),'cedar')
                m.plank((0,y+.021,.178),(w,.068,.018),'carving' if n==0 else 'oak')
                for i in range(3):
                    crock(m,((i-1)*w*.27,y+.027,0),h*(.21 if i else .24),
                        'slip' if vertical else 'jar'+str((i+n)%3),'pot' if vertical else 'jug',1,9)
            if kind=='labCabinet':
                m.plank((0,h*.5,-.177),(w-.026,h,.03),'smoked')
                m.plank((0,h,0),(w,.042,.381),'oak')
        return
    if kind=='sawBench':
        for s in SIDES:
            for j in SIDES:
                m.bar((s*.519,.02,j*.306),(s*.519,.613,-.072*j),.076,'bark',bevel=.012)
            m.plank((s*.519,.552,0),(.135,.076,.571),'cedar')
        m.plank((0,.239,0),(1.24,.076,.081),'walnut')
        for k in range(4):
            m.plank((.026*sin(2*k),.627+k*.061,0),(1.557-k*.088,.057,.399),'ash' if k%2 else 'oak',.006,end=True)
        for x in [-.5,.51]:
            for dx in [-.011,.011]:m.cord([(x+dx,.596,-.22),(x+dx,.862,-.21),(x+dx,.862,.21),(x+dx,.596,.22)],.009,'rush',5)
        return
    stall=kind=='stall'
    market=kind in ['periodMarket','stall']
    w,d,h=(1.23,.557,.742) if kind in ['bronzeToolBench','jewelBench','stall'] else (.808,.474,.636)
    frame(m,w,d,h)
    goods(m,h,w,d,market)
    if market:
        m.plank((0,h-.197,d*.49),(w*.63,.344,.024),'brocade1',.007)
    if stall:
        for i in SIDES:
            for j in SIDES:
                m.spindle((i*.566,h-.09,j*.245),(i*.566,1.899,j*.245),.03,'bark')
            m.plank((i*.544,1.843,0),(.06,.069,.609),'cedar')
        for j in SIDES:
            m.plank((0,1.893,j*.241),(1.24,.065,.048),'oak')
        for i in range(9):
            x=(i-4)*.142
            m.plank((x,1.943,0),(.143,.034,.617),'linen' if i%2 else 'border0')
            m.plank((x,1.869,.293),(.141,.15+.019*sin(i),.023),'linen' if i%2 else 'paint0')
