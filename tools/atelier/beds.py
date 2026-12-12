"""One sleeping footprint, several forms of joinery, woven covers and bedding."""
from math import sin, cos, pi

from joinery import Z, SIDES, rot, yaw
from housewares import cloth_roll


def cover(m, width, depth, y, fabric, edge, fur=False, center=.11):
    # The sides fall over the mattress. Leave an uneven edge at the foot.
    def sample(u,v):
        b=2.*v-1.
        a=2.*u-1.
        drop=max(0.,(abs(b)-.66)/.34)
        flounce=(.50+.32*sin(u*13.+1)+.14*sin(u*43.))
        x=center+a*width*.5+(.012*sin(v*9.)+.006*cos(v*22.))*(1.-u*.6)
        top=y-.014*b*b+.008*sin(u*27.-v*4.)+.006*cos(v*5.+u*9.)
        z=(b*(1.-.165*drop**1.7))*depth*.592
        if fur:
            top+=.006*sin(v*47.+u*41.)
            x+=.009*cos(29.*v)
        return x,top-.104*drop**1.27*(.87+.28*flounce),z+.009*flounce*drop
    m.cloth(sample,14,12,fabric)
    # A folded return and rolled binding sit proud of the cloth.
    def fold(u,v):
        x,h,z=sample(.174*u,v)
        return x,h+.007+.009*sin(u*pi),z
    m.cloth(fold,4,12,edge)
    for u in [.016,.17,.98]:
        points=[]
        for i in range(13):
            x,h,z=sample(u,i/12.)
            points.append((x,h+(.011 if u<.3 else .003),z))
        m.cord(points,.0045,'wool' if fur else 'rice',4)


def foot(m,x,z,y,w,age,wood):
    if age in [0,1]:
        m.spindle((x,0,z),(x*.98,y,z*.95),w*.58,wood,7,w*.48)
        for v in [.76,.88]:
            m.turn((x*.986,y*v,z*.96),[(-.009,.61*w),(.009,.61*w)],'rush',7)
    elif age in [2,4,5]:
        form=[(0,.52),(.08,.57),(.14,.43),(.23,.41),(.31,.60),(.47,.59),
              (.67,.32),(.73,.59),(.84,.59),(.88,.43),(1.,.51)]
        m.turn((x,0,z),[(h*y,r*w) for h,r in form],
               ['bronze' if j in [0,6] else wood for j in range(len(form)-1)],8,smooth=False)
    else:
        s=.012 if age==6 else .0
        m.bar((x+s*(1 if x>0 else -1),.005,z),(x,y,z),w,wood,bevel=.004)


