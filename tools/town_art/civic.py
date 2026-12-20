"""Public spaces for Founders of History. Run in Blender, in metres, Y up, +Z front."""
import sys
from math import cos, sin, tau, pi
from pathlib import Path

import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "merchant_art"))
from workshop import Part, shade, V, OAK, DARK, BRIGHT, ROPE, PLANK, GOLD, INK, IRON, LINEN, TEAL, RED

STONE = "908375"
SAND = "d1b386"
SLATE = "465765"
COPPER = "986337"
PALE = "eee1c8"
MOSS = "526532"
HONEY = "ffd885"
BARK = "633c26"
BRICK = "a65739"
BLACK = "26292c"
GLASS = "9acdda"
AGES = ("hearth", "sun", "forum", "guild", "garden", "clock", "civic")
WOOD = [BARK, OAK, "97532c", "855136", "783324", "a24d29", "bd7940"]
POST = [BARK, OAK, "896336", DARK, "286762", "21343a", "475866"]
TRIM = [ROPE, COPPER, GOLD, "ce9541", "dabb5e", "b99761", "ced3ce"]
MASON = [STONE, "b49773", SAND, "857e76", "d9c6a3", "98503b", "bcb7ae"]
CLOTH = ["ae7541", "993835", "096066", "883339", "32496c", "376c51", "26898a"]


