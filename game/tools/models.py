"""Original Toast Rush miniature props. Local pivots on worktop, +Y up, face -Z."""
import math

LAYER = dict(Bread=.215, Egg=.17, Ham=.10, Cheese=.055, Bacon=.095, Sauce=.055, Pickle=.10, Cabbage=.105)


class Kit(list):
    def part(self, name, color, pos, size, rot=(0,0,0), shape="Block", mat="SmoothPlastic"):
        self.append(dict(name=name+str(len(self)+1), color=color,
                         pos=[round(v,5) for v in pos], size=[round(v,5) for v in size],
                         rot=list(rot), shape=shape, material=mat))

    def ball(self,n,c,p,s,r=(0,0,0)):
        self.part(n,c,p,s,r,"Ball")

    def coin(self,n,c,p,w,h,d=None,m="SmoothPlastic"):
        """Flat on a table."""
        self.part(n,c,p,(h,w,w if d is None else d),(0,0,90),"Cylinder",m)

    def disc(self,n,c,p,w,h,d):
        """Facing the viewer."""
        self.part(n,c,p,(d,h,w),(0,90,0),"Cylinder")

    def slab(self,n,c,p,s,r):
        """Rounded horizontal edges. Tiny insets prevent overlapping coplanar faces."""
        x,y,z=p
        w,h,d=s
        self.part(n,c,(x,y,z),(w-2*r,h,d))
        self.part(n,c,(x,y,z),(w,h-.002,d-2*r))
        for a in (-1,1):
            for b in (-1,1):
                self.coin(n,c,(x+a*(w/2-r),y,z+b*(d/2-r)),r*2,h-.004)

    def roundface(self,n,c,p,s,r):
        x,y,z=p
        w,h,d=s
        self.part(n,c,(x,y,z),(w-2*r,h,d))
        self.part(n,c,(x,y,z),(w,h-2*r,d-.004))
        for a in (-1,1):
            for b in (-1,1):
                self.disc(n,c,(x+a*(w/2-r),y+b*(h/2-r),z),r*2,r*2,d-.009-.003*b)


def bread(stage):
    k=Kit()
    crust, crumb, edge, marks, highlight = [
        ('CE7D38','FFF0C3','FFE3A4','EFC483','FFFAE5'),
        ('B96322','FFCC66','FFD878','D68734','FFDF95'),
        ('A65322','EEA343','FFCC67','AB5726','FFD37F'),
        ('3F2D2B','594134','805137','2C2524','916449')
    ][stage]
    def slice_(n,c,y,h,inset):
        # A twin-domed milk loaf, tucked waist and two curved heels.
        w=1.18-2*inset
        k.part(n,c,(0,y,.055),(w,h,.92-2*inset))
        k.part(n,c,(0,y,.49-inset),(w-.22,h-.002,.27))
        for i in (-1,1):
            k.coin(n,c,(i*(w/2-.11),y,.515-inset),.22,h-.004)
            k.coin(n,c,(i*(.31-inset*.44),y,-.356+inset*.35),.69-inset*1.12,h-.006,.60-inset*1.3)
    slice_("Crust",crust,.10,.166,0)
    # Baked side is still visible after the sandwich is picked up.
    slice_("Heel",'FFF0C3' if stage<2 else crumb,.021,.042,.072)
    slice_("Crumb",edge,.18,.039,.063)
    if stage:
        slice_("Honey",crumb,.197,.018,.137)
    for i,(x,z,w) in enumerate([(-.35,.36,.084),(-.15,-.36,.062),(.33,-.255,.088),(.26,.28,.048),(.36,.39,.063),(-.37,.205,.051),(-.28,-.21,.051)]):
        k.coin("AirPocket",marks if i%3 else highlight,(x,.206 if stage else .2,z),w,.011,w*.81)
    if stage:
        for i in (-1,0,1):
            k.part("Sear",marks,(i*.205,.208,-.01+i*.081),(.04,.013,.59 if i else .75),(0,23,0))
    return k