def bed(m, age, longhouse=False):
    height=[.081,.19,.246,.22,.266,.245,.184][age]
    finish=['bark','cedar','walnut','oak','walnut','iron','birch'][age]
    edge=['fur','stripe2','stripe0','brocade0','brocade1','stripe1','linen'][age]
    sheet=['hide','linen','linen','wool','linen','ivory','ivory'][age]
    fabric=['fur','border0','border1','stripe0','border1','stripe1','felt1'][age]
    if longhouse:
        height=.26
        fabric='border2'
        edge='fur'
    if age==0:
        m.cushion((0,.048,0),(.988,.08,.464),'straw',softness=.54)
        for s in SIDES:
            m.spindle((-.467,.049,.216*s),(.467,.049,.216*s),.029,'bark',8)
        m.cushion((0,.095,0),(.94,.077,.455),'hide',softness=.46)
        cloth_roll(m,(-.343,.161,0),.35,.056,'wool','hide',yaw(pi*.49))
        cover(m,.68,.496,.158,'fur','hide',True,.122)
        return
    for s in SIDES:
        for t in SIDES:
            foot(m,s*.438,t*.197,height,.052 if age==5 else .062,age,finish)
    if age==1:
        for s in SIDES:
            m.spindle((-.47,height-.017,.213*s),(.47,height-.017,.213*s),.026,finish,9)
            for x in [-.41,-.372,.372,.41]:
                m.turn((x,height-.017,.213*s),[(-.011,.03),(.011,.03)],'rush',8,rot(Z,pi/2))
        m.plank((0,height-.007,0),(.893,.034,.41),'wicker')
    else:
        m.plank((0,height-.045,0),(.94,.08,.463),finish,.011, panel='vine0' if age==4 else None)
        if age in [2,3,4]:
            m.plank((0,height-.062,0),(.96,.014,.47),'bronze' if age==2 else 'cedar',.003)
    if age in [2,3,4]:
        # Side-view timber and turned finials. Keep the highest flourish
        # low enough to clear the sloping roof of a narrow street house.
        for s in SIDES:
            end=s<0
            h=height+([0,0,.24,.31,.59][age] if end else [.0,.0,.161,.126,.29][age])
            for t in SIDES:
                x=s*.465
                z=t*.212
                m.plank((x,(h+height-.067)*.5,z),(.054,h-height+.067,.052),finish,.007)
                m.turn((x,h,z),[(0,.042),(.019,.04),(.028,.023),(.046,.029),(.069,.008)],
                       'bronze' if age in [2,4] else 'cedar',8)
            if end or age==4:
                with m.at((s*.464,height,0),yaw(-s*pi/2)):
                    m.plank((0,(h-height)*.5,0),(.41,h-height,.043),finish,.007,
                            panel='carving' if age==3 else 'paint1' if age==4 else 'vine2')
                    m.plank((0,h-height,0),(.426,.041,.067),'cedar' if age==3 else 'bronze',.006)
                    if end and age==4:
                        crest=[(-.20,h-height+.02,0),(-.12,h-height+.039,0),
                               (0,h-height+.09,0),(.12,h-height+.039,0),(.20,h-height+.02,0)]
                        m.cord(crest,.021,'walnut',6)
        if age==3:
            m.plank((.454,height+.025,0),(.05,.074,.424),'oak')
    elif age==5:
        for s in SIDES:
            h=height+(.36 if s<0 else .217)
            x=s*.448
            path=[(x,height-.029,-.218),(x,h-.06,-.218),(x,h,-.188),
                  (x,h+.025,0),(x,h,.188),(x,h-.06,.218),(x,height-.029,.218)]
            m.cord(path,.015,'iron',7)
            for i in range(-2,3):
                m.spindle((x,height,i*.072),(x,h+.023-.01*abs(i),i*.072),.007,'iron',6)
            for t in SIDES:
                m.turn((x,h,.181*t),[(-.023,.012),(0,.026),(.025,.013)],'bronze',8)
    elif age==6:
        m.cushion((-.455,height+.147,0),(.372,.082,.478),'silk1',axes=rot(Z,pi/2),softness=.23)
        m.plank((0,height-.039,0),(.941,.078,.469),'slate')
    m.cushion((0,height+.044,0),(.89,.096,.438),sheet,softness=.255)
    if age in [1,2]:
        cloth_roll(m,(-.329,height+.148,0),.347,.065,edge,'wool' if age==1 else 'bronze',yaw(pi*.5))
    else:
        m.cushion((-.318,height+.13,.008),(.217,.116,.331),sheet,'wool',
                  axes=yaw(-.079) @ rot(Z,-.145),softness=.531)
    cover(m,.625,.493,height+.114,fabric,edge,False,.119)
    if age==6:
        m.cushion((-.287,height+.196,.058),(.158,.066,.224),'stripe2',axes=rot(Z,-.44))
    if longhouse:
        for z in SIDES:
            m.plank((0,height-.137,.211*z),(.923,.098,.029),'cedar',.006)

        # The wall bench has a larger reservation than the freestanding bed.
        for point in m.points:
            point.x *= 1.44
            point.z *= 1.42
