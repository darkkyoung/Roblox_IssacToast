"""Generate the Toast Rush cafe in Roblox studs (Y up, storefront +Z).
Only primitive, anchored geometry. All interactive and food geometry is separate.
The same data can drive an offline preview and the Studio place build.
"""
from math import sin, cos, pi, radians
from random import Random

# Brand, cabinetry, steel and produce.
RED, RUBY, COPPER, GOLD = 'DE4437','9C302F','AE592E','FFB52E'
BONE, MILK, CREAM, WHITE = 'F9E8C7','FFF8E7','FFD98A','FFFCF3'
TEAL, INK, DEEP, MINT = '167D75','18373C','0F4D4E','8DDAB2'
BLACK, COAL, SHADE = '1E2025','35333A','464D54'
STEEL, ALU, TIN, HI, LOW = 'A8B0B3','CED4D2','7D878B','E3EAE7','596571'
BIRCH, BEECH, TEAK, WALNUT = 'EFAE5B','D68C49','B96237','793C2B'
LEAF, LIME, SPRUCE = '50A567','99C948','257A53'
MT, WD, GL, NE = 'Metal','Wood','Glass','Neon'

class Cafe:
    def __init__(self):
        self.parts=[]
        self.r=Random(5171)
        self.group='Store'

    def box(self,n,x,y,z,w,h,d,c,m='SmoothPlastic',rot=None,collide=False,
            shape='Block',alpha=0):
        o=dict(name=n,group=self.group,pos=[round(float(i),5) for i in (x,y,z)],
               size=[round(float(i),5) for i in (w,h,d)],color=c,material=m)
        if rot: o['rot']=list(rot)
        if collide: o['collide']=True
        if shape!='Block': o['shape']=shape
        if alpha: o['transparency']=alpha
        self.parts.append(o)

    def cyl(self,n,x,y,z,dia,thick,c,m='SmoothPlastic',axis='y',collide=False):
        self.box(n,x,y,z,thick,dia,dia,c,m,dict(x=None,y=(0,0,90),z=(0,90,0))[axis],
                 collide=collide,shape='Cylinder')

    def ball(self,n,x,y,z,w,h,d,c,m='SmoothPlastic',rot=None):
        self.box(n,x,y,z,w,h,d,c,m,rot,shape='Ball')

    def slab(self,n,x,y,z,w,h,d,r,c,m='SmoothPlastic'):
        """Small-radius corners for close-up work surfaces."""
        self.box(n,x,y,z,w-2*r,h,d,c,m)
        for side in (-1,1):
            self.box(n,x+side*(w-r)*.5,y,z,r,h,d-2*r,c,m)
            for end in (-1,1):
                self.cyl(n,x+side*(w*.5-r),y-.001,z+end*(d*.5-r),2*r,h,c,m)

    def toast(self,x,y,z,s,night=False):
        """Smiling toast pictogram faces +Z. Trim, crumb, sesame freckles."""
        b,c=self.box,self.cyl
        for off,trim,col in ((0,0,COPPER),(.054,.22,CREAM)):
            b('Heel',x,y-.12*s,z+off*s,(1.64-trim)*s,(1.5-trim)*s,.115*s,col)
            for dx in (-.47,0,.47):
                c('Crown',x+dx*s,y+.42*s,z+off*s,(1.08-trim)*s,.12*s,col,axis='z')
        for side in (-1,1):
            c('Eye',x+side*.345*s,y+.025*s,z+.121*s,.14*s,.052*s,WALNUT,axis='z')
            b('Freckle',x+side*.51*s,y-.13*s,z+.118*s,.21*s,.095*s,.04*s,'FA8767')
        b('Smile',x,y-.24*s,z+.12*s,.255*s,.065*s,.045*s,WALNUT)
        for side in (-1,1):
            b('Smile',x+side*.147*s,y-.184*s,z+.12*s,.062*s,.12*s,.044*s,WALNUT)
        if night:
            for i in (-1,0,1):
                b('CrustGlow',x+i*.46*s,y+(1.20-.1*abs(i))*s,z,.089*s,.3*s,.082*s,GOLD,NE,(0,0,-18*i))

    def herb(self,x,y,z,s=1):
        c,a=self.cyl,self.ball
        c('Pot',x,y+.31*s,z,.78*s,.62*s,TEAK)
        c('Lid',x,y+.57*s,z,.89*s,.16*s,'EA8C5F')
        c('Soil',x,y+.66*s,z,.74*s,.037*s,WALNUT)
        for i in range(7):
            t=2*pi*i/7
            a('Basil',x+.24*s*cos(t),y+(.91+(i%2)*.14)*s,z+.24*s*sin(t),
              .37*s,(.8+.3*(i%2))*s,.34*s,(SPRUCE,LEAF,LIME)[i%3],
              rot=(40*sin(t),0,-40*cos(t)))

    def jar(self,x,y,z,s=1,fill=TEAK):
        c=self.cyl
        c('GlassJar',x,y+.36*s,z,.69*s,.72*s,fill)
        c('JarLabel',x,y+.35*s,z,.702*s,.22*s,MILK)
        c('JarLid',x,y+.78*s,z,.72*s,.127*s,INK)

    def ketchup(self,x,y,z,s,col):
        c=self.cyl
        c('Bottle',x,y+.45*s,z,.55*s,.88*s,col)
        self.ball('Shoulder',x,y+.86*s,z,.55*s,.34*s,.55*s,col)
        c('Collar',x,y+1.028*s,z,.37*s,.15*s,MILK)
        c('Nozzle',x,y+1.20*s,z,.13*s,.21*s,col)
        c('Label',x,y+.47*s,z,.557*s,.31*s,MILK)
        self.box('Dot',x,y+.47*s,z+.278*s,.16*s,.16*s,.022,col,rot=(0,0,45))

    def cookline(self):
        b,c=self.box,self.cyl
        self.group='Cookline'
        # Recessed toe kick, enameled cabinets, pulls, vented range.
        b('Kick',0,.165,-.55,14.4,.33,5.57,INK)
        b('Cabinet',0,1.66,-.495,14.90,2.74,5.86,DEEP,collide=True)
        for x,w in [(-5.865,3.0),(-2.55,3.26),(.8,3.26),(3.74,2.39),(6.2,2.38)]:
            b('Door',x,1.405,2.447,w,2.075,.108,TEAL)
            b('BottomInlay',x,.469,2.505,w-.15,.045,.026,DEEP)
            for a in (-1,1):
                b('HandleStud',x+a*.534,2.128,2.575,.085,.108,.2,TIN,MT)
            b('Pull',x,2.13,2.697,1.23,.095,.096,HI,MT)
        b('Worktop',0,3.145,-.49,14.9,.31,6.02,'F2ECE0',collide=True)
        b('Apron',0,2.73,2.445,14.91,.59,.165,STEEL,MT)
        b('RolledLip',0,3.232,2.505,14.93,.14,.092,HI,MT)
        b('Bumper',0,3.02,2.533,14.915,.046,.038,TIN,MT)
        b('RedTrim',0,2.536,2.545,14.87,.049,.047,RUBY)
        b('Plate',-.89,2.756,2.54,6.68,.53,.09,SHADE,MT)
        for idx,x in enumerate([-3.68,-2.83,-1.27,-.42,.43,1.28,2.08]):
            c('DialSeat',x,2.773,2.62,.402,.077,ALU,MT,'z')
            c('Dial',x,2.773,2.745,.326,.19,BLACK,axis='z')
            c('DialInset',x,2.773,2.851,.249,.03,COAL,axis='z')
            b('Index',x+.044,2.84,2.875,.045,.134,.036,MILK,rot=(0,0,-28))
            c('Pilot',x-.245,2.931,2.606,.063,.057,GOLD if idx<5 else RED,NE,'z')
        b('Thermometer',-2.05,2.77,2.605,.81,.33,.07,BLACK)
        segments=[(-.055,.062,.023,.082),(-.055,-.062,.023,.082),(.055,.062,.023,.082),(.055,-.062,.023,.082),(0,.11,.108,.02),(0,0,.108,.02),(0,-.11,.108,.02)]
        for n,lit in enumerate(((2,3),range(7),(0,1,2,3,4,6))):
            for k in lit:
                dx,dy,w,h=segments[k]
                b('Display',-2.32+.188*n+dx,2.768+dy,2.649,w,h,.026,'FF9B42',NE)
        c('Degree',-1.806,2.858,2.65,.059,.04,'FF9B42',NE,'z')
        for i in range(10):
            b('CoolingSlot',-6.55+.166*i,2.765,2.551,.072,.265,.039,LOW,rot=(0,0,-20))

        self.group='IngredientRail'
        b('RaisedRail',0,3.393,-1.553,14.58,.19,.091,TIN,MT)
        b('Shelf',0,3.305,-2.45,14.58,.02,1.895,LOW,MT)
        b('Backplate',0,3.63,-3.443,14.92,.67,.158,STEEL,MT)
        b('Reflector',0,3.961,-3.438,14.93,.053,.184,HI,MT)
        for j in range(8):
            x=-6.3+1.8*j
            b('Pan'+str(j+1),x,3.317,-2.45,1.705,.032,1.736,LOW,MT)
            b('PanBowl',x,3.335,-2.45,1.52,.022,1.57,'848D91',MT)
            for sign in (-1,1):
                b('Wall',x+sign*.793,3.392,-2.45,.134,.174,1.675,STEEL,MT)
                b('Wall',x,3.392,-2.45+sign*.823,1.481,.174,.135,STEEL,MT)
                b('Bead',x+sign*.808,3.498,-2.45,.091,.044,1.747,ALU,MT)
                b('Bead',x,3.498,-2.45+sign*.828,1.535,.044,.094,HI,MT)
            # Shallow, recessed label rails; the HUD owns text.
            b('Clip',x,3.395,-1.495,1.01,.102,.06,LOW,MT)
            b('Label',x,3.396,-1.459,.88,.071,.022,MILK)
        self.group='Griddle'
        b('Burner',-.89,3.33,.3,6.742,.06,3.584,LOW,MT)
        b('HotPlate',-.89,3.373,.3,6.66,.054,3.50,'302D30',MT)
        for x in (-4.252,2.472):
            b('Skirt',x,3.429,.3,.064,.224,3.552,STEEL,MT)
            b('SkirtEdge',x,3.546,.3,.07,.027,3.552,HI,MT)
        b('GreaseTrap',-.89,3.319,2.248,6.674,.033,.32,SHADE,MT)
        b('Trough',-.89,3.345,2.26,6.501,.022,.212,COAL)
        b('Rim',-.89,3.356,2.412,6.692,.085,.073,ALU,MT)
        for x in (-3.36,-1.72,-.08,1.56):
            for z in (-.56,1.13):
                for a in (-1,1):
                    for h in (-1,1):
                        b('Corner',x+a*.63,3.402,z+h*.749,.218,.021,.03,'736C66',MT)
                        b('Corner',x+a*.724,3.402,z+h*.633,.03,.021,.21,'736C66',MT)
        # Striped end-grain board. A brass slot mark divides adjacent sandwiches.
        self.group='AssemblyBoard'
        self.slab('Block',-5.85,3.342,.30,2.90,.084,3.50,.113,WALNUT,WD)
        woods=['BF7446','DD9553','C3793C','C77E43','DF9552','C17D48','D28B4E']
        for j,col in enumerate(woods):
            b('Strip',-5.85+(j-3)*.38,3.385,.30,.38,.03,3.43,col,WD)
        for side in (-1,1):
            b('EndStrip',-5.85+side*1.383,3.387,.30,.112,.026,3.3,TEAK,WD)
            b('Scribe',-5.85+side*1.17,3.403,.30,.038,.023,3.114,'AE623B')
            b('Scribe',-5.85,3.403,.3+side*1.554,2.375,.023,.038,'AE623B')
            c('Dowel',-5.85+side*1.28,3.403,.297,.103,.021,GOLD,MT)
            b('Spacer',-5.85+side*.854,3.403,.3,.42,.021,.043,BONE)
        # Finished sandwiches on parchment, sitting in a stainless caddy.
        self.group='Packing'
        b('PackShelf',3.675,3.328,.30,2.10,.056,3.50,TEAL)
        for z in (-.56,1.13):
            b('Backing',3.666,3.362,z,1.94,.024,1.60,'EDB694',rot=(0,-1.7,0))
            b('Parchment',3.65,3.384,z,1.944,.032,1.576,'FFF6DF')
            for sign in (-1,1):
                b('Tape',3.65+sign*.826,3.402,z,.046,.021,1.57,RED)
                for k in (-1,0,1):
                    b('Mark',3.65+sign*.895,3.403,z+k*.29,.091,.021,.12,RED)
        self.group='PrepBoard'
        self.slab('Board',6.1,3.351,1.146,2.38,.098,1.705,.116,'BDDCCE')
        b('Grip',7.132,3.401,1.082,.075,.023,.679,TEAL)
        for z in (.471,1.817):
            c('Foot',7.144,3.398,z,.093,.024,WHITE)
        b('Handle',5.227,3.471,1.548,.154,.132,.696,WALNUT)
        b('Bolster',5.229,3.464,1.182,.19,.14,.085,STEEL,MT)
        b('Cleaver',5.169,3.43,.841,.315,.062,.655,ALU,MT)
        b('Edge',5.026,3.453,.843,.04,.023,.634,WHITE,MT)
        c('Lanyard',5.26,3.46,.594,.078,.024,TIN,MT)
        for z in (1.375,1.708):
            c('Stud',5.227,3.536,z,.038,.022,HI,MT)
        self.group='Waste'
        self.slab('ChuteFlange',6.1,3.336,-.584,2.32,.072,1.54,.131,RUBY)
        self.slab('Chute',6.1,3.383,-.584,2.172,.031,1.408,.113,STEEL,MT)
        self.slab('Opening',6.1,3.403,-.584,1.97,.025,1.175,.107,'241F25')
        b('SwingLid',6.1,3.52,-1.01,1.906,.041,.522,LOW,MT,(28,0,0))
        b('Rubber',6.10,3.443,-.787,1.946,.064,.061,BLACK)
        for x in (5.362,6.838):
            b('Hinge',x,3.544,-1.282,.211,.148,.086,RED)
        # Restrained trash can pictogram over dark rubber.
        b('WasteMark',6.1,3.425,-.421,.36,.024,.378,'C77767')
        b('WasteLid',6.1,3.425,-.69,.468,.024,.064,'C77767')
        b('WasteHandle',6.1,3.425,-.748,.147,.024,.061,'C77767')
        for x in (6.025,6.175):
            b('WasteInset',x,3.44,-.42,.038,.02,.247,'241F25')

    def kitchen(self):
        b,c=self.box,self.cyl
        self.group='Backsplash'
        b('Support',0,7.85,-4.2,26.4,15.7,.92,'D2C7B8',collide=True)
        b('Grout',0,6.5,-3.737,26.35,7,.066,'C0B9AE')
        for row in range(9):
            for i in range(16 if row%2==0 else 17):
                x=(i-7.5-(row%2)*.5)*1.64
                half=row%2 and i in (0,16)
                if half:x+=(.41 if i==0 else -.41)
                b('Subway',x,3.581+.766*row,-3.683,.783 if half else 1.603,.729,.084,
                  self.r.choice(['F8F3E9','FCFAEF','F8F6EF','F6F1E5','FCF6ED']))
        b('KickWall',0,1.6,-3.665,26.22,3.2,.15,INK)
        b('UpperWall',0,12.8,-3.664,26.31,5.64,.17,'E5A74A')
        b('ChairRail',0,10.03,-3.463,26.35,.25,.47,RED)
        b('Cap',0,10.209,-3.471,26.35,.118,.52,CREAM)
        # Under-counter cove shelf and practical shelf light.
        b('WalnutShelf',0,6.69,-2.964,15.266,.194,1.36,BEECH,WD)
        b('ShelfNose',0,6.688,-2.288,15.39,.212,.102,TEAK,WD)
        b('Fluorescent',0,6.566,-2.503,13.61,.051,.125,'FFE497',NE)
        for x in (-7.137,-2.018,2.018,7.137):
            b('Bracket',x,6.35,-3.51,.113,1.022,.121,INK,MT)
            b('Spar',x,6.25,-3.063,.109,.087,1.1,DEEP,MT,(-42,0,0))
        # Dishwasher safe rail. Receipts on one end, cookware on the other.
        c('Rail',-4.812,5.892,-3.331,.075,4.404,STEEL,MT,'x')
        for j in range(3):
            x=-6.38+1.098*j
            y=5.27+(j%2)*.095
            b('Ticket',x,y,-3.266,.864,1.15-.188*(j%2),.032,MILK)
            b('Tab',x,5.89,-3.239,.315,.146,.081,TEAL if j==1 else RED)
            b('Header',x,5.617,-3.234,.559,.095,.023,TIN)
            for k in range(3):
                b('Line',x-.014*k,5.394-.132*k,-3.238,.62-.09*k,.036,.024,STEEL)
        b('Magnet',-2.352,5.657,-3.34,.205,.525,.188,'CA303B',rot=(0,0,-7))
        # A pair of cotton hand towels.
        c('Rack',5.03,5.94,-3.34,.083,4.44,STEEL,MT,'x')
        for x in (-7.0,-2.66,2.862,7.209):
            c('Boss',x,5.899,-3.478,.186,.357,TIN,MT,'z')
        for i in range(3):
            x=3.326+i*.696
            c('Hook',x,5.866,-3.335,.102,.3,ALU,MT)
            b('Stem',x,5.329,-3.309,.074,1.015,.076,STEEL,MT)
            b('Grip',x,5.561,-3.3,.147,.49,.121,(RED,DEEP,BIRCH)[i])
            if i==2:
                self.ball('Ladle',x,4.67,-3.256,.443,.469,.224,STEEL,MT)
                self.ball('LadleLight',x-.044,4.731,-3.161,.21,.26,.06,HI,MT)
            else:
                b('Blade',x,4.62,-3.244,.405,.607,.051,ALU,MT,(-9,0,0))
                if i==1:
                    for d in (-1,0,1):
                        b('Slot',x+d*.1,4.608,-3.213,.043,.334,.021,TIN,MT,(-9,0,0))
        for side,col in ((0,TEAL),(1,RED)):
            x=5.784+side*.659
            b('Towel',x,5.303,-3.243,.707,1.444,.162,MILK)
            for k in range(2):
                b('Stripe',x,4.727+k*.102,-3.157,.703,.049,.03,col)
        # Extractor hood and charcoal range filters.
        b('Canopy',0,6.198,-3.098,3.097,.469,1.033,STEEL,MT)
        b('Lip',0,6.015,-2.562,3.158,.078,.114,LOW,MT)
        b('Panel',0,6.21,-2.565,2.885,.285,.056,'BAC4C3',MT)
        for i in range(8):
            b('Filter',-.992+i*.164,6.199,-2.529,.066,.168,.021,LOW,MT,(0,0,-23))
        for i in (0,1,2):
            c('Control',.583+i*.262,6.214,-2.506,.132,.09,(LOW,LOW,RED)[i],axis='z')
        # Two open shelves of pantry supplies.
        self.herb(-7.233,6.79,-2.91,.858)
        for i in range(3):
            self.jar(-6.54+.635*i,6.789,-2.918,.835,(WALNUT,RED,GOLD)[i])
        for i in range(4):
            self.ketchup(5.311+i*.648,6.79,-2.859,.922+(i%2)*.173,(GOLD,RED,COPPER,TEAL)[i])
        self.group='KitchenSign'
        b('PineTrim',0,8.36,-3.404,9.848,2.15,.437,BEECH,WD)
        b('Marquee',0,8.36,-3.202,9.605,1.909,.231,GOLD)
        b('KitchenSignPlate',0,8.36,-3.05,9.3,1.72,.22,DEEP)
        self.group='ColdStorage'
        for side in (-1,1):
            # Tall pantry and matching wall units.
            x=side*11.03
            b('Fridge',x,4.155,-1.788,3.073,8.31,3.284,DEEP,collide=True)
            b('Freezer',x,6.804,-.061,2.983,2.719,.271,MINT)
            b('Cooler',x,2.946,-.061,2.983,4.817,.271,'B5E5D1')
            b('FreezerTrim',x,5.565,.099,2.927,.168,.099,TEAL)
            for y,h in ((6.287,.721),(4.023,1.634)):
                b('VerticalPull',x-side*.994,y,.221,.165,h,.257,ALU,MT)
                b('Grip',x-side*.994,y,.364,.12,h-.235,.078,HI,MT)
            b('Plate',x+side*.64,7.669,.12,.935,.335,.072,RED)
            b('Badge',x+side*.64,7.666,.167,.636,.076,.025,MILK)
            b('List',x+side*.195,4.253,.118,1.168,1.551,.073,MILK,rot=(0,0,-7*side))
            c('Magnet',x+side*.228,4.824,.228,.217,.185,GOLD,axis='z')
            for i in range(6):
                b('Vent',x-1.001+i*.4,.277,-.121,.264,.155,.116,TIN,MT)
            for k in range(2):
                b('WallShelf',side*8.441,4.425+k*2.35,-2.826,1.651,.21,1.535,TEAK,WD)
            self.herb(side*8.434,6.89,-2.859,1.42)
            self.jar(side*8.434,4.544,-2.679,1.415,RUBY if side>0 else TEAK)
        # Clock and framed poster keep the room readable at avatar height.
        self.group='CafeDecor'
        c('ClockRim',-10.867,10.325,-3.37,2.95,.375,RED,axis='z')
        c('Clock',-10.867,10.325,-3.16,2.708,.119,MILK,axis='z')
        for i in range(12):
            t=radians(i*30)
            b('Hour',-10.867+1.126*sin(t),10.325+1.126*cos(t),-3.09,.072,.187,.062,INK,rot=(0,0,-30*i))
        for h,t in ((.606,-51),(.932,57)):
            b('Hand',-10.867+h*.5*sin(radians(t)),10.325+h*.5*cos(radians(t)),-3.039,.082,h,.074,DEEP,rot=(0,0,-t))
        c('Pin',-10.867,10.325,-2.984,.191,.067,RED,axis='z')
        b('Poster',10.71,10.328,-3.487,3.654,3.32,.421,WALNUT)
        b('Border',10.71,10.328,-3.243,3.452,3.131,.112,MILK)
        b('Art',10.71,10.328,-3.174,3.246,2.924,.053,RED)
        self.toast(10.71,10.331,-3.078,1.224)

    def cash(self):
        b,c=self.box,self.cyl
        self.group='GuestCounter'
        b('Kick',0,.16,10.421,15.37,.32,1.619,INK)
        b('Bar',0,1.532,10.421,15.859,2.682,1.671,RED,collide=True)
        b('RubberRail',0,.329,11.275,15.966,.17,.129,RUBY)
        b('Edge',0,2.796,11.258,15.98,.149,.129,RUBY)
        for i in range(35):
            b('Flute',-7.725+i*.454,1.559,11.261,.068,2.261,.065,'F36143')
        b('Apron',0,2.95,10.424,16.05,.231,1.865,BEECH,WD)
        b('Countertop',0,3.076,10.424,16.075,.148,1.864,MILK,collide=True)
        b('Workface',0,1.457,9.547,15.789,2.43,.154,BEECH,WD)
        for x in (-6,-2,2,6):
            b('Door',x,1.471,9.456,3.872,2.28,.103,BIRCH,WD)
            b('Slot',x,2.241,9.359,1.142,.115,.112,WALNUT,WD)
        for x in (-4.8,0,4.8):
            b('ServeMat',x,3.154,10.423,2.947,.023,1.54,TEAL)
            for side in (-1,1):
                b('Stripe',x,3.171,10.423+.662*side,2.658,.022,.037,CREAM)
            c('Badge',x,1.582,11.376,2.179,.155,MILK,axis='z')
            self.toast(x,1.578,11.52,.747)
        # Original point-of-sale terminal, receipt printer & tiny brass call bell.
        self.group='Register'
        b('Till',-7.21,3.313,10.388,1.413,.291,1.20,INK)
        b('CashDrawer',-7.206,3.316,9.775,1.221,.179,.08,TEAL)
        b('Post',-7.211,3.708,10.435,.282,.495,.206,TIN,MT)
        b('Screen',-7.194,4.057,10.309,1.547,.972,.17,INK,rot=(14,0,0))
        b('LCD',-7.194,4.078,10.211,1.379,.811,.038,'5EBDB0',rot=(14,0,0))
        b('Receipt',-7.194,4.11,10.166,.807,.464,.032,MILK,rot=(14,0,0))
        b('Pay',-7.194,3.799,10.104,.444,.073,.032,GOLD,rot=(14,0,0))
        c('Bell',2.41,3.214,10.652,.73,.121,INK)
        self.ball('Dome',2.41,3.317,10.652,.647,.451,.647,GOLD,MT)
        c('Striker',2.41,3.571,10.652,.12,.183,STEEL,MT)
        c('Button',2.41,3.652,10.652,.237,.08,RUBY)
        self.herb(7.177,3.152,10.459,1.214)
        b('Dispenser',-2.407,3.503,10.685,1.062,.698,.682,STEEL,MT)
        b('Slot',-2.407,3.863,10.685,.727,.03,.144,SHADE)
        b('Napkin',-2.407,4.073,10.685,.63,.508,.083,MILK,rot=(4,-6,-7))

    def pendant(self,x,z):
        c,a=self.cyl,self.ball
        c('Drop',x,12.833,z,.083,5.713,INK)
        c('Cap',x,9.918,z,.426,.564,GOLD,MT)
        a('Shade',x,9.618,z,2.017,1.236,2.017,RED)
        c('Rim',x,9.448,z,2.168,.205,RUBY)
        c('Interior',x,9.314,z,1.937,.103,CREAM)
        a('Globe',x,9.204,z,.738,.651,.738,'FFF3C6',NE)

    def shell(self):
        b,c=self.box,self.cyl
        self.group='Floor'
        b('Ground',0,-.458,8.772,26.42,.862,27.01,'E2CCB0')
        b('CafeFloor',0,-.024,8.772,26.382,.048,27.008,BONE,collide=True)
        # Large square ochre floor tiling, small terracotta corner insets.
        for i in range(11):
            b('Grout',-11.783+i*2.356,.002,8.683,.037,.022,26.615,'DBC1A2')
            b('Grout',0,.002,-3.21+i*2.356,26.48,.022,.037,'DBC1A2')
        for i in range(6):
            for j in range(6):
                b('Diamond',-11.783+i*4.712,.014,-3.21+j*4.712,.31,.023,.31,'CF8162',rot=(0,45,0))
        b('ChefMat',0,.029,4.029,14.12,.052,2.484,'176761')
        for s in (-1,1):
            b('Braid',0,.056,4.031+s*1.094,13.813,.021,.043,'66ACA1')
            b('Braid',s*6.892,.056,4.031,.043,.021,2.196,'66ACA1')
        for j in range(7):
            b('Tread',0,.055,3.289+j*.247,13.444,.02,.045,'1E7A70')
        self.group='Walls'
        for side in (-1,1):
            x=side*13.07
            b('Wall',x,7.914,8.977,.681,15.828,27.188,MILK,collide=True)
            b('Base',side*12.719,1.679,9.144,.19,3.358,26.306,TEAL)
            b('Skirting',side*12.623,.267,9.315,.146,.484,26.019,DEEP)
            b('Rail',side*12.582,3.401,9.122,.341,.349,26.334,BEECH,WD)
            b('Cornice',side*12.692,13.753,9.126,.389,3.445,26.297,'E6A64F')
            b('Rose',side*12.436,12.104,9.126,.253,.302,26.296,RED)
            # Neat ribbed wainscot below framed wall decor.
            for i in range(24):
                b('Flute',side*12.608,1.846,-2.919+i*1.034,.093,2.684,.119,DEEP)
            for z in (4.133,9.621,15.272):
                b('WalnutFrame',side*12.543,7.268,z,.367,4.691,3.865,WALNUT,WD)
                b('Print',side*12.344,7.268,z,.079,4.436,3.612,BONE)
                col=RED if (z<5 or z>12) else TEAL
                b('Art',side*12.287,7.632,z,.067,3.266,3.299,col)
                c('Moon',side*12.207,7.653,z,2.598,.111,CREAM,axis='x')
                if z>12:
                    # a fried egg
                    self.ball('White',side*12.122,7.624,z,.142,1.625,2.121,WHITE,rot=(27,0,0))
                    c('Yolk',side*12.036,7.676,z,.941,.113,GOLD,axis='x')
                elif z>5:
                    # cute, compact milk carton
                    b('Cup',side*12.085,7.529,z,.167,1.433,1.065,WHITE)
                    b('Lid',side*12.057,8.271,z,.192,.234,1.346,INK)
                    b('Coffee',side*11.974,7.498,z,.057,.605,1.078,BEECH)
                else:
                    # a layered toast pictogram
                    for dy,w,h,fill in ((-.55,1.806,.356,TEAK),(-.249,1.989,.215,LEAF),
                                       (.003,1.666,.306,'ED7368'),(.255,1.95,.173,GOLD),(.517,1.799,.337,BEECH)):
                        b('Toast',side*12.104,7.657+dy,z,.133,h,w,fill)
                for y,d in ((5.713,1.882),(5.461,1.253)):
                    b('Legend',side*12.302,y,z,.073,.143,d,DEEP)
        # Main ceiling is non-shadowing and sits above all playable cameras.
        b('Ceiling',0,15.906,8.836,26.856,.398,27.272,'F7DDB3')
        b('Roof',0,16.195,8.84,27.633,.341,27.464,DEEP)
        for z in (1.58,8.72,15.862):
            b('Beam',0,15.551,z,26.15,.409,.45,TEAK,WD)
        for x in (-6.986,0,6.986):
            b('Panel',x,15.512,4.873,4.656,.395,1.481,WHITE)
            b('StripLight',x,15.263,4.873,4.376,.116,1.252,'FFF7DB',NE)
        self.group='Lights'
        for x in (-8.168,0,8.168):
            self.pendant(x,11.758)
        self.pendant(-8.771,18.168)
        self.group='Storefront'
        b('Fascia',0,13.041,22.117,26.85,5.578,.565,TEAL,collide=True)
        for x in (-12.971,-6.231,.062,5.898,12.978):
            b('Post',x,5.325,22.094,.565,10.65,.708,DEEP,collide=True)
        b('BelowGlass',-3.481,1.348,22.06,18.529,2.623,.429,TEAL,collide=True)
        b('Sill',-3.481,2.677,22.079,18.617,.244,.756,BEECH,WD)
        b('Frame',0,9.151,22.124,26.776,.311,.508,DEEP)
        b('Header',0,10.226,22.122,26.776,.266,.632,DEEP)
        b('Glass',-3.488,5.915,22.055,18.574,6.461,.118,'B8E5E8',GL,collide=True,alpha=.879)
        b('Glass',0,9.687,22.077,26.725,.922,.106,'A9E1E2',GL,alpha=.734)
        for j in range(16):
            b('Pane',-12.548+j*1.682,9.664,22.119,.154,.873,.362,DEEP)
        # The open street door is on the right side looking toward +Z.
        b('EntryMat',9.42,.03,20.435,5.061,.065,2.979,TEAL)
        b('Door',12.349,4.129,23.831,.347,8.074,3.498,RED,collide=True,rot=(0,10,0))
        b('Window',12.142,4.942,23.88,.101,5.051,2.758,'7DBBB5',rot=(0,10,0))
        b('Pull',11.962,3.9,24.663,.233,1.594,.18,HI,MT,rot=(0,10,0))
        # Door notices and copper hanging light.
        for side in (-1,1):
            b('Chain',3.082+.929*side,8.237,21.812,.058,1.848,.053,INK)
        b('Open',3.082,7.252,21.806,3.288,1.296,.192,RED)
        self.toast(3.082,7.277,21.973,.592)
        self.group='FrontSign'
        b('Border',0,12.4,22.392,15.795,3.351,.346,RUBY)
        b('Gold',0,12.4,22.541,15.409,2.983,.198,CREAM)
        b('FrontSignPlate',0,12.4,22.6,15,2.65,.25,RED)
        for side in (-1,1):
            x=side*10.11
            c('LogoRim',x,12.394,22.473,4.356,.196,GOLD,axis='z')
            c('Logo',x,12.394,22.617,4.079,.197,RUBY,axis='z')
            self.toast(x,12.278,22.818,1.339,True)
        for i in range(23):
            x=(i-11)*1.179
            col=RED if i%2==0 else MILK
            b('Valance',x,9.543,24.105,1.181,.198,3.947,col,rot=(19,0,0))
            b('Apron',x,8.535,25.942,1.182,.762,.143,col)
            c('Scallop',x,8.189,25.946,1.181,.139,col,axis='z')
        b('CanopyRod',0,8.837,25.779,27.215,.214,.176,DEEP,MT)

    def seating(self):
        b,c=self.box,self.cyl
        self.group='DineIn'
        # Banquette, table, pressed tile and a pair of diner stools.
        b('BenchBase',-11.068,.726,16.582,2.637,1.452,8.589,TEAK,WD,collide=True)
        b('Backrest',-12.039,2.109,16.582,.562,3.153,8.522,RUBY)
        for seat in range(4):
            z=13.387+seat*2.108
            b('Cushion',-10.992,1.637,z,2.472,.513,2.034,'E45943',collide=True)
            b('Piping',-9.739,1.618,z,.056,.051,1.985,'F99B6B')
            b('Back',-11.876,2.823,z,.443,1.875,2.04,RED,rot=(0,0,7.4))
            for ss in (-1,1):
                c('Button',-11.618,2.68,z+ss*.449,.134,.114,RUBY,axis='x')
        for z in (14.38,18.826):
            x=-8.673
            c('Base',x,.136,z,1.942,.251,DEEP)
            c('Post',x,1.481,z,.386,2.819,STEEL,MT)
            b('Table',x,2.917,z,3.403,.22,3.547,BEECH,WD,collide=True)
            b('Top',x,3.048,z,3.497,.172,3.598,BIRCH,WD)
            self.ketchup(x,3.141,z+1.146,.84,RED)
            self.ketchup(x+.614,3.141,z+1.146,.809,GOLD)
            self.stool(-6.069,z)
        # Bar at the street window. Leave a broad center aisle for the line.
        b('Bar',.342,3.204,20.864,9.874,.268,1.979,TEAK,WD,collide=True)
        b('Top',.342,3.36,20.856,9.964,.117,2.031,BIRCH,WD)
        for x in (-3.338,.289,4.086):
            b('Leg',x,1.612,20.975,.306,3.155,1.503,DEEP,MT)
        for x in (-2.961,.211,3.375):
            self.stool(x,18.733)
        self.herb(4.53,3.427,20.921,1.118)
        self.herb(-3.776,3.427,20.921,1.108)
        self.herb(11.205,.01,13.282,2.528)

    def stool(self,x,z):
        c=self.cyl
        c('Shoe',x,.123,z,1.297,.212,INK)
        c('Post',x,1.118,z,.233,2.073,STEEL,MT)
        c('Rest',x,.642,z,.963,.129,TIN,MT)
        c('Lip',x,1.893,z,1.553,.216,RUBY)
        c('Seat',x,2.069,z,1.582,.313,RED,collide=True)
        c('Piping',x,1.967,z,1.593,.054,'F58953')

    def tree(self,x,z,s):
        b,c,r=self.box,self.cyl,self.r
        c('Planter',x,.54,z,3.426,1.087,BEECH,collide=True)
        c('Band',x,.952,z,3.597,.276,WALNUT)
        c('Mulch',x,1.103,z,3.267,.136,'6E4333')
        c('Trunk',x,3.684*s,z,.852*s,6.525*s,TEAK,WD)
        for i in range(6):
            u=i*pi/3
            self.ball('GroundCover',x+1.163*sin(u),1.369,z+1.163*cos(u),1.236,.911,1.239,(LEAF,LIME,SPRUCE)[i%3])
        for sign in (-1,1):
            b('Bough',x+sign*.824*s,6.507*s,z,.532*s,4.405*s,.499*s,TEAK,WD,(0,0,-sign*26))
        for i in range(7):
            t=i*pi*2/7
            d=s*r.uniform(3.201,4.821)
            self.ball('LeafCanopy',x+2.048*s*sin(t),s*r.uniform(7.044,8.914),z+2.048*s*cos(t),
                      d,d*.938,d,(LEAF,'72B95F','7CC45D','66B064')[i%4])
        self.ball('LeafCanopy',x,10.086*s,z,5.236*s,5.382*s,5.838*s,LIME)
        self.ball('LeafCanopy',x+1.596*s,10.683*s,z-1.103*s,3.023*s,2.831*s,3.633*s,'B4D95E')

    def lamppost(self,x,z):
        c,b=self.cyl,self.box
        c('Foot',x,.55,z,.828,1.093,INK,collide=True)
        c('Post',x,5.218,z,.287,9.329,DEEP)
        c('Ring',x,8.871,z,.446,.254,GOLD)
        c('LampBase',x,9.632,z,1.212,.324,INK)
        c('Lamp',x,10.548,z,1.267,1.519,'FFF1BD',NE)
        c('Hat',x,11.402,z,1.735,.278,DEEP)
        self.ball('Crown',x,11.543,z,1.441,.727,1.441,INK)
        c('Finial',x,11.935,z,.244,.473,GOLD)
        b('BannerBar',x-1.047,8.58,z,2.221,.111,.122,INK)
        b('Flag',x-1.125,6.465,z,1.777,4.223,.108,RED)
        b('Band',x-1.123,4.618,z+.065,1.766,.156,.044,CREAM)
        for ang in (-35,35):
            b('Sun',x-1.124,6.611,z+.074+.01*(ang/35),.922,.922,.084,GOLD,rot=(0,0,ang))

    def rowhouse(self,x,z,face,width,floors,facade,trim,shade):
        """Warm neighborhood backdrop seen through the service window."""
        b=self.box
        h=11+floors*7.8
        b('Block',x,h*.5,z-face*6.51,width,h,13.021,facade,collide=True)
        b('Coping',x,h+.151,z-face*6.49,width+.153,.505,13.483,trim)
        b('Fascia',x,10.974,z+.058*face,width,.759,.663,trim)
        b('Frieze',x,9.931,z+.132*face,width-.082,1.613,.533,shade)
        b('Shopfront',x,4.122,z+.063*face,width-1.683,7.932,.182,'446670')
        for n in range(7):
            dx=width*.138*(n-3)
            b('Mullion',x+dx,4.174,z+.173*face,.246,7.954,.187,trim)
            if n<6:
                b('Shadow',x+dx+.069*width,6.343,z+.168*face,.138*width-.27,3.138,.103,'73ACAF')
        b('Threshold',x,.326,z+.337*face,width-.965,.657,.847,trim)
        b('Rail',x,3.836,z+.247*face,width-.958,.202,.206,trim)
        for i in range(13):
            b('Awning',x+width/13*(i-6),8.535,z+1.141*face,width/13,.382,2.616,shade if i%2==0 else BONE,
              rot=(18*face,0,0))
        for level in range(floors):
            y=14.93+level*7.806
            for j in (-1,0,1):
                dx=j*width*.304
                b('Reveal',x+dx,y,z+.061*face,width*.241,5.378,.287,trim)
                b('Pane',x+dx,y,z+.214*face,width*.211,4.973,.154,'67939A')
                b('Reflection',x+dx,y+1.341,z+.297*face,width*.21,2.265,.067,'93C7C5')
                b('Mullion',x+dx,y,z+.382*face,.164,5.191,.176,trim)
                b('Sill',x+dx,y-2.706,z+.458*face,width*.257,.286,.941,BONE)
        b('Stack',x+width*.271,h+.793,z-face*5.229,3.667,2.88,2.993,facade)
        b('Cornice',x+width*.271,h+2.126,z-face*5.229,4.058,.542,3.523,trim)

    def van(self,x,z):
        # Tiny electric delivery van, parked on the far side.
        b,c=self.box,self.cyl
        b('Body',x,1.955,z,9.471,1.999,4.111,TEAL,collide=True)
        b('Cabin',x-.387,3.618,z,7.745,2.218,3.929,BONE,collide=True)
        b('Bumper',x,.996,z,9.978,.538,4.191,STEEL,MT)
        b('Windshield',x+3.495,3.61,z,.129,1.679,3.692,'294957')
        b('Roof',x-.373,4.753,z,8.193,.314,4.152,CREAM)
        for side in (-1,1):
            for j in range(3):
                b('Window',x-2.91+j*2.469,3.685,z+side*1.97,2.026,1.542,.171,'305863')
            b('Light',x+4.73,2.128,z+side*1.438,.132,.591,.708,'FFE59C',NE)
            for k in (-1,1):
                c('Tire',x+k*3.131,.903,z+side*1.915,1.861,.639,BLACK,axis='z')
                c('Hub',x+k*3.131,.903,z+side*2.239,1.106,.089,ALU,MT,'z')
        b('Grille',x+4.757,1.886,z,.105,.513,1.574,DEEP)

    def street(self):
        b=self.box
        self.group='Sidewalk'
        b('Paving',0,-.591,27.112,85.75,1.161,11.47,'DBC7AD',collide=True)
        for j in range(31):
            b('Curb',-40.531+j*2.701,-.229,32.90,2.663,.548,.616,'F7DCB6',collide=True)
            b('Paver',-40.531+j*2.701,-.006,27.571,.052,.02,9.814,'C5AD99')
        for j in range(7):
            b('Grout',0,-.006,22.648+j*1.535,85.55,.021,.056,'C5AD99')
        b('CycleLane',0,-.006,30.429,85.68,.022,.734,'E8A452')
        for k in range(3):
            b('Stripe',0,.005,30.222+k*.221,85.69,.023,.065,'FFE199')
        self.group='Street'
        b('Road',0,-.948,40.612,85.666,1.334,15.217,'6C7681',collide=True)
        b('Kerb',0,-.515,49.628,85.691,.993,4.075,'D8BAB1',collide=True)
        for i in range(13):
            b('LaneStripe',-39.465+6.59*i,-.273,40.423,3.75,.033,.188,MILK)
        for z in (33.645,47.033):
            b('LaneSide',0,-.276,z,85.61,.041,.212,GOLD)
        for i in range(9):
            b('Crossing',9.658,-.269,34.565+1.484*i,5.735,.039,.734,'F7E6CB')
        for sign in (-1,1):
            self.tree(sign*16.686,27.704,1.103)
            self.tree(sign*27.824,49.731,1.451)
            self.lamppost(sign*21.66,29.507)
        self.tree(-7.934,49.012,1.292)
        self.lamppost(14.302,48.767)
        self.van(-21.865,43.779)
        self.group='Neighbors'
        self.rowhouse(-28.214,21.187,1,29.552,2,'E3AA87',MILK,'BF6258')
        self.rowhouse(28.236,21.776,1,29.621,1,'F5DA8F',DEEP,'3B9477')
        self.rowhouse(-28.841,51.111,-1,28.773,1,'F1D799','B65C42','E47955')
        self.rowhouse(.002,51.07,-1,28.91,2,'91CABC',MILK,'3B837D')
        self.rowhouse(28.935,51.105,-1,28.957,1,'ECAC95',MILK,'DB5443')
        # World edge blockers are invisible and only occupy non-interactive street ends.
        for side in (-1,1):
            b('Limit',side*42.199,6.032,36.675,.681,20,30.803,MILK,collide=True,alpha=1)
        self.group='Entry'
        for side in (-1,1):
            self.herb(side*11.57,0,26.736,2.326)
        self.herb(-5.918,0,24.228,2.531)
        self.herb(5.293,0,24.334,2.151)
        # Branded walk-up menu board under the awning.
        x,z=-8.765,25.127
        for side in (-1,1):
            for s in (-1,1):
                b('Leg',x+side*1.662,2.329,z+s*.627,.229,4.984,.258,TEAK,WD,(-15*s,0,0))
        b('Frame',x,2.646,z+.535,3.361,3.628,.228,BIRCH,WD,(-15,0,0))
        b('Board',x,2.688,z+.666,3.099,3.338,.155,DEEP,rot=(-15,0,0))
        b('Hinge',x,4.595,z,3.649,.316,.453,WALNUT,WD)
        for i in range(5):
            b('Menu',x-.266,3.621-i*.446,z+.524+i*.123,1.768-.102*i,.133,.051,MILK,rot=(-15,0,0))
            b('Price',x+.986,3.621-i*.446,z+.524+i*.123,.457,.176,.055,GOLD,rot=(-15,0,0))


def world():
    cafe=Cafe()
    cafe.cookline()
    cafe.kitchen()
    cafe.cash()
    cafe.shell()
    cafe.seating()
    cafe.street()
    return cafe.parts