def egg(stage):
    k=Kit()
    outside,inside,corn,leaf = [
        ('FFCA37','FFEA7A','FFAF08','5F9A49'),
        ('E69222','FFD453','FFAB08','488337'),
        ('C6771C','FEBF3D','FFDC5C','478145'),
        ('40322E','6D4532','9F6123','454134')
    ][stage]
    k.slab("Omelet",outside,(0,.078,0),(1.16,.14,1.09),.11)
    k.slab("Fold",inside,(0,.084,0),(1.065,.157,1),.09)
    for i,(x,z,ang) in enumerate([(-.38,-.32,34),(.31,.36,60),(-.20,.30,-5),(.06,-.34,22),(.38,-.20,22),(-.085,.018,-24)]):
        k.ball("Sweetcorn",corn,(x,.155,z),(.158,.047,.133),(0,ang,0))
        if i%2==0:
            k.ball("Glint",'FFE987' if stage<3 else '835032',(x+.026,.173,z-.025),(.063,.012,.058))
        k.part("Scallions",leaf,(x+.057,.163,z+.097),(.09,.015,.036),(0,ang+35,0))
    for i in (-1,1):
        k.part("Scallion",leaf,(i*.30,.164,.025),(.125,.016,.046),(0,i*31,0))
        k.ball("White",'FFF2BF' if stage<3 else 'A26C42',(i*.42,.16,.255),(.11,.023,.08))
    return k


def ham(stage):
    k=Kit()
    rim,pink,fat,sear=[
        ('D46965','FC9B9C','FFD3CC','EF8986'),('BD5852','F48870','FFBA9C','BD4A39'),
        ('953F37','E5755C','FFA888','933D2D'),('3F2723','704234','94604C','332121')
    ][stage]
    k.slab("Rind",rim,(0,.048,0),(1.20,.084,1.14),.204)
    k.slab("Meat",pink,(0,.078,0),(1.117,.026,1.058),.166)
    k.slab("Underside",'FC9B9C' if stage<2 else pink,(0,.012,0),(1.116,.024,1.06),.17)
    for i,(x,z,w) in enumerate([(-.30,-.36,.06),(-.24,-.30,.04),(.20,.18,.099),(.4,-.18,.07),(-.38,.15,.08),(.12,.41,.041),(.01,-.236,.07)]):
        k.coin("Marbling",fat,(x,.091,z),w,.01,w*.8)
    for side in (-1,1):
        for i in (-1,0,1):
            k.part("Crosshatch",sear,(i*.197,.0945+.0009*side,side*i*.197),
                   (1.16 if not i else .77,.01,.037 if stage else .020),(0,side*45,0))
    return k


def cheese():
    k=Kit()
    k.slab('Cheddar','F98912',(0,.021,0),(1.225,.042,1.21),.047)
    k.part('Gold','FFB323',(0,.043,0),(1.18,.017,1.165))
    for x,z,r in [(-.35,-.35,.168),(-.16,-.27,.063),(.31,.256,.125),(.316,-.35,.129),(-.146,.315,.086)]:
        k.coin('Bubble','E48200',(x,.052,z),r,.012)
        k.coin('Glint','FFA410',(x-.01,.053,z+.008),r*.8,.013)
    return k


def bacon(stage):
    k=Kit()
    dark,lean,fat=[
        ('BF4D47','EF7770','FFE0C7'),('BA4532','EC684A','FFC592'),
        ('903C2B','C7442F','F2A65C'),('33211F','573426','91664A')
    ][stage]
    for side in (-1,1):
        for i in range(4):
            # Each ribbon waves in and out of the pan.
            rise=(1 if i%2 else -1)*side
            x,z=.241*side,(i-1.5)*.30
            rot=(rise*7,0,0)
            k.part("Rim",dark,(x,.044,z),(.407,.05,.318),rot)
            k.part("Lean",lean,(x,.060,z),(.38,.046,.316),rot)
            k.part("Fat",fat,(x+(.068+.015*rise)*side,.078,z),(.078,.017,.311),rot)
            k.part("Streak",fat,(x-(.115+.012*rise)*side,.076,z),(.035,.019,.31),rot)
    return k


def pickles():
    k=Kit()
    for i,(x,z) in enumerate([(-.257,-.23),(.257,-.225),(-.244,.282),(.269,.28)]):
        k.coin("Cucumber","37704A",(x,.045,z),.484,.09)
        k.coin("Flesh","ADCF55",(x,.078,z),.421,.04)
        k.coin("Core","D6E972",(x,.088,z),.308,.024)
        for a in range(4):
            theta=(i+.7)+a*math.pi/2
            k.ball("Seed","F2F2BF",(x+math.cos(theta)*.102,.099,z+math.sin(theta)*.102),(.045,.016,.082),(0,-math.degrees(theta),0))
    return k


