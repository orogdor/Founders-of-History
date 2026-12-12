"""Hand-thrown ware, baskets, bent pulls, flat bread and other tabletop goods."""
from math import sin, cos, pi, tau
from joinery import X, Y, Z, V, SIDES, rot, yaw, I


def crock(m, c, size, glaze='clay', form='jar', handles=1, n=14):
    # Profiles from the foot over the rolled lip and back down the hollow.
    belly = [(0,.46),(.10,.51),(.46,.79),(.96,.91),(1.24,.84),(1.49,.53),
             (1.64,.42),(1.83,.43),(1.85,.54),(1.99,.53),(2.,.40),(1.9,.35),(1.65,.34),(1.16,.65),(.84,.72)]
    if form=='jug':
        belly=[(0,.42),(.06,.53),(.47,.81),(.86,.78),(1.18,.54),(1.34,.32),(1.83,.27),
               (1.96,.4),(2.,.37),(2.,.28),(1.8,.21),(1.4,.22),(1.0,.38)]
    elif form=='cup':
        belly=[(0,.58),(.12,.65),(1.18,.81),(1.43,.93),(1.53,.91),(1.54,.78),(1.34,.73),(.32,.54)]
    elif form=='bowl':
        belly=[(0,.46),(.095,.49),(.35,.8),(.61,1.),(.71,.96),(.71,.85),(.44,.74),(.22,.37)]
    elif form=='pot':
        belly=[(0,.64),(.11,.81),(.59,.98),(.94,.94),(1.17,.77),(1.22,.84),
               (1.31,.84),(1.31,.69),(1.11,.68),(.47,.83)]
    height=max(y for y,_ in belly)
    rim=next(i for i,(y,_) in enumerate(belly) if y==height)
    lining='slip' if glaze in ['clay','slip','jar2','jar0','jar1'] else 'ivory'
    with m.at(c,scale=size/height):
        m.turn((0,0,0),belly[:rim+1],glaze,n,uv_height=True,caps=False)
        m.turn((0,0,0),belly[rim:],[lining]+[glaze]*(len(belly)-rim-2),n,caps=False,tint=.71)
        bottom=belly[-1]
        m.turn((0,bottom[0]-.018,0),[(0,bottom[1]),(.02,bottom[1])],'smoked',n,tint=.62)
        # A slip ring stands just proud of the body.
        a,r=belly[rim-1]
        b=min(height,a+.048)
        m.turn((0,a-.013,0),[(0,r+.01),(b-a+.014,r+.008)],lining,n,caps=False)
        for sign in ([1,-1] if handles==2 else [1] if handles else []):
            path=[(.39,1.71),(.75,1.79),(.97,1.6),(1.,1.32),(.79,1.11)] if form=='jar' else [
                (.29,1.72),(.61,1.78),(.89,1.63),(1.,1.32),(.84,.99),(.58,.93)] if form=='jug' else [
                (.79,1.35),(1.1,1.41),(1.27,1.21),(1.2,.78),(.7,.47)]
            m.cord([(x*sign,y,0) for x,y in path],.102,glaze if glaze!='jar0' else 'clay',6)


def ring(m, c, r, width, finish, axis=I, arc=tau, segments=14, start=0.):
    m.cord([V(c)+axis @ V((cos(start+arc*i/segments)*r,0,sin(start+arc*i/segments)*r))
            for i in range(segments+1)],width,finish,5)


def pull(m, c, size=.055, metal='bronze'):
    with m.at(c,scale=size):
        m.turn((0,0,0),[(0,.62),(.29,.59),(.38,.4)],metal,7,rot(X,pi/2))
        ring(m,(0,-.55,.47),.55,.123,metal,rot(X,pi/2),segments=10)


def bread(m, c, size=.2):
    with m.at(c,scale=size):
        m.cushion((0,.148,0),(1,.31,.64),'loaf',softness=.89,n=10)


def bowl(m, c, size=.2, fill=''):
    with m.at(c,scale=size):
        crock(m,(0,0,0),.35,'jar1' if fill else 'slip','bowl',0,12)
        if fill:
            for i in range(6):
                a=tau*i/5
                fruit=(.25*cos(a),.34,.25*sin(a)) if i<5 else (0,.44,0)
                color=['honey','clay','loaf','honey','leaf','book'][i]
                m.turn(fruit,[(-.102,.067),(-.018,.123),(.068,.112),(.105,.048)],color,6)