class Item(Part):
    def __init__(self, kind, era):
        super().__init__(kind)
        self.age = era
        self.wood, self.frame, self.trim, self.rock, self.dye = (
            palette[era] for palette in (WOOD, POST, TRIM, MASON, CLOTH)
        )

    def lathe(self, x, z, profile, c, n=10, smooth=False):
        self.loft([(y, x, radius, radius, z) for y, radius in profile],
                  lambda p, t, j: shade(c[j] if isinstance(c, list) else c, .94 + .06 * cos(t * 3)),
                  "y", n, smooth)

    def peg(self, x, y, z, r, h, color, n=8):
        self.lathe(x, z, [(y, r), (y + h, r)], color, n)

    def gem(self, pos, r, c):
        self.oval(pos, (r, r, r), c, n=7, m=4)

    def slab(self, center, size, c, yaw=0):
        self.box(center, size, c, .16, yaw=yaw)

    def ring(self, x, y, z, r, color, thick=.02, n=16):
        self.path([(x+r*cos(a*tau/n), y, z+r*sin(a*tau/n)) for a in range(n+1)], thick, color, 5)

    def flag(self, x, y, z, width=.42, height=.77):
        self.wall([((x-width/2, y, z), (x+width/2, y, z)),
                   ((x-width/2, y-height*.75, z+.04), (x+width/2, y-height*.75, z+.04)),
                   ((x-.01, y-height, z+.08), (x+.01, y-height, z+.08))], self.dye, (0, 0, -.024))
        self.box((x,y-.095,z+.024), (width,.042,.022), self.trim, 0)
        self.gem((x,y-height*.42,z+.055),width*.14,self.trim)

    def seat(self, narrow=False):
        # The seating plane is 46 cm in every era. The scheduled seat lies
        # slightly forward of the slab centre, leaving space for the knees.
        a = self.age
        if a == 0:
            self.path([(-1.06,.23,.02),(-.84,.238,.01),(.65,.231,-.015),(1.05,.23,0)],
                      [.21,.23,.225,.21], [OAK,BARK,DARK,OAK], 10, smooth=False)
            for s in (-1,1):
                for i, (r, tint) in enumerate(((.184,BRIGHT),(.12,PLANK),(.089,BRIGHT),(.044,OAK))):
                    x = s*(1.056+.005*i)
                    self.path([(x,.23,.01),(x+s*.017,.23,.01)], r, tint, 11)
                self.path([(.81*s,.29,-.10),(.78*s,.35,-.25),(.86*s,.41,-.29)],[.073,.064,.05],BARK,6)
            for i in range(7):
                t = i*.51
                self.beam((-.97,.23+.228*cos(t),.225*sin(t)),(.94,.24+.222*cos(t),.215*sin(t)),
                          .008, shade(OAK,.9+.14*i%3))
            return
        if a == 2:
            for x in (-.77,.77):
                self.slab((x,.16,0),(.24,.34,.43),SAND)
                self.slab((x,.06,0),(.33,.145,.55),self.rock)
                self.oval((x,.27,.25),(.074,.079,.031),COPPER,n=7,m=3)
            self.slab((0,.388,0),(2.21,.153,.56),PALE)
            self.box((0,.33,.278),(2.13,.026,.018),self.trim,0)
            return
        for s in (-1,1):
            x=s*.82
            if a==1:
                self.lathe(x,0,[(-.07,.145),(.085,.14),(.29,.103),(.37,.16)],OAK,8)
                for y in (.16,.2):self.peg(x,y,0,.138,.027,ROPE,8)
            elif a==3:
                self.slab((x,.16,0),(.18,.41,.38),DARK)
                self.slab((x,.054,0),(.22,.115,.59),OAK)
            else:
                for z in (-.21,.21):
                    self.path([(x,-.06,z),(x,.23,z*.62),(x,.39,z)], [.058,.046,.054],self.frame,7)
                self.beam((x,.38,-.27),(x,.38,.27),.066,self.frame)
                if a<6:
                    self.path([(x,.39,.2),(x,.61,.18),(x,.68,.09),(x,.71,-.25)], .037,self.frame,7)
                    self.gem((x,.63,.17),.043,self.trim)
            if a>=3:
                self.beam((x,.32,-.21),(x,.99,-.31),.063,self.frame)
                if 3<=a<=5:self.gem((x,1.015,-.31),.076,self.trim)
        if a>=3:
            for i in range(3 if a!=3 else 2):
                self.box((0,.66+i*.125,-.258-i*.022),(2.02,.108,.075),shade(self.wood,1+.12*i),lean=.14)
            if a==3:self.box((0,.916,-.302),(2.12,.104,.097),self.trim)
        planks = 2 if a in (1,3) else 5
        for j in range(planks):
            z=-.21+.53/planks*(j+.5)
            self.box((0,.416,z),(2.06,.09,.518/planks),shade(self.wood,1.14 if j%2 else 1.))
            if a>=3:
                for x in (-.82,.82):self.peg(x,.457,z,.015,.008,IRON,6)

    def lamp(self, portable=False):
        a=self.age
        post=self.frame
        h=0.46 if portable else (1.90,2.02,2.21,2.29,2.54,2.84,3.18)[a]
        if not portable:
            self.lathe(0,0,[(-.18,.18),(.072,.18),(.105,.124),(.28,.11),(.37,.081)],
                       self.rock if a<5 else post)
            self.lathe(0,0,[(.20,.088),(h*.77,.066),(h,.055)],post)
            for y in [.34,h*.79,h-.05]:
                self.peg(0,y,0,.089,.059,self.trim)
            if a in (3,4,5):
                for s in (-1,1):
                    self.path([(0,h-.23,0),(.23*s,h,.012),(.23*s,h+.075,.012),(.09*s,h+.09,0)],.027,post,6)
        elif a<3:
            self.path([(0,-.29,0),(0,h,0)],[.031,.047],self.wood,7)
        else:
            h=.109
            self.path([(-.093,-.055,0),(-.08,.065,0),(0,.109,0),(.08,.065,0),(.093,-.055,0)],.013,IRON,5)
            self.beam((-.095,-.038,0),(.095,-.038,0),.02,self.wood)
            h=-.44
        k=.63 if portable else 1.
        if a<2:
            if a==0:
                self.lathe(0,0,[(h,.093*k),(h+.29*k,.15*k)],DARK)
                for j in range(4):self.peg(0,h+j*.062*k,0,(.101+j*.014)*k,.032*k,ROPE)
            else:
                self.lathe(0,0,[(h,.077*k),(h+.08*k,.13*k),(h+.23*k,.25*k),(h+.27*k,.248*k)],
                           [COPPER,BRIGHT,COPPER,GOLD])
                for i in range(6):
                    t=i*tau/6
                    self.gem((.236*k*cos(t),h+.22*k,.236*k*sin(t)),.03*k,INK)
            self.peg(0,h+.269*k,0,.118*k,.04*k,"dc6332")
        else:
            metal=self.frame if a!=2 else COPPER
            n=6 if a not in (2,4,6) else 8
            radius=(.16 if a<5 else .203)*k
            self.lathe(0,0,[(h,.096*k),(h+.065*k,radius*1.1),(h+.105*k,radius)],metal,n)
            self.lathe(0,0,[(h+.08*k,radius*.84),(h+.45*k,radius)],HONEY if a<6 else GLASS,n)
            for i in range(n):
                t=tau*i/n
                self.beam((radius*.84*cos(t),h+.08*k,radius*.84*sin(t)),
                          (radius*cos(t),h+.463*k,radius*sin(t)),.017*k,metal)
            self.lathe(0,0,[(h+.423*k,radius*1.02),(h+.46*k,radius*1.32),
                             (h+(.63 if a<6 else .49)*k,.041*k)], [metal,self.trim,metal],n)
            if a<6:self.gem((0,h+.645*k,0),.051*k,self.trim)

    def timber(self):
        a=self.age
        for x in (-.933,.933):
            self.lathe(x,0,[(-.21,.108),(.99,.091),(1.19,.079),(1.27,.028)],self.frame,6)
            if a>=2:self.peg(x,1.065,0,.112,.076,self.trim)
        if a<=1:
            for j in range(7):
                self.path([(-.96+i*.24,.14+j*.113+.02*cos(j+i),.075*cos(pi*(i+j))) for i in range(9)],
                          .057,shade(self.wood,.90+.06*(j%3)),5)
            for x in (-.48,0,.48):self.peg(x,-.1,0,.046,1.1,DARK,6)
        else:
            for y in (.235,.79):
                self.box((0,y,0),(1.94,.127,.1),self.wood)
            if a==2:
                for s in (-1,1):
                    self.beam((s*.914,.2,.031),(-s*.914,.83,.03),.058,BRIGHT)
            else:
                for j in range(7):
                    x=(j-3)*.255
                    height=1.09-.13*cos(j*1.05) if a==4 else .99 if a==6 else 1.1
                    tint=shade(PALE if a==5 else self.wood,1.13 if j%2 else .98)
                    self.box((x,height*.5,.091),(.15,height,.061),tint)
                    if a!=6:self.lathe(x,.091,[(height-.021,.096),(height+.116,.011)],tint,4)

    def stone(self):
        a=self.age
        layers=3 if a<2 else 4
        for row in range(layers):
            n=(3 if row%2 else 4) if a<5 else (5 if row%2 else 6)
            width=2/n
            for i in range(n):
                color=shade(self.rock,self.rng.uniform(.78,1.16))
                x=-1+width*(i+.5)
                y=.94*(row+.5)/layers
                if a<2:
                    self.oval((x,y-.035,0),(width*.58,.226,.295-.029*row),color,7,4,
                              rough=.125,smooth=False)
                else:
                    self.slab((x,y-.04,0),(width-.009,.94/layers-.007,.4-.014*row),color)
        if a>=2:
            self.slab((0,.96,0),(2.002,.145,.45),SAND if a<5 else STONE)
            if a==4:
                for x in (-.914,.914):
                    self.peg(x,1.025,0,.074,.085,self.rock)
                    self.gem((x,1.177,0),.11,PALE)

    def board(self):
        # The Stone Age has oral announcements, no written commissions.
        a = self.age
        for s in (-1, 1):
            x=s*.86
            self.peg(x,-.18,0,.082,2.38,self.frame)
            self.peg(x,-.10,0,.163,.42,self.rock)
            self.peg(x,1.92,0,.10,.079,self.trim)
            self.beam((x,.36,0),(x*.59,.78,0),.061,self.frame)
        for i in range(6):
            self.box((0,.802+i*.175,-.012),(1.72,.172,.12),shade(self.wood,1-.063*(i%3)))
        for y in (.673,1.811):
            self.box((0,y,.031),(2,.106,.161),self.frame)
            self.box((0,y,.117),(1.91,.023,.023),self.trim,0)
        if a<3:
            # Clay tablets, then inked lists.
            for i in range(4):
                x=(i-1.5)*.371
                self.line((x-.16,1.786,.126),(x+.16,1.786,.126),.119,.012)
                self.slab((x,1.337,.106),(.297,.639,.081),BRICK if a==1 else LINEN)
                for j in range(6):
                    self.box((x-.01,1.51-.067*j,.151),(.204-.018*(j%3),.015,.01),DARK,0)
                self.gem((x,1.088,.158),.041,GOLD if a==1 else RED)
        else:
            for i in range(5):
                x=(-.535,.026,.55,-.342,.24)[i]
                y=(1.448,1.465,1.287,1.045,1.034)[i]
                self.box((x,y,.084+i*.006),(.367,.449 if i<3 else .352,.019),
                         (LINEN,BRIGHT,PALE,ROPE,LINEN)[i],0)
                self.gem((x,y+.129,.107+i*.006),.024,IRON)
                for j in range(3):
                    self.box((x-.025,y+.074-.046*j,.099+i*.006),(.19+.067*(j%2),.011,.011),INK,0)
                self.gem((x+.093,y-.083,.108+i*.006),.04,RED)
        if a<6:
            for s in (-1,1):
                for i in range(8):
                    x=(i-3.5)*.279
                    self.box((x,2.106,.227*s),(.278,.079,.55),shade(
                        DARK if a<3 else self.dye, 1+.115*(i%2)),lean=-s*.455)
            self.beam((-1.15,2.234,0),(1.15,2.234,0),.082,self.trim)
        else:
            self.box((0,2.077,0),(2.28,.157,.602),TEAL)
            self.box((0,2.057,.304),(1.42,.057,.033),PALE,0)

    def square(self):
        a=self.age
        if a==0:
            self.peg(0,-.093,0,1.12,.154,DARK,17)
            self.peg(0,.046,0,.874,.039,BLACK,15)
            for i in range(13):
                t=i*tau/13
                self.oval((cos(t),.127,sin(t)),(.27,.194,.249),shade(STONE,.82+.21*(i%3)),
                          7,4,rough=.16,smooth=False)
            for i in range(8):
                t=i*tau/8
                self.path([(.792*cos(t),.147,.792*sin(t)),(.116*cos(t+.7),.463,.116*sin(t+.7))],
                          [.109,.076],[BARK,BLACK],7,smooth=False)
                self.gem((.421*cos(t),.228,.421*sin(t)),.081,"e96424")
            return
        n=8 if a!=6 else 20
        self.lathe(0,0,[(-.29,1.4),(.113,1.4),(.122,1.147),(.234,1.146)],
                   [STONE,self.rock,STONE,self.rock],n)
        if a==1:
            self.lathe(0,0,[(.218,.778),(.302,.788),(.359,.597),(.57,.489),(.682,.646)],
                       [COPPER,BRIGHT,COPPER,BRICK,GOLD],11)
            for s in (-1,1):
                self.beam((s*.371,.68,0),(s*.261,1.576,0),.077,COPPER,True)
            for z,r,c in ((0,.706,COPPER),(.026,.594,GOLD),(.046,.484,COPPER),(.075,.337,BRIGHT)):
                self.path([(0,1.809,-.062-z),(0,1.809,.062+z)],r,c,21,smooth=False)
            for i in range(14):
                t=i*tau/14
                self.path([(.649*cos(t),1.809+.649*sin(t),0),(.91*cos(t),1.809+.91*sin(t),0)],
                          [.077,.012],GOLD,5)
                for s in (-1,1):self.gem((.451*cos(t),1.809+.451*sin(t),s*.12),.046,GOLD)
            return
        if a in (2,4,6):
            self.lathe(0,0,[(.211,1.186),(.452,1.171),(.479,1.24),(.586,1.24),
                            (.586,1.02),(.444,1.019)], [self.rock,STONE,self.rock,PALE,self.rock,STONE],n)
            self.peg(0,.468,0,1.027,.049,"428f9d",n)
            for r in (.64,.81):self.ring(0,.517,0,r,"88c8c0",.009,24)
        if a==2:
            self.lathe(0,0,[(.491,.44),(.583,.444),(.653,.341),(2.193,.29),
                            (2.281,.407),(2.423,.411)], [PALE,GOLD,SAND,PALE,GOLD,PALE],12)
            for i in range(10):
                t=tau*i/10
                self.beam((.325*cos(t),.639,.325*sin(t)),(.286*cos(t),2.205,.286*sin(t)),.05,PALE,True)
            self.lathe(0,0,[(2.398,.198),(2.574,.136),(2.78,.427),(2.876,.427)],COPPER)
            self.ring(0,2.878,0,.431,GOLD,.034)
        elif a==3:
            self.lathe(0,0,[(.232,.778),(.388,.781),(.401,.569),(.723,.531),(.805,.586),
                            (.831,.353),(2.945,.233),(3.027,.393),(3.213,.393)],
                       [self.rock,SAND,STONE,SAND,self.rock,SAND,self.rock,STONE,SAND],8)
            self.beam((-1.23,2.702,0),(1.23,2.702,0),.071,self.frame)
            for s in (-1,1):
                self.gem((s*1.231,2.702,0),.104,GOLD)
                self.flag(s*.867,2.669,0,.664,1.356)
            self.box((0,3.737,0),(.209,1.17,.23),SAND)
            self.box((0,3.925,0),(.827,.194,.224),SAND)
            self.gem((0,3.925,.119),.107,GOLD)
        elif a==4:
            for y,r in ((.508,.878),(1.383,.513)):
                self.lathe(0,0,[(y,.294),(y+.163,.186),(y+.396,.139),(y+.507,r*.533),
                                (y+.781,r),(y+.893,r),(y+.892,r*.894),(y+.709,r*.79)],
                           [SAND,PALE,SAND,PALE,SAND,PALE,STONE,SAND],14)
                self.peg(0,y+.859,0,r*.892,.021,"55a9bb",14)
                self.ring(0,y+.756,0,r,GOLD,.029,14)
            self.gem((0,2.364,0),.199,GOLD)
        elif a==5:
            self.lathe(0,0,[(.222,.634),(.416,.644),(.527,.438),(.84,.411),(.91,.467),
                            (1.01,.324),(2.543,.244),(2.726,.441),(2.896,.533)],
                       [self.frame,self.trim,self.frame,self.frame,self.trim,self.frame,self.frame,self.trim,self.frame],8)
            self.box((0,3.411,0),(1.061,1.063,1.061),self.frame)
            for k in range(4):
                t=k*pi/2
                def dial(x,y,d):
                    return (x*cos(t)+d*sin(t),y+3.411,d*cos(t)-x*sin(t))
                self.path([dial(0,0,.48),dial(0,0,.561)],.493,self.trim,16)
                self.path([dial(0,0,.56),dial(0,0,.581)],.447,PALE,16)
                for j in range(12):
                    w=tau*j/12
                    self.beam(dial(.34*cos(w),.34*sin(w),.592),dial(.404*cos(w),.404*sin(w),.592),.021,BLACK)
                self.beam(dial(-.211,.154,.593),dial(0,0,.594),.035,BLACK)
                self.beam(dial(0,0,.595),dial(.257,.171,.593),.023,BLACK)
                self.gem(dial(0,0,.612),.043,COPPER)
            self.box((0,3.971,0),(1.237,.148,1.237),self.trim)
            self.lathe(0,0,[(4.012,.602),(4.223,.399),(4.473,.151)],self.frame,8)
            self.gem((0,4.545,0),.107,self.trim)
        elif a==6:
            for j in range(3):
                self.path([(.438*sin(i*.36+j*tau/3),.49+.228*i,.438*cos(i*.36+j*tau/3))
                           for i in range(10)], [.152-i*.012 for i in range(10)],
                          (TEAL,COPPER,self.frame)[j],7)
            self.gem((0,2.74,0),.351,GOLD)

    def game(self):
        for z in (-.94,.94):
            self.peg(0,-.041,z,.168,.441,self.frame)
            self.peg(0,.381,z,.273,.08,self.rock if self.age==2 else self.wood)
        self.lathe(0,0,[(-.07,.343),(.116,.36),(.182,.157),(.578,.151),(.691,.35)],self.frame,8)
        self.slab((0,.712,0),(1.132,.109,1.016),self.rock if self.age==2 else self.wood)
        self.slab((0,.781,0),(.86,.053,.86),BRIGHT)
        if self.age==1:
            # Twenty squares with rosettes.
            for j in range(3):
                for i in range(8):
                    if i in (4,5) and j!=1:continue
                    p=((i-3.5)*.101,.819,(j-1)*.201)
                    self.box(p,(.092,.029,.186),INK if (i+j)%2 else LINEN,0)
                    if i==3 or (i==6 and j!=1):self.peg(p[0],.832,p[2],.039,.019,RED,6)
            for s in (-1,1):
                for x in (-.18,.0,.22):self.peg(x,.811,.352*s,.058,.035,LINEN if s>0 else INK)
        elif self.age in (2,3):
            for r in (.114,.239,.361):
                for s in (-1,1):
                    self.box((r*s,.814,0),(.016,.011,r*2),DARK,0)
                    self.box((0,.814,r*s),(r*2,.011,.016),DARK,0)
            for s in (-1,1):
                self.box((0,.814,.243*s),(.016,.014,.261),DARK,0)
                self.box((.243*s,.814,0),(.261,.014,.016),DARK,0)
                for x,z in ((0,.239),(-.361,.361),(.114,.114),(-.239,0)):
                    self.peg(x*s,.82,z*s,.041,.039,RED if s>0 else LINEN)
        elif self.age>=4:
            for j in range(8):
                for i in range(8):
                    x,z=(i-3.5)*.102,(j-3.5)*.102
                    self.box((x,.812,z),(.102,.012,.102),INK if (i+j)%2 else LINEN,0)
                    if j in (0,7) or (i+j)%3 and j in (1,6):
                        color=RED if j<3 else self.frame
                        h=.096 if j in (1,6) else .156
                        self.lathe(x,z,[(.817,.041),(.847,.033),(.817+h,.018)],color,6)
                        self.gem((x,.817+h,z),.033,color)
        else:
            for z in (-.23,0,.23):
                for x in (-.26,0,.26):
                    self.peg(x,.812,z,.093,.017,DARK,8)
                    for j in range(self.rng.randint(1,4)):
                        self.gem((x+.05*cos(j*2.1),.839,z+.05*sin(j*2.1)),.039,
                                 STONE if j%2 else PALE)

    def pin(self):
        self.lathe(0,0,[(.011,.086),(.177,.119),(.292,.052),(.334,.067)],BRIGHT,7)
        self.peg(0,.285,0,.062,.047,RED,7)
        self.gem((0,.359,0),.077,LINEN)

    def counter(self):
        if self.age==0:
            self.oval((0,.024,0),(.053,.038,.049),STONE,7,4,rough=.14,smooth=False)
        elif self.age<4:
            self.peg(0,0,0,.044,.038,GOLD)
            self.peg(0,.034,0,.03,.008,COPPER)
        else:
            self.lathe(0,0,[(0.,.042),(.019,.046),(.044,.029),(.079,.016),(.088,.032)],HONEY,8)
            self.gem((0,.105,0),.032,LINEN)

    def lane(self):
        self.play(True)

    def play(self, empty=False):
        # A throwing lane with stakes, skittles or a small goal. The projectile
        # belongs to the thrower in game, so an unused court is always tidy.
        a=self.age
        for s in (-1,1):
            self.beam((s*1.111,.035,-1.672),(s*1.111,.035,1.672),.041,BRIGHT if a<5 else PALE)
            self.beam((-1.119,.035,s*1.683),(1.119,.035,s*1.683),.036,LINEN)
        if a<3:
            for i in range(3):
                x=(i-1)*.611
                self.peg(x,-.073,-1.327,.055,.544+.119*(i%2),self.wood,7)
                self.peg(x,.394+.119*(i%2),-1.327,.064,.053,self.dye)
                self.ring(x,.075,-1.327,.184,ROPE if i%2 else RED,.027)
            for i in range(3):self.ring(.73,.068+i*.065,1.158,.187,ROPE,.029,12)
        elif a<6:
            for j in range(0 if empty else 3):
                for k in range(j+1):
                    x=(k-j*.5)*.375
                    z=-.766-.344*j
                    self.lathe(x,z,[(.011,.086),(.177,.119),(.292,.052),(.334,.067)],BRIGHT,7)
                    self.peg(x,.285,z,.062,.047,RED,7)
                    self.gem((x,.359,z),.077,LINEN)
            for s in (-1,1):self.gem((.832*s,.148,1.214),.142,self.dye)
        else:
            for s in (-1,1):
                self.peg(.826*s,-.056,-1.221,.049,1.175,PALE)
                self.beam((.826*s,0,-1.62),(.826*s,1.08,-1.221),.041,TEAL)
            self.beam((-.867,1.096,-1.221),(.867,1.096,-1.221),.068,PALE)
            for i in range(9):
                x=.206*(i-4)
                self.line((x,1.063,-1.21),(x,.021,-1.648),.014,.011,LINEN)
            for i in range(6):
                self.beam((-.826,.176*i,-1.639+.07*i),(.826,.176*i,-1.639+.07*i),.011,LINEN)
            self.ring(0,.029,.466,.458,PALE,.018)

    def lyre(self):
        # Bow arms, horizontal yoke, resonator and tailpiece. The larger
        # Bronze Age lyre has a gilded bull head with blue inlay.
        bull = self.age == 1
        self.slab((0,.042,-.028),(.917,.146,.436),self.frame)
        for side in (-1,1):
            self.peg(side*.253,.066,-.019,.063,.515,self.wood)
            self.beam((side*.301,.155,-.061),(side*.431,.676,.015),.067,self.wood)
        if bull:
            self.slab((0,.665,-.012),(.879,.336,.238),self.wood)
            for h in (.529,.795):
                self.slab((0,h,.11),(.884,.042,.032),HONEY)
                self.slab((0,h,-.127),(.884,.042,.032),self.trim)
            for i in range(-4,5):
                self.gem((.085*i,.669,.11),.038,TEAL if i%2 else PALE)
            self.oval((-.419,.84,-.077),(.147,.164,.136),GOLD,9,5)
            self.oval((-.419,.741,-.175),(.105,.066,.094),HONEY,9,5)
            for side in (-1,1):
                self.gem((-.419+side*.069,.86,-.191),.029,INK)
                self.path([(-.419+side*.088,.913,-.096),(-.419+side*.195,.998,-.129),
                           (-.419+side*.166,1.116,-.124)],[.045,.032,.006],PALE,6)
        else:
            self.oval((0,.647,-.052),(.461,.271,.175),self.wood,12,6)
            self.oval((0,.641,.046),(.414,.206,.103),BRIGHT,12,6)
            self.slab((0,.695,.157),(.408,.041,.045),DARK)
            for x in (-.243,.243):self.gem((x,.672,.138),.054,INK)
        n=10 if bull else 7
        for sign in (-1,1):
            self.path([(sign*.311,.684,.014),(sign*.458,.901,.036),
                       (sign*.356,1.246,.053),(sign*.393,1.595,.044)],
                      [.093,.081,.049,.044],self.wood,7)
            self.gem((sign*.393,1.595,.044),.061,self.trim)
        self.beam((-.456,1.499,.062),(.456,1.499,.062),.056,GOLD,True)
        for i in range(n):
            x=.558*(i/(n-1)-.5)
            self.beam((x*.55,.703,.171),(x,1.48,.082),.009,LINEN)
            self.gem((x,1.51,.101),.031,DARK)
        self.slab((0,.706,.176),(.361,.041,.019),self.trim)

    def zither(self):
        # A horizontal psaltery, followed by a double-bridge dulcimer.
        hammer = self.age == 4
        for sign in (-1,1):
            for d in (-1,1):
                self.beam((sign*.391,-.041,d*.217),(sign*.392,.81,-d*.144),.064,self.frame)
            self.slab((sign*.391,.041,0),(.143,.079,.519),self.wood)
        self.slab((0,.457,0),(.796,.084,.093),self.frame)
        w=.631 if hammer else .541
        self.wall([((-w,.88,.204),(w,.88,.204)),((.184-w,.88,-.263),(w-.184,.88,-.263))],
                  BRIGHT,(0,-.139,0))
        for sign in (-1,1):
            self.beam((sign*w,.883,.203),(sign*(w-.184),.883,-.263),.037,self.frame)
            self.beam((sign*.219,.899,.206),(sign*.186,.899,-.259),.015,GOLD)
            for i in range(10):
                self.peg(sign*(w-i*.017-.037),.892,.171-.043*i,.019,.041,self.trim,6)
        self.beam((-w,.838,.2),(w,.838,.2),.023,self.trim)
        self.peg(0,.881,0,.148,.014,INK,16)
        for i in range(6):
            a=tau*i/6
            self.beam((0,.891,0),(.129*cos(a),.891,.129*sin(a)),.009,LINEN)
        for i in range(10):
            z=.171-.043*i
            x=w-i*.017-.037
            self.beam((-x,.916,z),(x,.916,z),.007,PALE)

    def mallet(self):
        # Grip point is at the origin. A light, felt-tipped beater.
        self.beam((0,0,-.056),(0,0,.275),.013,BRIGHT,True)
        self.oval((0,.003,.289),(.025,.027,.037),PALE,7,4)

    def piano(self):
        upright=self.age==5
        if upright:
            self.slab((0,.659,-.166),(1.456,1.421,.369),DARK)
            self.slab((0,.502,.049),(1.352,.703,.038),self.wood)
            self.slab((0,1.355,-.138),(1.551,.099,.457),self.wood)
            self.slab((0,1.183,.041),(1.332,.235,.047),self.wood)
            self.slab((0,1.188,.07),(.286,.081,.042),GOLD)
            for sign in (-1,1):
                self.peg(.658*sign,.048,.193,.049,.773,self.frame)
                for h in (.12,.74):self.peg(.658*sign,h,.193,.067,.053,GOLD)
                self.slab((sign*.071,.058,.182),(.066,.065,.185),HONEY)
                self.slab((sign*.66,.051,.0),(.162,.143,.553),self.wood)
        else:
            for d in (-1,1):
                for sign in (-1,1):
                    self.beam((sign*.594,.053,d*.128),(-sign*.51,.791,d*.128),.047,SLATE,True)
                    self.slab((sign*.594,.043,0.),(.102,.079,.471),BLACK)
            self.slab((0,.886,-.111),(1.42,.155,.235),RED)
            self.slab((0,.971,-.105),(.212,.022,.126),TEAL)
            for i in range(11):
                self.peg((i-5)*.084,.968,-.101,.022,.045,PALE if i%3 else BLACK)
        self.slab((0,.833,.061),(1.469,.11,.398),DARK if upright else BLACK)
        for i in range(35):
            x=(i-17)*.037
            self.slab((x,.905,.145),(.034,.037,.199),LINEN)
            if i%7 not in (2,6):self.slab((x+.017,.936,.101),(.019,.032,.097),BLACK)

    def music(self):
        a=self.age
        for s in (-1,1):
            x=s*1.09
            self.peg(x,-.099,-.74,.061,2.273,self.frame,7)
            self.peg(x,1.951,-.74,.088,.068,self.trim)
            if a<2:
                for j in range(3):
                    self.path([(x,1.813,-.74),(x+.215*cos(j*2.1),2.43,-.736+.186*sin(j*2.1))],
                              [.081,.024],(PALE,COPPER,BRIGHT)[j],5)
            else:
                self.gem((x,2.145,-.74),.116,self.trim)
                self.flag(x,1.949,-.701,.421,1.042)
        self.line((-1.09,2.032,-.74),(1.09,2.032,-.74),.204,.032,ROPE)
        for i in range(7):
            x=(i-3)*.255
            y=1.838+.135*x*x
            self.beam((x,y,-.74),(x,y-.196,-.74),.012,ROPE)
            self.gem((x,y-.2,-.74),.062,BRIGHT if i%2 else self.dye)
        if a in (1,2):return self.lyre()
        if a in (3,4):return self.zither()
        if a>=5:return self.piano()
        # A drumhead facing up at waist level.
        self.lathe(0,0,[(-.086,.263),(.261,.286),(.42,.179),(.657,.304),(.827,.312)],
                   [DARK,self.wood,self.frame,self.wood,self.dye],12)
        self.peg(0,.818,0,.33,.083,LINEN,12)
        for k in range(12):
            t=tau*k/12
            self.beam((.326*cos(t),.859,.326*sin(t)),(.282*cos(t+.259),.219,.282*sin(t+.259)),.014,ROPE)
        for y in (.238,.753):self.ring(0,y,0,.302,self.trim,.029,12)

    def stand(self):
        # A low counter at the edge of the square. Rolled striped awning
        # keeps the town's main entrance and even a top-down view open.
        a = self.age
        for sign in (-1, 1):
            x = sign*.905
            for z in (-.211, .211):
                self.beam((x,-.046,z),(x,.771,z),.066,self.frame)
            self.peg(x,0,-.256,.041,2.418,self.frame)
            self.peg(x,2.227,-.256,.067,.048,self.trim)
            self.gem((x,2.426,-.256),.074,self.trim)
            self.beam((x,1.877,-.262),(x,2.243,-.034),.034,self.wood)
            self.slab((x,.105,0),(.16,.104,.594),self.frame)
        for j in range(3):
            self.slab((0,.761,(j-1)*.201),(2.039,.094,.193),self.wood)
        self.slab((0,.268,0.),(1.81,.131,.088),self.frame)
        decor = [TEAL,RED,GOLD,"953337","396372","7a3a22","288a91"][a]
        for j in range(11):
            x=(j-5)*.177
            ink=decor if j%2==0 else LINEN
            self.beam((x-.093,2.301,-.05),(x+.093,2.301,-.05),.106,ink,True)
            self.wall([((x-.089,2.302,.043),(x+.089,2.302,.043)),
                       ((x-.081,2.145,.067),(x+.082,2.145,.067)),
                       ((x-.016,2.095,.058),(x+.016,2.095,.058))],ink,(0,0,-.022))
            self.wall([((x-.087,.81,.314),(x+.087,.81,.314)),
                       ((x-.087,.41,.321),(x+.087,.41,.321)),
                       ((x-.081,.37+.017*cos(j),.328),(x+.081,.37+.019*sin(j),.328))],ink,(0,0,-.028))
        self.line((-.954,.39,.33),(.954,.39,.33),.009,.019,HONEY)
        if a>=3:
            for x in (-.938,.938):
                self.gem((x,.761,.303),.044,self.trim)
                self.beam((x,2.220,-.249),(x,1.786,-.249),.054,decor)

    def goods(self):
        # No stock counters or floating icons, just the visible display.
        for j,c in enumerate([RED,"909642"]):
            x=.174+.49*j
            self.lathe(x,0,[(.806,.151),(.884,.215),(.936,.227)],OAK,10)
            self.ring(x,.931,0,.228,ROPE,.019,10)
            for k in range(7):
                t=k*tau/7
                self.gem((x+.145*cos(t),.951,.142*sin(t)),.072,shade(c,self.rng.uniform(.9,1.26)))
            for k in range(3):
                t=k*tau/3
                self.gem((x+.068*cos(t),1.032,.067*sin(t)),.078,c)
        self.lathe(-.718,-.001,[(.806,.102),(.948,.158),(1.044,.13),(1.108,.066),(1.155,.083)],
                   TEAL if self.age>1 else COPPER,10)
        self.ring(-.718,1.011,0,.144,GOLD,.013,10)
        for i in range(3):
            self.oval((-.346,.856+.066*i,.038),(.165,.059,.197),[BRIGHT,HONEY,PLANK][i],8,5)

    def garden(self):
        a=self.age
        for s in (-1,1):
            self.slab((0,.102,.473*s),(2.18,.33,.11),self.wood if a<3 else self.rock)
            self.slab((1.026*s,.102,0),(.106,.33,.944),self.wood if a<3 else self.rock)
        self.box((0,.123,0),(2,.184,.871),DARK)
        for i in range(14):
            x,z=self.rng.uniform(-.906,.906),self.rng.uniform(-.384,.384)
            h=self.rng.uniform(.431,.812)
            for k in range(3):
                t=k*tau/3+i
                self.path([(x,.208,z),(x+.113*cos(t),h*.701,z+.115*sin(t)),(x+.241*cos(t),h*.746,z+.231*sin(t))],
                          [.016,.098,.005],shade(MOSS,1+.174*k),5,flat=.38)
            self.beam((x,.205,z),(x,h,z),.019,MOSS)
            tint=(BRIGHT,PALE,RED,"db8057","bd8bd5")[(i+a)%5]
            for k in range(4):
                t=k*tau/4
                self.oval((x+.061*cos(t),h,z+.061*sin(t)),(.064,.052,.061),tint,5,3)
            self.gem((x,h+.044,z),.041,GOLD)

    def basket(self):
        self.lathe(0,0,[(-.421,.145),(-.227,.211),(-.197,.213)],PLANK,10)
        for k in range(4):self.ring(0,-.383+.06*k,0,.166+.019*k,ROPE,.011,10)
        self.path([(.208*cos(k*pi/8),-.23+.237*sin(k*pi/8),0) for k in range(9)],.021,BRIGHT,6)
        for k in range(6):
            t=k*tau/6
            self.gem((.122*cos(t),-.189,.122*sin(t)),.071,(RED,MOSS,GOLD)[k%3])
        self.oval((0,-.159,0),(.081,.124,.092),BRIGHT,7,4)

    def toy(self):
        if self.age<3:
            self.ring(0,0,0,.17,ROPE,.027,12)
        else:
            self.gem((0,0,0),.116,LINEN if self.age==6 else self.dye)
            self.ring(0,0,0,.114,IRON if self.age==6 else ROPE,.009,14)

    def staff(self):
        # The grip is at the origin. Civil watch batons replace long weapons.
        a=self.age
        if a>=5:
            self.path([(0,-.139,0),(0,.074,0),(0,.431,0),(0,.481,0)],
                      [.039,.034,.049,.043],self.frame if a==6 else DARK,8)
            self.peg(0,.068,0,.057,.032,self.trim)
            self.gem((0,-.137,0),.044,self.trim)
            self.line((0,-.124,0),(.085,-.055,0),.191,.011,BARK)
            return
        self.path([(0,-.84,0),(0,.604,0),(0,.887,0)],[.032,.034,.045],self.wood,8)
        self.peg(0,-.12,0,.036,.212,DARK)
        for y in (-.81,.68,.774,.818):self.peg(0,y,0,.042,.034,self.trim)
        metal=(SLATE,COPPER,IRON,"b9bdbe","aab9ba")[a]
        self.lathe(0,0,[(.84,.041),(.968,.099),(1.066,.068),(1.263,.005)],metal,5)
        if a>=3:
            self.gem((0,.737,0),.058,GOLD)
            self.wall([((-.029,.821,0),(.211,.946,0)),((-.026,.677,0),(.179,.77,0)),
                       ((-.023,.61,0),(.196,.594,0))],metal,(0,0,-.046))
            self.path([(-.012,.73,0),(-.079,.72,0),(-.195,.592,0)],[.051,.045,.009],metal,6)

    def torch(self):
        self.lamp(True)