def cabbage():
    k=Kit()
    k.slab("Leaf",'74AE44',(0,.03,0),(.97,.053,.94),.145)
    for i in range(12):
        a=i*math.pi/6
        c=('9ACD57','C0E561','8FCB57','D8ED8B')[i%4]
        k.ball("Ruffle",c,(.46*math.cos(a),.051,.45*math.sin(a)),(.32,.095,.38),(0,5-i*30,0))
    for i in range(7):
        k.part("Shreds",('C8E977','A3CF48','E2F599')[i%3],((i-3)*.111,.08+i*.002,(-1)**i*.072),(.093,.03,.59+.073*(i%3)),(0,7-(i%3)*12,0))
    for i in (-1,1):
        k.part("Shreds",'F4F8AC',(0,.098,i*.07),(.73,.02,.04),(0,i*30,0))
    return k


def sauce():
    k=Kit()
    for i in range(5):
        # One continuous stroke from rear to front.
        z=(i-2)*.191
        tilt=1 if i%2==0 else -1
        k.part("Drizzle","E05A1F",(0,.023,z),(.99,.046,.10),(0,-tilt*11.25,0))
        k.part("Sheen","FA852E",(0,.042,z),(.975,.026,.069),(0,-tilt*11.25,0))
        k.ball("Turn","EE6B23",(.475*tilt,.029,z+.096),(.129,.06,.122))
    k.ball("Drop","F9832A",(-.467,.028,-.46),(.131,.056,.119))
    return k


def bottle():
    k=Kit()
    k.coin("Base","B13B1C",(0,.049,0),.482,.098)
    k.coin("Sauce","EF6130",(0,.391,0),.50,.653)
    k.ball("Shoulder","FF6930",(0,.701,0),(.499,.23,.499))
    k.coin("Band","FFEDBE",(0,.383,0),.51,.292)
    for y in (.271,.495):
        k.coin("Line","DB4934",(0,y,0),.515,.014)
    for a in (-1,1):
        k.disc("Logo","E74229",(0,.386,a*.255),.177,.177,.025)
        k.part("Star","FFEC99",(0,.387,a*.269),(.075,.075,.015),(0,0,45))
    k.coin("Neck","8C211C",(0,.806,0),.316,.078)
    k.coin("Lid","D52323",(0,.864,0),.334,.092)
    for i in range(4):
        k.coin("Spout","F43B24",(0,.929+i*.053,0),.173-.033*i,.055)
    k.coin("Tip","A2221B",(0,1.136,0),.068,.048)
    return k


def parcel():
    k=Kit()
    k.slab("Parchment","F2DDBA",(0,.36,0),(1.3,.72,1.234),.081)
    k.part("Fold","FFF3D9",(0,.61,0),(1.26,.249,1.211))
    for s in (-1,1):
        for h in range(2):
            k.part("Tuck","FCECCF",(s*(.64+h*.004),.365+h*.085,0),(.025,.36,.77),((h*2-1)*24,0,0))
    k.part("Sleeve","C0302C",(0,.382,0),(.765,.74,1.258))
    k.part("SleeveFace","E74631",(0,.749,0),(.765,.023,1.25))
    for side in (-1,1):
        k.part("Piping","FFAD56",(side*.333,.39,0),(.025,.75,1.267))
    k.coin("Seal","8F302A",(0,.763,0),.58,.012)
    k.coin("Seal","FFF5D9",(0,.773,0),.548,.016)
    # Happy toast seal, oriented toward the cook.
    k.part("Logo","A4532B",(0,.784,0),(.283,.017,.287))
    k.part("Logo","FFB545",(0,.794,.003),(.24,.015,.232))
    for side in (-1,1):
        k.coin("Logo","A4532B",(side*.071,.784,-.102),.203,.019)
        k.coin("Logo","FFB545",(side*.071,.795,-.102),.156,.019)
        k.coin("Eyes","4F2D26",(side*.052,.807,0),.035,.019)
    k.part("Smile","803F21",(0,.808,.055),(.064,.024,.019))
    for side in (-1,1):
        for j in range(3):
            k.part("Brand","F9C676",(side*.479,.737,(j-1)*.313),(.087,.012,.087),(0,45,0))
    return k


