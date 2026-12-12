"""Silhouette levels. The Godot importer folds these into the same draw surface.

A fully modelled handle, leaf or turned foot makes little sense at twenty
pixels per metre. Re-run the joinery at a lower resolution, keeping the
fabric panels, colours, frame and overall outline instead.
"""
from joinery import I, V, Work, SIDES


class Outline(Work):
    reduced=True

    def __init__(self,key,far):
        super().__init__(key)
        self.far=far
        self.limit=.052 if far else .021

    def plank(self,c,size,wood='oak',bevel=0,axes=I,**kwargs):
        a,b,d=sorted(t*self.scale for t in size)
        if b<self.limit*.427 or d<self.limit*1.53 or a<self.limit*.179:
            return
        if self.far and a<.018 and b<.12 and d<.28:
            return
        super().plank(c,size,wood,0,axes,**kwargs)

    def turn(self,c,profile,finish,n=12,axes=I,**kw):
        diameter=max(abs(x[1]) for x in profile)*2*self.scale
        length=abs(profile[-1][0]-profile[0][0])*self.scale
        if (diameter<self.limit*.8 and length<.19) or (length<.5*self.limit and diameter<self.limit*4.):
            return
        tex=finish if isinstance(finish,str) else finish[len(finish)//2]
        if self.far and min(length,diameter)<.04 and max(length,diameter)<.145:
            return
        if len(profile)>2:
            high=max(range(len(profile)),key=lambda i:profile[i][0])
            end=high if high>0 else len(profile)-1
            belly=max(range(end+1),key=lambda i:profile[i][1])
            indices=sorted({0,end,belly})
            if not self.far and end>=5:
                indices=sorted(set(indices+[end//3,2*end//3]))
            profile=[profile[i] for i in indices]
        sides=6 if diameter>.171 or (not self.far and diameter>.09) else 4
        if not self.far and diameter>.29:
            sides=8
        super().turn(c,profile,tex,min(n,sides),axes,**kw)

    def cord(self,points,radius,finish,sides=5):
        if radius*self.scale < (.013 if self.far else .009) and (V(points[0])-V(points[-1])).length*self.scale<.26:
            return
        ps=list(map(V,points))
        if (ps[0]-ps[-1]).length<.002:
            if self.far or len(ps)<6:
                return
            ps=ps[:-1:2]+[ps[0]]
        elif len(ps)>4:
            ps=ps[:-1:2]+[ps[-1]]
        super().cord(ps,radius,finish,3)

    def cloth(self,sample,cols,rows,fabric,tint=1.,reverse=False):
        super().cloth(sample,min(cols,2 if self.far else 5),
                      min(rows,3 if self.far else 5),fabric,tint,reverse)

    def cushion(self,c,size,fabric,trim=None,axes=I,**kwargs):
        w,h,d=size
        # The blanket on the beds must remain visible over the box mattress.
        if self.name.startswith(('bed','norseSleepingBench')) and w>.82:
            h*=.68
        super().plank(c,(w,h,d),fabric,0,axes)

    def occlusion(self):
        # Keep a soft contact gradient. The small-scale creases have vanished.
        return [.78+.18*min(1.,p.y/.3) for p in self.points]


def tiny(m,kind,age):
    """Broad forms for objects made of many separate small parts."""
    if kind in ['shelf','periodPantry','bookshelf','periodPottery','scrollPress']:
        archive=kind in ['bookshelf','scrollPress']
        wood=['bark','cedar','oak','walnut','cherry','smoked','ash'][age]
        w=.85 if not archive else 1.02
        d=.326
        levels=[2,2,3,3,4,4,4][age]
        rise=.341 if archive else .363
        if kind in ['periodPottery','periodPantry']:
            w=.724
            levels=2
            rise=.321
        if kind=='scrollPress':
            w=1.153
            levels=4
            d=.516
        h=levels*rise+.154
        for sign in SIDES:
            m.plank((sign*w*.46,h*.5,0),(.07,h,d),wood)
        m.plank((0,h*.53,-d*.437),(w,h*.917,.047),wood)
        for j in range(levels+1):
            m.plank((0,.15+j*rise,0),(w+.037,.047,d+.019),wood)
            if j<levels:
                for i in SIDES:
                    t='rice' if archive and age<3 else 'book' if archive else 'jar1' if i<0 else 'clay'
                    if archive:
                        m.plank((i*w*.21,.201+j*rise+.09,0),(w*.369,.22,.21),t)
                    else:
                        m.turn((i*w*.21,.17+j*rise,0),[(0,.073),(.132,.108),(.222,.059)],t,5,uv_height=True)
        return True
    if kind in ['chest','paintedCoffer']:
        s=1. if kind=='paintedCoffer' else .528
        wood=['bark','cedar','oak','walnut','cherry','smoked','ash'][age]
        with m.at((0,0,0),scale=s):
            m.plank((0,.347,0),(1.095,.612,.559),wood,
                    panel='paint1' if kind=='paintedCoffer' else 'carving' if age in [3,4] else wood)
            m.plank((0,.673,0),(1.16,.128,.541),wood)
            for i in SIDES:
                m.plank((i*.401,.382,0),(.091,.727,.575),'bronze' if age in [2,4] else 'iron' if age>=3 else 'rush')
        return True
    if kind in ['basket','periodWillowBasket','grain','periodWeaving']:
        r={'basket':.155,'periodWillowBasket':.261,'grain':.213,'periodWeaving':.152}[kind]
        for x in ([-.167,.167] if kind=='periodWeaving' else [0]):
            m.turn((x,0,0),[(0.,.688*r),(1.06*r,r)],'wicker',6)
            m.turn((x,r,0),[(0.,r*.872),(.27*r,r*.613)],
                   'maize' if kind=='grain' else 'felt1' if kind=='periodWeaving' else 'honey',6)
        return True
    if kind in ['fire','norseHearth']:
        if kind=='fire':
            m.turn((0,0,0),[(0,.293),(.101,.282),(.14,.226)],'stone',8)
            m.turn((0,.091,0),[(0,.178),(.171,.085),(.251,.021)],'ember',6)
        else:
            m.plank((0,.066,0),(1.605,.123,.761),'coal')
            for i in SIDES:
                m.plank((0,.078,i*.301),(1.665,.156,.159),'stone')
                for t in SIDES:
                    m.spindle((i*.629,0,t*.178),(i*.623,.849,0),.036,'walnut',4)
                m.turn((i*.371,.108,0),[(0,.168),(.13,.066),(.217,.012)],'ember',6)
            m.spindle((-.681,.807,0),(.68,.807,0),.038,'oak',4)
            m.spindle((0,.819,0),(0,.48,0),.024,'iron',4)
            m.turn((0,.284,0),[(0,.107),(.11,.166),(.217,.12)],'iron',6)
        return True
    if kind in ['arbor','herbTrough']:
        if kind=='arbor':
            for t in SIDES:
                for j in SIDES:
                    m.plank((.945*t,.953,.48*j),(.1,1.906,.1),'walnut')
                m.plank((0,1.915,.48*t),(2.242,.119,.1),'oak')
            for i in range(-2,3):
                m.plank((i*.421,2.067,0),(.448,.165,.992+.152*(i%2)),'leaf')
        else:
            m.plank((0,.19,0),(1.533,.31,.662),'cedar')
            for i in range(-2,3):
                m.turn((.281*i,.328,0),[(0,.119),(.236,.137),(.279,.065)],'leaf',5)
        return True
    return False
