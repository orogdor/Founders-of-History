"""Small craft, troop ferries and fighting galleys in the merchant rig format."""
from hulls import Rig, hull, mast, DECK, WIDTH, deckhand
from workshop import DARK, OAK, PLANK, GOLD, ROPE, RED, TEAL, FLAG, LINEN, BRIGHT

KINDS = ("fishing_boat", "dispatch", "transport", "warship", "ram_galley")


def make(kind, era):
    age = 0 if kind == "fishing_boat" else 1 if kind in ("dispatch", "warship", "ram_galley") else era
    m = Rig("Body")
    hull(m, age)
    h, w = DECK[age], WIDTH[age]
    battle = kind in ("warship", "ram_galley")
    colors = [TEAL, RED] if era == 1 else [RED, DARK]
    if not age:
        for z in (-2.4, -.35, 1.65):
            m.box((0, h, z), (1.51, .1, .32), PLANK)
        m.cask((0, .1, -1.42), .66)
        m.crate((0, .15, 2.45), .72)
        for i in range(2 if era == 2 else 1):
            x = .5 - i
            m.beam((x, h, 1.6), (x*2.7, 2.35, 3.94), .035, BRIGHT, True)
            m.line((x*2.7, 2.35, 3.94), (x*3.1, .01, 4.1), .03, .009)
    else:
        mast(m, .55, 4.65 if battle else 5.85, age, 4.2 if battle else 4.87, 2.51 if battle else 3.48, .32, era == 2)
        for side in (-1, 1):
            m.beam((side*.38, h+.67, -3.1), (side*1.12, -.46, -4.85), .058, OAK, True)
            m.oval((side*1.09, -.38, -4.82), (.08, .42, .22), PLANK, 8, 4)
        if era == 2:
            m.path([(0,h,-4.5),(0,h+1.05,-5.14),(0,h+1.56,-4.78),(0,h+1.49,-4.35)], [.23,.15,.12,.064], GOLD, 7)
        if kind == "transport":
            for z in (-2.7, -1.84, 1.66, 2.52):
                m.box((0, h+.16, z), (w*1.43,.17,.42), PLANK)
            for x in (-.62,.62):
                m.cask((x, h, -.78), .77)
            for z in (-3.05,-1.47):
                for x in (-.91,.91):
                    m.beam((x,h,z),(x,h+1.31,z),.055,OAK)
            m.box((0,h+1.34,-2.26),(2.14,.11,1.9), LINEN)
            for x in (-1,1):
                m.box((x,h+1.27,-2.26),(.14,.19,1.89), FLAG)
        if battle:
            m.box((0,h+.25,-2.84),(1.78,.44,1.57),OAK)
            for side in (-1,1):
                for j in range(7):
                    z = -2.13+j*.706
                    x = side*(1.38-.043*z*z)
                    m.oval((x,h+.29,z),(.096,.328,.328), colors[j%2], 10, 5)
                    m.oval((x+side*.074,h+.29,z),(.067,.135,.135), GOLD, 7, 4)
            if kind == "ram_galley":
                m.path([(0,.24,4.23),(0,.22,5.08),(0,.13,6.17)],[.36,.259,.035], GOLD, 8)
                for side in (-1,1):
                    m.oval((side*.38,h+.16,4.42),(.18,.17,.32), LINEN, 9, 5)
                    m.oval((side*.494,h+.16,4.42),(.108,.113,.145), DARK, 8, 4)
    count = {"dispatch":4, "warship":6, "ram_galley":9, "fishing_boat":1, "transport":0}[kind]
    for i in range(count):
        z = (i-(count-1)*.5)*min(1.05,4.7/max(1,count-1))
        for side in (-1,1):
            start=len(m.v)
            reach = 3.23 if age else 2.08
            m.beam((side*w*.58,h+.25,z),(side*reach,.05,z),.044,OAK,True)
            m.oval((side*reach,.04,z),(.38,.066,.132),BRIGHT,8,4)
            m.mark(start,5 if age else 4,z)
    if kind == "fishing_boat":
        deckhand(m, 0, h, -.36, 1.53, TEAL, True)
    elif kind == "transport":
        deckhand(m, -.68, h, 3.13, 1.03, RED)
        deckhand(m, .34, h, -2.25, 1.02, LINEN)
    else:
        deckhand(m, 0, h+(.46 if battle else .08), -3.02, .94, RED if battle else TEAL, False, battle)
        for i in range(count):
            z=(i-(count-1)*.5)*min(1.05,4.7/max(1,count-1))
            for side in (-1,1):
                deckhand(m, side*.73, h-.04,z,.83,LINEN if i%2 else TEAL,True)
    return [m]