def spatula():
    k=Kit()
    k.part("Blade","A6B3BF",(0,.035,.486),(.78,.057,.785),mat="Metal")
    k.part("Lip","DBE6E9",(0,.022,.058),(.78,.025,.113),(-8,0,0),mat="Metal")
    for j in (-1,0,1):
        k.part("Slot","465362",(j*.174,.065,.447),(.066,.015,.467))
        for s in (-1,1):
            k.coin("Slot","465362",(j*.174,.066,.447+s*.23),.066,.014)
    for s in (-1,1):
        k.part("Shoulder","BECED2",(s*.173,.038,.854),(.371,.045,.12),(0,s*19,0),mat="Metal")
    k.part("Neck","C4D1D7",(0,.196,1.102),(.214,.088,.579),(-32,0,0),mat="Metal")
    k.part("Ferrule","E7472B",(0,.332,1.34),(.255,.166,.132),(-12,0,0))
    k.part("Grip","282D35",(0,.44,1.85),(.253,.165,.965),(-12,0,0))
    k.part("Inlay","444751",(0,.525,1.834),(.17,.015,.81),(-12,0,0))
    for s in (-1,1):
        k.ball("Rivet","BECCD1",(0,.533+s*.060,1.835+s*.28),(.068,.025,.066),(-12,0,0))
    k.ball("GripCap","282D35",(0,.536,2.298),(.253,.165,.169),(-12,0,0))
    return k


def glove():
    k=Kit()
    k.ball("Palm","F7EDDC",(0,.171,.042),(.582,.32,.611))
    k.ball("Back","FFF7E7",(0,.215,.031),(.549,.246,.566))
    for i,length in enumerate((.365,.429,.418,.32)):
        x=(i-1.5)*.133
        k.ball("Finger","FFF5E4" if i%2 else "FFF9EA",(x,.146,-.088-length*.46),(.153,.203,length),(7,5-i*3,0))
        k.ball("Knuckle","FFF8E8",(x,.21,-.115),(.152,.181,.247))
    k.ball("Thumb","FBEEDC",(-.274,.133,-.055),(.198,.222,.371),(3,28,0))
    k.ball("ThumbTip","FFF9E9",(-.352,.135,-.178),(.175,.189,.184))
    k.disc("Cuff","B33029",(0,.173,.349),.53,.345,.255)
    k.disc("Piping","EF513A",(0,.173,.254),.555,.353,.072)
    k.disc("Seam","FFC265",(0,.173,.32),.535,.353,.032)
    return k


