"""Toast Rush plaza. Positions are in local studs relative to the cafe doors."""
from pathlib import Path
import json
from boutiques import NAMES
from world import Cafe, INK, MILK, CREAM, GOLD, TEAL, DEEP, WHITE, RED, BONE, WALNUT, NE, BIRCH
from math import pi,sin,cos,atan2,degrees,hypot
Z=-212
NAVY='202040'
BRASS='FFAF31'
BULB='FFF5B6'
def sign(a,n,x,y,z,w,h,color,text,face=1):
    a.box(n,x,y,z,w,h,.18,color)
    a.parts[-1].update(label=text,front=face<0)
def chef(a,x,y,z,s,face=1):
    k=len(a.parts)
    a.toast(x,y,z,s)
    for part in a.parts[k:]:
        if part["name"]=="Eye":part["pos"][2]+=s*.02
        if part["name"]=="Crown":part["pos"][2]+=s*(.004 if abs(part["pos"][0]-x)<.05 else .0005)
    a.box('ChefBand',x,y+.91*s,z+.11*s,s*1.17,s*.43,.16*s,WHITE)
    for i in (-1,0,1):
        a.ball('ChefPuff',x+.47*i*s,y+(1.25-.13*abs(i))*s,z+.1*s,.84*s,.76*s,.39*s,WHITE)
        a.box('Pleat',x+i*.29*s,y+.905*s,z+.195*s,.053*s,.21*s,.04*s,'D5E9ED')
    for i in (-1,1):
        a.box('BowTie',x+.21*i*s,y-.82*s,z+.16*s,.37*s,.33*s,.12*s,RED,rot=(0,0,30*i))
    a.ball('Knot',x,y-.82*s,z+.23*s,.24*s,.24*s,.2*s,BRASS)
    if face<0:
        for p in a.parts[k:]:p['pos'][2]=2*z-p['pos'][2]
def bar(a,n,x,y,u,v,z,th,col,m='SmoothPlastic'):
    a.box(n,(x+u)/2,(y+v)/2,z,hypot(x-u,y-v)+.05,th,th,col,m,rot=(0,0,degrees(atan2(v-y,u-x))))
def board(a,x,z,face,group,title,tint):
    a.group=group
    b=a.box
    wood='8D4A2D'
    for i in (-1,1):
        b('Post',x+i*7.75,7.6,z,1.05,15.2,1.1,wood,'Wood',collide=True)
        b('Foot',x+i*7.75,1,z,1.58,2,1.68,WALNUT)
        b('Brass',x+i*7.75,2,z,1.62,.26,1.71,BRASS)
        for j in range(4):
            a.cyl('Rivet',x+i*7.75,3.3+j*3,z+face*.61,.37,.17,BRASS,axis='z')
    b('Frame',x,8,z,15.2,13.22,.89,WALNUT,'Wood',collide=True)
    b('Border',x,7.68,z+face*.51,14.35,12.12,.22,BRASS)
    b('Paper',x,7.68,z+face*.68,13.97,11.76,.16,'FFF0C6')
    for j in range(10):
        b('Rule',x,2.10+j*1.025,z+face*.77,13.45,.028,.015,'E6C384')
        a.cyl('Seal',x-face*6.09,11.82-j*1.025,z+face*.775,.69,.045,('FDB11B','A7BDD4','CB744B')[j] if j<3 else 'EFD5A3',axis='z')
    b('Roof',x,15.2,z,17.97,1.41,3.48,wood,'Wood')
    b('Copper',x,15.94,z,18.36,.32,3.76,tint)
    sign(a,'Title',x,14.95,z+face*1.85,15.5,2.26,tint,title+'   TOP 10',face)
    for i in (-1,1):
        a.ball('Lantern',x+i*8.23,14.95,z+face*1.85,.79,.79,.79,BULB,NE)
    a.cyl('Medal',x,17.55,z,4.4,.71,BRASS,axis='z')
    chef(a,x,17.24,z+face*.5,1.36,face)