def basket(m, c, radius=.17, lift=False, full=False, grain=False):
    with m.at(c,scale=radius):
        m.turn((0,0,0),[(0,.63),(.11,.74),(.98,.96),(1.04,1.),(1.09,.92),(.96,.86),(.18,.62)],
               'wicker',16,uv_height=True)
        for y,r in [(.09,.74),(.85,.94),(1.04,.98)]:
            ring(m,(0,y,0),r,.060,'birch',segments=16)
        if lift:
            ring(m,(0,.91,0),.94,.07,'oak',rot(X,-pi/2),pi,12)
        else:
            for sign in SIDES:
                ring(m,(.87*sign,.88,0),.33,.059,'cedar',rot(Y,pi/2) @ rot(X,-pi/2),pi,7)
        if full:
            m.turn((0,.91,0),[(0,.84),(.19,.62),(.23,.18)],'maize' if grain else 'moss',12)
            if grain:
                if m.reduced:
                    return
                for i in range(38):
                    a=i*2.4
                    d=.11*i**.5
                    m.turn((d*cos(a),1.146-.084*d,d*sin(a)),[(-.036,.025),(0,.068),(.033,.029)],
                           ['honey','rice','slip'][i%3],5,yaw(i),oval=.5)
                return
            for i in range(13):
                angle=2.4*i
                d=.18*(i**.5)
                r=.207
                m.turn((d*cos(angle),1.16-.16*d,d*sin(angle)),
                       [(-r*.76,r*.69),(.036,r),(.8*r,r*.59)],
                       ['clay','honey','book','leaf'][i%4],6)


def cloth_roll(m, c, length, radius, fabric='linen', tie='hide', axes=I):
    with m.at(c,axes):
        m.turn((0,0,0),[(-length*.50,radius*.92),(-length*.45,radius),
                (length*.45,radius),(length*.50,radius*.92)],fabric,10,rot(Z,-pi/2),uv_height=True)
        for sign in SIDES:
            m.turn((sign*length*.30,0,0),[(-length*.028,radius*1.065),(length*.028,radius*1.065)],tie,10,rot(Z,-pi/2),caps=False)
            m.turn((sign*length*.503,0,0),[(-.002,radius*.46),(.002,radius*.46)],'wool',9,rot(Z,-pi/2))


def barrel(m, c, radius=.19):
    with m.at(c,scale=radius):
        n=14
        rows=[(0.,.825),(.23,.89),(1.08,1.),(1.86,.89),(2.12,.825)]
        for i in range(n):
            def stave(a,r,y):
                return r*cos(a*tau/n),y,r*sin(a*tau/n)
            for (y,r),(z,s) in zip(rows,rows[1:]):
                m.face([stave(i,r,y),stave(i,s,z),stave(i+1,s,z),stave(i+1,r,y)],
                       ['oak','cedar','oak','walnut'][i%4],[(y/2.12,0),(z/2.12,0),(z/2.12,1),(y/2.12,1)],1.)
        m.turn((0,0,0),[(2.04,.83),(2.11,.83)],'oak',n)
        for y,r in [(.12,.889),(.54,.96),(1.56,.96),(1.98,.89)]:
            slope=.013 if y<1. else -.013
            m.turn((0,y,0),[(-.067,r-slope),(.067,r+slope)],'iron',n,caps=False)
        for i in [-2,-1,0,1,2]:
            m.plank((0,2.117,i*.29),((.78**2-(abs(i)*.29+.10)**2)**.5*2,.03,.27),'cedar' if i%2 else 'oak',0)
        ring(m,(0,2.108,0),.805,.055,'walnut',segments=n)
        m.turn((.21,2.12,.39),[(0,.121),(.052,.098)],'ash',9)


def book(m,c,size,cover='book',tilt=0.):
    with m.at(c,yaw(tilt)):
        w,h,d=size
        m.plank((0,h*.5,0),(w*.95,h*.8,d*.95),'rice',0)
        for y in [.08*h,.92*h]:
            m.plank((0,y,0),(w,h*.16,d),cover,0)
        m.plank((-.49*w,.5*h,0),(w*.06,h,d),cover,0)