def run(out):
    out.mkdir(exist_ok=True, parents=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    mat = bpy.data.materials.new("Painted wood, stone and cloth")
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .82
    attr = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Pigment"
    mat.node_tree.links.new(attr.outputs["Color"], shader.inputs["Base Color"])
    for age in range(7):
        objects = []
        for key in ("square", "seat", "lamp", "timber", "stone", "board", "game",
                    "play", "music", "garden", "torch", "toy", "basket", "staff", "pin", "lane", "counter", "mallet", "stand", "goods"):
            if key=="mallet" and age!=4:continue
            if key in ("pin","lane") and not 3<=age<=5:
                continue
            if key in ("stand", "goods", "board") and age == 0:
                continue
            item = Item(key, age)
            getattr(item, key)()
            obj = item.build(mat)
            obj.name = f"{key}_{age}"
            obj.data.name = obj.name
            obj.select_set(True)
            objects.append(obj)
        bpy.context.view_layer.objects.active = objects[0]
        result = bpy.ops.export_scene.gltf(
            filepath=str(out / f"civic_{age}.glb"), export_format="GLB",
            use_selection=True, export_animations=False, export_cameras=False,
            export_lights=False, export_vertex_color="ACTIVE",
            export_materials="EXPORT", export_yup=True)
        assert "FINISHED" in result
        for j, obj in enumerate(objects):
            obj.select_set(False)
            obj.location = ((age-3)*3.56, (j-5)*3.8, 0)
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view=area.spaces.active
            view.shading.color_type="VERTEX"
            view.shading.show_cavity=True
            view.overlay.show_overlays=False
            view.region_3d.view_distance=30
    bpy.ops.wm.save_as_mainfile(filepath=str(out/"Commons.blend"), compress=True)


if __name__ == "__main__":
    run(Path(sys.argv[sys.argv.index("--")+1]))