def trophy(a,x,y,z,s):
    for h,w,t,col in ((.22,3.1,.44,NAVY),(.55,2.68,.25,BRASS),(.98,.75,.83,'FFCF35'),(1.49,1.85,.42,BRASS),(1.91,2.63,.48,'FFCF35'),(2.66,3.16,1.1,'FFBE19'),(3.27,3.36,.24,'FFED83')):
        a.cyl('Cup',x,y+h*s,z,w*s,t*s,col,'Metal')
    for d in (-1,1):
        for i in range(7):
            t=pi*i/7
            bar(a,'Handle',x+d*(1.42+.98*sin(t))*s,y+(2.4+.73*cos(t))*s,x+d*(1.42+.98*sin(t+pi/7))*s,y+(2.4+.73*cos(t+pi/7))*s,z,.24*s,BRASS,'Metal')
    a.box('Gem',x,y+2.6*s,z-1.6*s,.74*s,.74*s,.11*s,BULB,NE,rot=(0,0,45))
def studio(a):
    b,c=a.box,a.cyl
    a.group='Studio'
    b('Soundstage',0,13,89,80,26,12,NAVY,collide=True)
    b('Cornice',0,26,89,81,.8,13,'39375B')
    for i in range(31):
        b('Rib',(i-15)*2.6,13,82.9,.5,25,.65,'313054')
    for d in (-1,1):
        tint,edge,halo=('F13D57','8F174A','FF8279') if d>0 else ('1870E3','222D83','70EEFF')
        x=12*d
        a.group='Battle'+str(1 if d>0 else 2)
        b('Sweep',d*26,12.7,82.56,23,24,.7,edge)
        for y in (2,3.4,4.8,20.6,22,23.4):
            b('Flash',d*28,y,81.93,18,.44,.47,halo,NE)
        for pos in (21.7,37.8):
            for j in (-1,1):
                b('Tower',d*pos+j*1.24,14.4,80.38,.43,28.8,.5,'66647A','Metal')
            for j in range(9):
                bar(a,'Truss',d*pos+1.24*(-1)**j,j*3.2,d*pos-1.24*(-1)**j,(j+1)*3.2,80.38,.23,'9999A6','Metal')
            for i in (-1,1):
                b('Rail',d*pos+i*1.68,14.4,80,.17,28.8,.24,halo,NE)
            c('Light',d*pos,29.26,80.3,3.23,2.3,INK)
            c('Spot',d*pos,30.5,80.3,2.78,.28,halo,NE)
            # Slim luminous bars read as spotlights even on low graphics settings.
            for i in (-1,1):
                bar(a,'Shaft',d*pos+i*.72,30.56,d*pos+3.6*i-d*8,48,80,.22,halo,NE)
                a.parts[-1]['transparency']=.63
        wx=29.75*d
        b('Jumbotron',wx,12.6,80.64,13.75,16.21,1.21,BRASS)
        b('LED',wx,12.6,79.96,13.17,15.6,.39,NAVY)
        b('Screen',wx,12.6,79.69,12.55,14.89,.23,tint)
        for j in range(7):
            b('Scan',wx,6.17+j*2,79.5,12.47,.14,.12,edge)
        chef(a,wx,13.98,79,3.13,-1)
        sign(a,'Billboard',wx,8.31,79.14,12.27,4.16,edge,'1 VS 1' if d>0 else '2 VS 2',-1)
        b('Portal',x,6.71,82.57,15.63,13.42,1.12,edge,collide=True)
        b('Lightbox',x,5.08,81.91,12.35,10.16,.43,halo,NE)
        b('Glass',x,4.82,81.57,11.47,9.64,.29,'2F244C')
        for j in (-1,1):
            b('Glaze',x+2.8*j,4.64,81.33,5.34,9.28,.19,tint)
            b('Pane',x+2.8*j,5.35,81.16,4.84,7.32,.14,edge)
            b('Handle',x+j*.67,3.36,80.97,.28,2.28,.4,BRASS)
            b('Post',x+j*7,5.3,81.15,1.22,10.6,1.17,BRASS,collide=True)
        sign(a,'Title',x,11.89,81.23,14.8,3.23,tint,'1 vs 1  ·  배틀' if d>0 else '2 vs 2  ·  배틀',-1)
        sign(a,'Capacity',x,6,80.98,7.52,1.93,NAVY,'2인 대전' if d>0 else '4인 대전',-1)
        b('Carpet',x,.063,69,10.8,.11,26,'C22142')
        for j in (-1,1):
            b('CarpetEdge',x+j*5.22,.134,69,.28,.06,26,BRASS)
            for i in range(5):
                u,v=x+j*5.85,56+i*5.5
                c('Foot',u,.19,v,1.09,.38,BRASS)
                c('Post',u,1.51,v,.24,2.84,BRASS)
                a.ball('Finial',u,3,v,.61,.61,.61,'FFDF71','Metal')
                if i<4:
                    for r in (-1,1):
                        b('Rope',u,2.32,v+2.75+r*1.375,.19,.22,2.89,'B52642',rot=(-14*r,0,0))
            for i in range(3):
                b('Chevron',x+j*.58,.16,58+i*1.46,.35,.055,1.85,CREAM,rot=(0,-48*j,0))
        # TV camera on a tripod
        u=d*18.6
        for j in (-1,1):
            b('Tripod',u+j*.71,2.33,68,.24,4.92,.28,INK,rot=(0,0,17*j))
            c('Reel',u+j*.81,6.54,68,1.62,1.53,'353248',axis='z')
        b('Body',u,5.37,68,3,1.94,2.52,INK)
        c('Lens',u,5.39,66.56,1.53,.83,INK,axis='z')
        c('Iris',u,5.39,66.09,.98,.24,'95DDFF',axis='z')
        sign(a,'OnAir',u,7.88,67.7,4,1.13,'D71A3D','ON AIR',-1)
    a.group='Studio'
    c('Dome',0,17.1,83.5,41,1.4,'30254C',axis='z')
    for radius,col,w in ((20.1,BRASS,1.38),(19.45,RED,.42),(17.64,BRASS,.4)):
        for j in range(24):
            t=j*pi/24
            bar(a,'Arch',radius*cos(t),17.1+radius*sin(t),radius*cos(t+pi/24),17.1+radius*sin(t+pi/24),80,w,col)
    for j in range(29):
        t=j*pi/28
        a.ball('Star',18.53*cos(t),17.1+18.53*sin(t),79.5,.75,.75,.75,BULB,NE)
    for d in (-1,1):
        for j in range(5):
            a.ball('Laurel',d*(7.7+j*1.23),23.1+j*1.47,79,1.22,2.84,.65,BRASS,rot=(0,0,-d*(83-j*10)))
    chef(a,0,27.5,79.5,5.56,-1)
    b('Marquee',0,17.71,79,41.2,8.25,2.93,BRASS)
    b('MarqueeTrim',0,17.71,77.38,40.5,7.57,.48,'831E40')
    sign(a,'StudioLogo',0,17.7,77,39.5,6.67,NAVY,'BATTLE STUDIO',-1)
    for d in (-1,1):
        for i in range(27):
            a.ball('Fairlight',(i-13)*1.5,17.71+d*3.67,76.89,.43,.43,.44,BULB,NE)
    sign(a,'Subtitle',0,11,80.9,8,2.38,'BF2640','LIVE',-1)
    for y,dia,col in ((.35,10,NAVY),(1.05,9,BRASS),(1.75,8,NAVY),(2.45,7,BRASS)):
        c('Dais',0,y,74,dia,.7,col,collide=True)
    trophy(a,0,2.8,74,1.7)
