"""Six independent bakery facades. Origin = doorway, +Z faces the street, Y up."""
from world import Cafe
from math import radians,sin,cos,pi
from pathlib import Path
import json
IV='FFF1CE'; WHITE='FFFDF3'; G='FFC044'; H='FFDE75'; D='753819'; B='48202A'; L='B3DE41'; R='E63829'
P=[('8CD3A3','218963','0D614E','B6E87B','155E50'),('FFBC57','F38118','A34114','FFD17D','954222'),('BE3848','B41C38','701832','FFB05D','761930')]
NAMES=['01-Solo-Sprout','02-Team-Sprout','03-Solo-Spatula','04-Team-Spatula','05-Solo-Flame','06-Team-Flame']
def create(i):
    a=Cafe();a.group='Store'+str(i+1)
    t=i//2;team=i%2
    wall,base,deep,light,door=P[t]
    b,c,o=a.box,a.cyl,a.ball
    def disk(n,x,y,z,d,th,col):c(n,x,y,z,d,th,col,axis='z')
    def pipe(n,x,y,z,w,h,d,col,angle=0):b(n,x,y,z,w,h,d,col,rot=(0,0,angle))
    def gem(x,y,z,s):pipe('Diamond',x,y,z,s,s,.15,H,45)
    def leaf(x,y,z,size,ang,col):
        o('Leaf',x,y,z,size*.48,size,.32*size,col,rot=(0,0,ang))
    def icon(tier,x,y,z,s,ink,under,cross=False):
        def stick(n,u,v,w,h,r,col,dep=0):
            pipe(n,x+u*s,y+v*s,z+dep*s,w*s,h*s,.097*s,col,r)
        if tier==0:
            stick('Stem',0,-.27,.1,.4,0,ink)
            for k in (-1,1):
                leaf(x+k*.218*s,y+.061*s,z+.012*s,.63*s,-k*49,ink)
        elif tier==1:
            for k in ((-1,1) if cross else (1,)):
                def spat(u,v,w,h,col,d):
                    ang=radians(-k*42)
                    stick('Spatula',u*cos(ang)-v*sin(ang),v*cos(ang)+u*sin(ang),w,h,-k*42,col,d+k*.018)
                spat(0,-.206,.116,.8,ink,0)
                spat(0,.356,.49,.511,ink,.022)
                for m in (-1,0,1):spat(m*.129,.37,.06,.337,under,.045)
        else:
            for layer,col in enumerate((ink,'FFDF4E' if ink!='FFDF4E' else 'FFF3AD')):
                q=1-.45*layer
                yy=y+(-.16-.11*layer)*s
                disk('Flame',x,yy,z+layer*.092*s,.767*q*s,.12*s,col)
                for k in (-1,0,1):
                    stick('FlameTip',k*.293*q,(yy-y)/s+(.226 if k else .419)*q,(.19 if k else .34)*q,(.45 if k else .64)*q,-k*26 or 19,col,.092*layer+.009*(k+2))
    def chef(x,y,z,s,angle):
        # Relative coordinates allow the two sous-chefs to lean towards the medal.
        u,v=cos(radians(angle)),sin(radians(angle))
        def at(p,q,h):return x+s*(p*u-q*v),y+s*(q*u+p*v),z+s*h
        def box(n,p,q,h,w,l,d,col,r=0):pipe(n,*at(p,q,h),w*s,l*s,d*s,col,r+angle)
        def disc(n,p,q,h,w,d,col):disk(n,*at(p,q,h),w*s,d*s,col)
        def bead(n,p,q,h,w,l,d,col,ang=0):o(n,*at(p,q,h),w*s,l*s,d*s,col,rot=(0,0,angle+ang))
        for j,(col,of) in enumerate([(D,0),('EE9234',.082),('FFE4A0',.19)]):
            # Crown of loaf is wider than its heel.
            h=j*.112
            box('Bread',0,-.11,h,1.70-of*2,1.57-of*2,.254,col)
            for k in (-1,1):disc('Crust',k*(.54-of*.48),.424,h+.019,.992-of*1.11,.24,col)
            box('LoafTop',0,.603-of*.65,h+.021,1.084-of,.62-of*.64,.253,col)
        for k in (-1,1):
            disc('Eye',k*.346,.032,.387,.156,.095,B)
            bead('Blush',k*.47,-.185,.373,.247,.132,.09,'FF8C62')
            box('Smile',k*.088,-.174,.383,.14,.06,.08,B,k*39)
            bead('Bow',k*.242,-.89,.38,.478,.363,.318,'E1281E',-k*22)
        box('Smile',0,-.219,.387,.117,.062,.08,B)
        bead('Knot',0,-.89,.459,.244,.263,.307,'FF5133')
        box('ToqueBand',0,.904,.26,1.075,.257,.37,WHITE)
        for k in (-1,1,0):bead('Toque',k*.429,1.243 if k else 1.358,.16 if k else .217,.738,.7 if k else .823,.63,WHITE)
    def wings(x,y,z,span,gold):
        for k in (-1,1):
            for j in range(3):
                r=span+j*.605
                leaf(x+k*r,y+.11*j,z+.04*j,1.79-j*.18,-k*(25+j*12),[('E89524','5DAB25'),('FFC342','8ECA24'),('FFE17F',L)][j][not gold])
                leaf(x+k*(r+.36),y-.56+.19*j,z+.14+j*.04,1.37-j*.128,-k*70,H if gold else L)
    def medal(y,d):
        for j,(delta,col) in enumerate([(0,deep),(.25,G if t else '9BC92D'),(.57,base if t else '107057')]):
            disk('Medal',0,y,.95+.20*j,d-delta,.42,col)
    def fire(y,s):
        for j,col in enumerate(('A31B20','F54419','FF9320','FFDA42')):
            w=s*(1-j*.17);v=y-j*.193;z=1+j*.157
            disk('FireCrown',0,v,z,4.55*w,.24,col)
            for k in (-1,1):
                leaf(2.34*k*w,v-.04*w,z,3.43*w,-k*41,col)
                pipe('FireCrown',1.85*k*w,v+1.181*w,z+.019,1.04*w,1.907*w,.23,col,-k*26)
            disk('FireCrown',-.04*w,v+1.31*w,z+.026,2.742*w,.232,col)
            pipe('FireCrown',.19*w,v+2.253*w,z+.03,1.462*w,1.964*w,.225,col,39)
            pipe('FireCrown',-.152*w,v+2.982*w,z+.034,.608*w,.776*w,.221,col,39)
    # Main building, with a recessed walk-in arcade.
    e=3.22 if team else 2.35
    top=13.84 if t!=2 else 13.54
    trim=IV if t!=2 else 'FFCB77'
    b('Rear',0,top/2,-6.93,14.48,top,5.58,deep,collide=True)
    b('UpperFloor',0,(top+7.5)/2,-2.157,14.49,top-7.5,4.32,wall,collide=True)
    b('Coping',0,top,-4.62,14.81,.416,10.32,base)
    b('Gilt',0,top-.317,-.04,14.62,.2,.8,trim)
    b('Cornice',0,9.363,-.01,14.816,.426,1.21,trim)
    b('ShadowLine',0,9.081,.15,14.7,.17,.64,deep)
    b('BackDoor',0,3.51,-3.996,2*e,7.01,.217,door if team else '693723',collide=True)
    b('Threshold',0,.014,-1.925,2*e,.1,4.02,'F4BB67')
    if not team:
        b('LobbyDoor',0,2.868,-3.838,3.927,5.67,.127,'995128')
        b('DoorFrame',0,2.796,-3.738,3.504,5.307,.112,'783B26')
        b('DoorHandle',-1.49,2.81,-3.562,.158,1.02,.252,G)
    if team:
        for k in (-1,1):
            b('DoorInset',k*e*.5,3.17,-3.832,e-.4,5.7,.116,deep)
            b('DoorPanel',k*e*.5,3.14,-3.742,e-.61,5.49,.09,base)
            b('Handle',k*.43,3.02,-3.585,.23,1.55,.239,G)
        b('Join',0,3.41,-3.736,.117,6.9,.21,G)
    else:
        for k in (-1,1):b('InnerTrim',k*2.19,3,-3.56,.21,6,.32,'BE6930')
        c('Pendant',0,6.1,-1.72,.091,1.83,D)
        c('Shade',0,5.68,-1.72,1.65,.24,G)
        c('WarmBulb',0,5.51,-1.72,1.36,.13,'FFF1AC','Neon')
    spring=7.015-e
    for k in (-1,1):
        b('ShopWing',k*(7.247+e)/2,3.813,-2.21,7.247-e,7.626,4.42,wall,collide=True)
        b('Pier',k*6.94,4.02,.089,.46,8.04,.46,base)
        b('Foot',k*6.94,.51,.104,.6,1.01,.62,deep)
        b('Jamb',k*(e+.165),spring/2,.112,.39,spring,.54,trim)
        b('DoorReveal',k*(e+.015),spring/2,-.263,.185,spring,.51,deep)
        x=k*((e+7.15)/2)
        w=6.38-e
        b('Wainscot',x,1.353,.19,w,2.643,.42,base)
        b('Recess',x,1.31,.417,w-.41,1.91,.081,deep)
        b('Moulding',x,1.31,.47,w-.59,1.724,.075,base)
        if t!=2:
            for j,col in enumerate((deep,'446569')):
                wid=w-.36-j*.322
                b('ShopGlass',x,4.037,.156+j*.14,wid,2.618,.16,col)
                disk('Fanlight',x,5.339,.162+j*.144,wid,.162,col)
            b('SkyGlass',x,4.79,.431,w-.73,1.07,.066,'6C9190')
            b('Muntin',x,4.617,.488,.11,3.87 if not team else 3.42,.13,deep)
            b('Muntin',x,5.272,.489,w-.27,.128,.136,deep)
            b('Sill',x,2.775,.51,w+.052,.411,1.05,IV)
            for j in (-1,1):
                q=x+j*w*.202
                c('Pot',q,3.296,.65,.712,.638,'B26536' if not t else 'FBD277')
                c('Rim',q,3.612,.65,.795,.143,'ED9B48' if not t else IV)
                if t==0:
                    for r in (-1,0,1):leaf(q+r*.22,3.878+.13*(r==0),.657,.735,-r*32,L if j==r else '68B640')
                else:c('JarLid',q,3.738,.65,.691,.127,G)
        else:
            b('Panel',x,4.82,.117,w,4.181,.342,deep)
            b('Rail',x,2.753,.313,w,.263,.6,'EF5353')
            if not team:
                b('Pennant',x,5.74,.405,2.18,3.31,.131,'962034')
                for r in (-1,1):pipe('PennantFringe',x+r*.537,4.063,.521,1.304,.196,.187,H,r*31)
                icon(2,x,5.426,.61,1.258,'FF8121',base)
        if t==2 or (team and t==1):
            q=k*(5.112 if team else 6.756)
            b('Bracket',q,6.292,.667,.192,.225,1.76,B)
            for v,dia,h,col in [(6.065,.271,.424,B),(5.803,1.03,.18,D),(5.273,.813,.92,'FFCB54'),(4.746,.927,.194,D),(4.532,.327,.246,G)]:
                c('Lantern',q,v,1.49,dia,h,col,'Neon' if col=='FFCB54' else 'SmoothPlastic')
            for r in (-1,1):b('LampFrame',q+r*.384,5.268,1.572,.089,1,.168,D)
    # A reveal behind the stepped arch blocks sight of the ceiling above the door.
    b('Soffit',0,7.53,-1.84,2*e+.5,.82,4.09,wall)
    for j in range(17):
        ang=(j-8)*pi/17
        q,v=sin(ang),cos(ang)
        pipe('Arch',q*(e+.15),spring+v*(e+.15),.11,(e+.37)*.191,.39,.537,trim,-ang*180/pi)
        pipe('Reveal',q*(e+.047),spring+v*(e+.047),-.286,(e+.23)*.193,.197,.52,deep,-ang*180/pi)
        if abs(j)>=3:
            h=e*(1-v)+.35
            b('Spandrel',e*q,spring+v*e+h/2,-.118,e*v*.223+.11,h,.29,wall)
    for j in range(11):
        x=(j-5)*1.318
        col=base if j%2==0 else IV
        b('Awning',x,8.582,1.311,1.317,.215,3.01,col,rot=(21,0,0))
        b('Valance',x,7.851,2.681,1.316,.513,.196,col)
        disk('Scallop',x,7.601,2.679,1.313,.181,col)
    # Window boxes on the upper storey, or a sculpted lintel with gilt inlays.
    if t==0 and not team:
        for k in (-1,1):
            x=k*4.736
            b('AtticFrame',x,11.629,.177,2.82,3.43,.39,IV)
            b('Attic',x,11.615,.411,2.421,3.022,.11,'4C747B')
            b('AtticSky',x,12.38,.477,2.405,1.45,.082,'81A6AE')
            b('Rail',x,11.58,.545,2.49,.12,.11,IV)
            b('WindowBox',x,10.119,.788,2.66,.62,.85,'BF703B')
            for j in (-1,0,1):o('Herbs',x+j*.631,10.565,.78,.887,.837,.817,L if j else '60B730')
    else:
        b('Frieze',0,11.67,.084,13.381,3.789,.29,deep)
        b('Fascia',0,11.67,.292,12.946,3.328,.185,door)
        for k in (-1,1):
            for j in range(2):gem(k*(4.46+j*1.11),11.571+.193*j,.62,.488+j*.12)
        if t==2:
            b('Tiara',0,13.815,.026,9.205,.95,.81,deep)
            b('TiaraRim',0,14.282,.055,9.28,.233,.909,base)
    b('CrestAnchor',0,11.383,.804,2.425,1.995,1.549,deep)
    if team:
        for k in (-1,1):disk('CameoSupport',k*3.37,11.59,.879,2.88,1.29,deep)
    if t==0:
        medal(11.632,3.385 if team else 5.128)
        if team:icon(0,0,11.62,1.79,1.987,L,deep)
        wings(0,11.022,1.174,4.77 if team else 2.224,False)
    if t==1:
        medal(11.632,3.714 if team else 5.252)
        if team: icon(1,0,11.622,1.812,1.963,WHITE,base,True)
        for k in (-1,1) if team else (1,):
            icon(1,k*(5.498 if team else 2.538),11.896,2.318,2.432,WHITE,deep)
    if t==2:
        fire(11.937,1.027 if team else 1.167)
        if team:wings(0,11.216,1.295,4.71,True)
    if team:
        if t!=2:
            for k in (-1,0,1):pipe('Ray',k*.882,14.089+.13*(k==0),1.039,.28,.864,.26,G,-k*26)
        for k in (-1,1):
            disk('Cameo',3.37*k,11.769,1.252,3.735,1.048,deep)
            chef(k*3.37,11.468,1.916,1.383 if t!=2 else 1.24,-k*14)
        if t==2:chef(0,11.642,1.944,1.56,0)
    else:chef(-.23 if t==1 else 0,11.351,1.821,1.851,0)
    # Hanging sides, seen above the awning and from close by.
    for k in (-1,1) if team else (1,):
        x=k*6.193
        b('IronArm',x,9.46,1.912,.143,.155,3.836,D)
        c('Rod',x,9.46,3.69,.155,2.136,G,axis='x')
        for r in (-1,1):o('Knob',x+r*1.06,9.46,3.69,.307,.307,.307,G)
        c('Hanger',x,9.091,3.69,.13,.802,D)
        if team or t==2:
            for j,col in enumerate((G,base)):
                b('Banner',x,7.569,3.677+j*.079,1.882-j*.27,2.491-j*.227,.111,col)
                for r in (-1,1):pipe('Fringe',x+r*.44,6.364,3.712,1.118,.16,.172,G,r*29)
        else:
            disk('PendantSign',x,7.66,3.681,2.203,.198,G)
            disk('Enamel',x,7.66,3.821,1.928,.146,deep if not t else base)
        icon(t,x,7.646,3.993,1.331 if t!=2 else 1.19,[L,IV,'FF8013'][t],base)
    for j,col in enumerate((G if t else deep,base)):
        b('Welcome',0,.065+j*.049,2.399,e*2+.486-.36*j,.062,4.814-.377*j,col)
    # Rotate the same emblem from the fascia onto the carpet.
    start=len(a.parts);icon(t,0,0,0,2.17,H if t!=1 else IV,base)
    for part in a.parts[start:]:
        u,v,h=part['pos'];part['pos']=[u,round(.173+h*.24,5),round(3.009-v,5)]
        if part.get('shape')=='Cylinder':
            part['rot']=[0,0,90];part['size'][0]=round(part['size'][0]*.24,5)
        else:
            part['rot']=[-90,0,part.get('rot',[0]*3)[2]];part['size'][2]=round(part['size'][2]*.24,5)
    def bush(x,z):
        c('Planter',x,.66,z,1.584,1.309,'A45229')
        c('Lip',x,1.231,z,1.724,.249,'CD7438')
        for j in (-1,1,0):
            o('Topiary',x+j*.381,1.885+.324*(j==0),z+.213*(j==0),1.242,1.465,1.378,'71B834' if j else '98D531')
    def stool(x,z):
        for y,d,h,col in [(.148,1,.233,D),(.773,.295,1.211,G),(1.352,1.663,.302,'ED8F19' if not t else 'CD5330'),(1.538,1.68,.174,'FFD15C' if t<2 else 'FF7353')]:
            c('Stool',x,y,z,d,h,col)
    def crate(x,z):
        b('Bin',x,.659,z,2.59,1.289,1.87,'99522D')
        for j in range(3):b('Slat',x,.267+j*.43,z,2.619,.381,1.913,'D5873B')
        for k in (-1,1):b('Cleat',x+k*1.177,.752,z+.992,.218,1.504,.173,'EBA552')
        for j in (-1,0,1):
            q=x+j*.674
            if t==2:
                o('Pepper',q,1.68,z,.687,1.437,.734,R,rot=(0,0,j*29))
                leaf(q-j*.31,2.306,z,.519,j*29,'6B9D27')
            else:
                o('Bun',q,1.46,z,.799,.877,1.268,'FFB547',rot=(0,0,j*17))
                pipe('Score',q,1.832,z+.188,.404,.117,.21,IV,j*17)
    def table(x,z,large):
        w=3.46 if large else 2.43
        for y,d,h,col in [(.162,1.6,.216,D),(1.065,.5,1.8,'C5833E'),(1.979,w,.336,base),(2.18,w+.04,.124,light)]:
            c('Table',x,y,z,d,h,col)
        c('Plate',x,2.32,z,2.217,.149,IV)
        if x<0 or not team:
            col=G if t==2 else 'C1D4DB'
            o('Cloche',x,2.387,z,2.016,1.811,2.016,col,'Metal')
            c('ClocheTrim',x,2.464,z,2.088,.112,light)
            o('ClocheKnob',x,3.334,z,.307,.307,.307,G)
        else:
            for j in (-1,0,1):
                o('Pepper',x+j*.502,2.651,z,.577,.855,.526,R,rot=(0,0,-j*33))
                leaf(x+j*.718,3.016,z,.31,-j*32,'71AD36')
    if t==0:
        for k in (-1,1):bush(k*6.118,1.764)
        x=-5.41
        for k in (-1,1):b('Easel',x+k*1.121,1.34,3.532,.183,2.786,.242,'CF7A35',rot=(-13,0,0))
        b('EaselRim',x,1.561,3.786,2.46,2.38,.265,'F2AD48')
        b('Slate',x,1.561,3.958,2.132,2.039,.178,'253F40')
        icon(0,x,1.58,4.136,1.569,IV,deep)
        stool(4.423,2.776)
        if team:stool(6.305,3.758)
    elif t==1:
        if team:
            table(-5.18,1.927,True)
            for r in (-1,1):stool(-5.25+r*.994,4.12)
            crate(5.196,2.451)
        else:
            crate(-4.526,2.394);bush(-6.349,1.316);stool(4.7,2.521)
    else:
        if team:
            for k in (-1,1):
                table(5.217*k,1.855,True)
                for r in (-1,1):stool(5.193*k+r*.972,4.006)
                x=k*3.577
                for j in range(2):
                    z=2.673+j*2.59
                    c('PostFoot',x,.14,z,.776,.235,G)
                    c('Post',x,1.09,z,.206,1.989,D)
                    o('Finial',x,2.1,z,.534,.534,.534,G)
                    b('Velvet',x,1.587,3.326+j*1.292,.143,.158,1.39,R,rot=(22-44*j,0,0))
        else:
            crate(-4.877,2.398);table(4.863,2.331,False)
    return a.parts
def bake():
    target=Path(__file__).resolve().parents[1]/'assets'
    target.mkdir(exist_ok=True)
    for i,name in enumerate(NAMES):
        parts=create(i)
        print(name,len(parts))
        (target/(name+'.json')).write_text(json.dumps(parts,separators=(',',':'))+'\n')
if __name__=='__main__':bake()