def guest(index):
    """Four distinct regulars. Guest4 has a courier's helmet and thermal box."""
    k=Kit()
    fur,cheek,coat,trim,paws = [
        ("D09560","FA9780","2B8C80","FFBF4D","A56C47"),   # Hazelnut
        ("FFF0D7","FF968E","DF6176","FFE69A","F6C993"),   # Bori
        ("88C88A","F5A387","415979","FFC150","73AC74"),   # Mugi
        ("293D55","FFAA8E","E84432","FFCB4D","FDA736"),   # Pepper
    ][index-1]
    dark="432D29" if index < 3 else "17263A"
    white="FFF2DB"
    blushY=(3.95 if index!=3 else 4.03)
    eyeY=4.206 if index!=3 else 4.536
    # Rounded boots, soles, trousers, tunic and little mitts.
    for s in (-1,1):
        k.part("Trouser","344255",(s*.432,.698,0),(.718,.86,.756))
        k.ball("Shoe",paws,(s*.433,.27,-.091),(.807,.49,1.036))
        k.part("Sole","4C3E38",(s*.428,.081,-.101),(.719,.162,.897))
        k.ball("Sleeve",coat,(s*1.03,2.01,0),(.66,1.365,.874),(0,0,s*13))
        k.ball("Paw",fur,(s*1.193,1.419,-.073),(.578,.58,.694))
        k.part("Cuff",trim,(s*1.13,1.653,0),(.611,.14,.697),(0,0,s*13))
    k.roundface("Jacket",coat,(0,1.841,0),(1.914,2.01,1.13),.313)
    k.part("Hem",trim,(0,1.155,-.567),(1.853,.092,.03))
    k.coin("Neck",fur,(0,2.87,0),1.033,.375,1.057)
    k.coin("Scarf",trim,(0,2.77,0),1.795,.309,1.35)
    k.part("Seam",white,(0,1.955,-.577),(.054,1.237,.019))
    for i in range(3):
        k.disc("Snap",trim,(.132,1.49+i*.413,-.598),.113,.113,.049)

    # The faces deliberately read over a 3.15 stud counter.
    k.roundface("Face",fur,(0,3.961,0),(2.837,2.279,1.919),.572)
    if index==1:
        for s in (-1,1):
            k.disc("Ear","B07A4F",(s*1.071,4.915,0),.831,.837,.62)
            k.disc("Ear",fur,(s*1.071,4.964,-.212),.772,.744,.342)
            k.disc("InnerEar","F0B58B",(s*1.071,5.014,-.352),.483,.476,.188)
            k.ball("Cream",white,(s*.128,3.908,-.954),(.604,.496,.244))
            k.ball("Brow","865031",(s*.57,4.563,-.962),(.231,.079,.055),(0,0,s*10))
        k.ball("Nose",dark,(0,4.012,-1.083),(.232,.141,.1))
        k.part("Smile",dark,(0,3.914,-1.086),(.04,.128,.029))
        for s in (-1,1):
            k.part("Smile",dark,(s*.069,3.868,-1.081),(.156,.04,.024),(0,0,s*16))
        # A cozy honey-striped scarf and diagonal messenger strap.
        k.part("ScarfEnd",trim,(-.404,2.403,-.676),(.33,.794,.157),(0,0,-15))
        k.part("Stripe","F38435",(-.47,2.137,-.76),(.33,.097,.023),(0,0,-15))
        k.part("SatchelStrap","834F38",(.123,1.853,-.632),(.217,2.197,.071),(0,0,44))
        k.roundface("Bag","B3733C",(.641,1.258,-.741),(.871,.67,.381),.124)
        k.part("Buckle",trim,(.645,1.323,-.952),(.161,.172,.042))
        for i in range(3):
            k.part("Fringe","9D5C3A",((i-1)*.196,4.99-.048*(i==1),-.961),(.086,.202,.027),(0,0,-23))
    elif index==2:
        for s in (-1,1):
            k.part("Ear","F5CE9C",(s*.958,5.018,0),(.745,.746,.68),(0,0,s*36))
            k.part("Ear",fur,(s*.958,5.018,-.147),(.721,.72,.505),(0,0,s*36))
            k.part("EarPink","F9998D",(s*.971,5.103,-.394),(.43,.399,.061),(0,0,s*36))
            k.part("Stripe","E29D62",(s*1.285,4.11,-.955),(.275,.109,.036),(0,0,s*15))
            for i in (-1,1):
                k.part("Whisker","835239",(s*1.136,3.881+i*.087,-.987),(.377,.033,.03),(0,0,s*i*13))
            k.ball("Muzzle","FFFFF0",(s*.107,3.941,-.975),(.346,.305,.155))
            k.part("Smile",dark,(s*.072,3.915,-1.057),(.16,.041,.033),(0,0,s*19))
            k.ball("Bow","BC3555",(s*.217,2.791,-.724),(.438,.411,.216),(0,0,s*13))
            k.part("Pinafore","E591A3",(s*.554,2.175,-.603),(.18,1.21,.074),(0,0,-s*9))
            k.disc("Button","FFE5AE",(s*.479,1.862,-.667),.15,.15,.057)
        k.ball("Nose","DE6A6D",(0,4.007,-1.05),(.183,.129,.105))
        k.ball("Bell","FFC042",(0,2.721,-.846),(.335,.327,.257))
        # A tiny strawberry-shaped beret.
        k.ball("Beret","CD3651",(-.13,5.087,-.222),(1.64,.615,1.607),(0,0,9))
        for s in (-1,1):
            k.ball("Leaf","3E8960",(-.158+s*.121,5.416,-.288),(.389,.125,.233),(0,0,s*26))
            k.disc("Seed","FFE49A",(-.18+s*.22,5.121,-.973),.064,.114,.059)
        k.part("Fringe","EDB572",(.161,4.86,-.958),(.15,.441,.028),(0,0,-19))
        k.part("Fringe","EDB572",(-.111,4.924,-.956),(.139,.303,.029),(0,0,-19))
    elif index==3:
        # A bookish frog with round spectacles, a sweater vest and a tie.
        k.ball("Chin","D8EB9D",(0,3.462,-.886),(2.18,.944,.251))
        for s in (-1,1):
            k.disc("Eyebrow",fur,(s*.624,4.776,-.25),1.164,1.264,1.328)
            k.disc("Goggle","264157",(s*.595,eyeY,-.988),1.048,1.048,.137)
            k.disc("Frame","E4AA4E",(s*.595,eyeY,-1.049),.902,.902,.041)
            k.disc("Lens","EFFFE6",(s*.595,eyeY,-1.074),.839,.839,.04)
            k.disc("Nostril","406944",(s*.086,3.984,-.973),.058,.068,.045)
            k.part("Smile",dark,(s*.303,3.809,-1.016),(.236,.056,.044),(0,0,s*18))
            k.part("Collar","D2EDDA",(s*.315,2.462,-.62),(.283,.763,.091),(0,0,-s*46))
            k.part("Pocket","668399",(s*.601,1.575,-.631),(.461,.333,.109))
        k.part("Bridge","264157",(0,4.551,-1.019),(.229,.104,.1))
        k.part("Smile",dark,(0,3.773,-1.019),(.437,.055,.044))
        k.part("Tie","C64429",(0,2.155,-.657),(.221,.786,.091))
        k.part("Knot","E05E3B",(0,2.589,-.692),(.26,.26,.118),(0,0,45))
        k.part("Book","A14636",(.69,1.796,-.768),(.848,1.142,.272),(0,0,11))
        k.part("BookLabel","FFDA88",(.673,1.982,-.917),(.586,.145,.04),(0,0,11))
        k.ball("Hand",fur,(1.04,1.682,-.924),(.53,.496,.457))
    else:
        # Helmet, high visibility jacket and delivery backpack.
        k.roundface("Bib",white,(0,3.86,-.94),(2.34,1.615,.155),.37)
        k.ball("Beak","F38F33",(0,3.859,-1.057),(.58,.171,.325))
        k.ball("Beak","FFBA35",(0,3.952,-1.071),(.623,.251,.394))
        k.roundface("Helmet","D62D20",(0,4.957,.04),(2.965,1.069,2.053),.414)
        k.part("HelmetStripe","FFBB43",(0,5.061,.035),(.352,.871,2.084))
        k.part("Visor","1D2936",(0,4.676,-1.063),(2.736,.129,.466),(-12,0,0))
        k.part("FlipVisor","F36239",(0,4.744,-1.107),(2.692,.072,.49),(-12,0,0))
        k.disc("Badge","FFEFCA",(0,5.083,-1.007),.46,.46,.1)
        k.part("Flash","E54129",(0,5.086,-1.079),(.131,.302,.031),(0,0,-25))
        for s in (-1,1):
            k.part("EarPad","DF3A29",(s*1.379,4.29,0),(.24,.797,1.345))
            k.part("Rim","1C2736",(s*1.384,3.935,0),(.233,.145,1.257))
            k.part("Strap","303847",(s*.657,2.151,-.625),(.195,1.293,.096),(0,0,-s*5))
            k.part("Reflector","FFE996",(s*.657,2.149,-.693),(.133,.367,.051))
        k.part("Pocket","FCB039",(0,1.503,-.705),(1.875,.172,.06))
        k.part("Box","106960",(0,2.124,1.123),(2.398,2.164,1.012))
        k.part("BoxLid","17A796",(0,3.031,1.139),(2.458,.44,1.077))
        k.part("Band",trim,(0,2.505,1.183),(2.425,.16,1.011))

    for s in (-1,1):
        # Glistening eyes and a double touch of blush.
        depth={1:.98,2:.987,3:1.1,4:1.027}[index]
        eyeX=.595 if index==3 else .553
        k.ball("Eye",dark,(s*eyeX,eyeY,-depth),(.218,.302,.107))
        k.ball("Catchlight","FFFFFF",(s*eyeX-.028,eyeY+.06,-depth-.052),(.076,.076,.029))
        k.ball("Blush",cheek,(s*.805,blushY,-(1.022 if index==4 else .976)),(.308,.147,.048))
    return k


def models():
    assets={}
    for nm,fn in (('Bread',bread),('Egg',egg),('Ham',ham),('Bacon',bacon)):
        for state in range(4):
            assets[nm+(str(state) if state else '')]=fn(state)
    for nm,fn in (('Cheese',cheese),('Sauce',sauce),('Cabbage',cabbage),('Pickle',pickles),
                  ('SauceBottle',bottle),('Parcel',parcel),('Spatula',spatula),('Glove',glove)):
        assets[nm]=fn()
    for i in range(1,5):
        assets['Guest'+str(i)]=guest(i)
    return assets