def street():
    a=Cafe()
    b,c=a.box,a.cyl
    a.group="MarketLane"
    b('Ground',0,-.65,40,154,1.2,100,'D8BD9A',collide=True)
    for row in range(15):
        for col in range(16):
            b('Paving',-75+col*10,-.052,3+row*6,9.94,.10,5.94,a.r.choice(['E4CAAC','F4DEC2','ECD4B5','EED8BD']))
    for z in (9,18,60,79):
        b('BrickBorder',0,.007,z,151,.028,.68,'BF8066')
        b('TileBorder',0,.009,z-.62,151,.035,.25,'FFF3CE')
    b('Promenade',0,.02,40,152,.06,17,'797B8E')
    for side in (-1,1):
        b('Curb',0,.08,40+side*8.57,152,.16,.63,'FFFBDF')
        for x in range(5,76,10):b('Line',x*side,.07,40,4.3,.04,.32,'FFF8CB')
        for x in (31,60):
            for i in range(8):
                b('Crosswalk',x*side,.086,33+i*2,7.9,.05,1.11,MILK)
        b('Wall',side*76,4,40,1,26,105,BONE,collide=True)
        for z in (1,36,48,62,80):
            a.tree(74*side,z,1 if z<40 else 1.42)
        for z in (24,56):
            for x in ((54,70) if z==24 else (28,52,69)):
                a.tree(x*side,z,.54 if z==24 else .92)
                a.lamppost((x+3)*side,z)
            for x in (40,55):
                for d in (-2,2):
                    b('Leg',x*side+d,.76,z+4,.45,1.45,1.8,INK,collide=True)
                for dz in (-.72,0,.72):
                    b('Bench',x*side,1.52,z+4+dz,6.08,.24,.62,BIRCH,collide=True)
                for h in (2.15,2.96):
                    b('Backrest',x*side,h,z+4+side,6.08,.7,.22,'BA6142')
        for x in (6.15,54.55):
            a.tree(x*side,2.01,.45 if x<7 else .51)
        for x in (43,67):
            a.tree(x*side,79,1.54)
        for j in range(6):
            x=side*(6.5+j*13)
            for z in (-21,105):
                h=a.r.randint(14,29)
                if z<0: h=12+.25*(h-14)
                b('Skyline',x,h/2,z,12.8,h,15,('A4CED9','DEB391','ACC8D7')[j%3])
                b('Parapet',x,h,z,13,.52,16,CREAM)
                for jx in (-4,0,4):
                    for jy in (3,8,13):
                        b('Glass',x+jx,h-jy,z,2.3,3,15.3,'7FADBB')
        b('RearFence',side*58,3,84,35,8,1,CREAM,collide=True)
        for j in range(5):
            x,z=side*(17+j*17),-52 if j%2 else 127
            for r in (-1,0,1):
                a.ball("Cloud",x+r*6,34+4*j-2*abs(r),z,16,8-3*abs(r),9,"F4FCFF")
        for x,z in ((13,24),(23.5,12),(39,54),(46,55),(39,25),(63,15)):
            b('Windowbox',side*x,.68,z,7.4,1.35,2.3,'BE7046','Wood',collide=True)
            b('Rim',side*x,1.35,z,7.8,.3,2.6,'F2CE99')
            for i in range(6):
                u=side*x-3+i*1.2
                a.ball('Shrub',u,1.79,z,1.96,1.5,2.17,('57A553','82B83B')[i%2])
                a.ball('Blossom',u,2.4,z+.39,.7,.68,.68,(RED,'FFBC44',MILK)[i%3])
    b('FrontFence',0,3,-6,152,8,1,CREAM,collide=True)
    a.group='ClockTower'
    b('Clockhouse',0,12,-6,15.8,24,9,'D88354',collide=True)
    for sx in (-1,1):
        b('Pier',sx*7.33,12,-1.44,1,24,1.1,CREAM,collide=True)
        for k in range(4):
            b('Band',sx*7.33,k*5.4+2,-1.25,1.38,.51,1.28,'B4623B')
    for i,(width,col) in enumerate(((17,WALNUT),(15,TEAL),(11,DEEP),(7,TEAL),(4,DEEP))):
        b('Pagoda',0,24+i,-6,width,1.2,10-i*1.68,col)
    c('Pole',0,29.4,-6,.33,3,BRASS)
    a.ball('Finial',0,31,-6,1.28,1.28,1.28,BRASS)
    for i,(dia,col) in enumerate(((10.8,WALNUT),(10.24,BRASS),(9.2,CREAM))):
        c('Dial',0,18,-1+i*.31,dia,.42,col,axis='z')
    for i in range(12):
        t=pi*i/6
        b('Tick',3.91*sin(t),18+3.91*cos(t),-.08,.22,.84,.16,WALNUT,rot=(0,0,-i*30))
    bar(a,'Hour',0,18,-1.84,19.15,.17,.4,INK)
    bar(a,'Minute',0,18,2.31,20.37,.17,.25,INK)
    c('Pivot',0,18,.33,.96,.34,RED,axis='z')
    b('Frame',0,10,-.73,15.38,4.24,.78,BRASS)
    sign(a,'Brand',0,10,-.1,14.93,3.78,'AC3933','TOAST RUSH')
    a.group='CroissantSquare'
    for dia,h,y,col in ((16,.51,.24,'B56540'),(15.4,.6,.69,'FFF1D2'),(14.3,.15,1,'2BC8DC'),(6,1.6,1.6,TEAL),(6.4,.36,2.52,BRASS),(5.5,.32,2.8,CREAM)):
        c('Fountain',0,y,21,dia,h,col,collide=True)
    chef(a,0,5.3,21,2.68)
    chef(a,0,5.3,20,2.68,-1)
    for j in range(12):
        t=2*pi*j/12
        for k in range(4):
            a.ball('Splash',(4+.73*k)*cos(t),1.32+.96*sin(pi*k/3),21+(4+.73*k)*sin(t),.37,.59,.37,'88F4FF')
    board(a,-63,7,1,'BoardSolo','싱글','106557')
    board(a,63,7,1,'BoardTeam','협동','BF3F45')
    board(a,-54,74,-1,'BoardBattle','배틀',NAVY)
    a.group='FutureLot'
    b('Foundation',54,.067,74,19,.16,14,'C7A47D')
    for i in range(6):
        b('Hoarding',46.5+i*3,2.3,69,2.95,4.6,.4,BIRCH)
    sign(a,'Notice',54,2.3,68.63,11,2.27,TEAL,'준비 중',-1)
    studio(a)
    # An isolated stage for the client-side victory shot, outside the walkable square.
    a.group='Champions'
    b('Stage',0,-.38,164,65,.76,42,NAVY)
    b('Studio',0,9,170,53,26,1,'171631')
    for side in (-1,1):
        for i in range(7):
            b('Rays',side*(5+3.16*i),9,169,.53,26,.33,('36BFFB' if side<0 else 'F94868'),NE,rot=(0,0,-side*29))
        for i in range(3):
            c('Spots',side*(8+2.7*i),5,168,1.36,.31,BULB,NE,axis='z')
    b('Trim',0,11,167,25,4,.4,BRASS)
    sign(a,'Champions',0,11,166.61,24.4,3.5,NAVY,'C H A M P I O N S',-1)
    for h,dia,col in ((.3,16,BRASS),(.93,15,NAVY),(1.55,14,BRASS),(2.15,13,'A92B45')):
        c('Platform',0,h,161,dia,.64,col)
    trophy(a,0,1.6,155.6,.85)
    for i in range(17):
        t=pi*i/16
        a.ball('Pearl',7.4*cos(t),.91,161-7.4*sin(t),.31,.31,.31,BULB,NE)
    # Use the same local-space files as the independently exported GLBs.
    for i,name in enumerate(NAMES):
        dx=(31 if i%2 else -31)+15*(i//2-1)
        for p in json.loads((Path(__file__).resolve().parents[1]/'assets'/(name+'.json')).read_text()):
            p['pos'][0]+=dx
            a.parts.append(p)
    for p in a.parts:p['pos'][2]+=Z
    return a.parts
