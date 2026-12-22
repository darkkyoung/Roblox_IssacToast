"""Team restaurants. Coordinates in studs. The shared Solo shop remains editable."""
from world import Cafe,world,TEAL,DEEP,RED,GOLD,BONE,MILK,TEAK,BEECH,WD,NE,CREAM,GL,INK

# width, depth, distance between grills, rear workbench setback
plans={2:(46,30,24,0),3:(50,42,26,14),4:(54,46,28,16)}
def positions(n):
    w,d,step,row=plans[n]
    return [(step*(i%2),-row*(i//2)) for i in range(n)]
def venue(n):
    w,d,step,row=plans[n]
    mid=step/2
    front=22
    back=front-d
    zc=(front+back)/2
    left,right=mid-w/2,mid+w/2
    room=Cafe()
    b,c=room.box,room.cyl
    source=world()
    def install(groups,x,z,group=None,keep=lambda p:True):
        for p in source:
            if p['group'] in groups and keep(p):
                a,h,j=p['pos']
                room.parts.append(dict(p,group=group or p['group'],pos=[a+x,h,j+z]))
    room.group='Floor'
    b('CafeFloor',mid,-.31,zc,w,.62,d,BONE,collide=True)
    for i in range(1,int(w/2.5)+1):
        b('Line',left+i*2.5,.006,zc,.036,.01,d,'E3CAAC')
    for j in range(1,int(d/2.5)):
        b('Line',mid,.005,back+j*2.5,w,.011,.036,'E3CAAC')
    room.group='Walls'
    b('Ceiling',mid,15.91,zc,w,.4,d,'FBE6C4')
    b('Roof',mid,16.22,zc,w+.7,.28,d+.66,DEEP)
    for x in (left,right):
        sign=1 if x==left else -1
        b('Side',x,7.86,zc,.54,15.72,d,MILK,collide=True)
        for y,h,col in ((1.5,3,TEAL),(3.12,.24,BEECH),(14,3.4,CREAM),(12.12,.36,RED)):
            b('Rail',x+.31*sign,y,zc,.21,h,d,col)
        install(['Walls'],x+sign*13.07,0,'Prints',lambda p:p['pos'][0]*sign<-10 and 4.2<p['pos'][1]<10 and p['name']!='Wall')
        room.herb(x+1.55*sign,0,18,2.1)
    b('Back',mid,7.85,back,w,15.7,.56,MILK,collide=True)
    b('Band',mid,12.8,back+.29,w,5.6,.16,GOLD)
    b('Kick',mid,1.55,back+.29,w,3.1,.16,TEAL)
    b('Rail',mid,9.94,back+.33,w,.31,.22,RED)
    # The runners lead to the service bar on the staff side.
    for x in (left+2,right-2):
        b('Runner',x,.02,(back+10)/2,1.95,.025,10-back-1,'EAC396')
        for z in range(back+4,10,5):
            for s in (-1,1):
                b('Stitch',x+s*.23,.044,z,.54,.023,.087,MILK,rot=(0,27*s,0))
    colors=[TEAL,RED,'32668D','DB8928']
    for i,(x,z) in enumerate(positions(n)):
        name='Grill'+str(i+1)
        room.group=name
        install(['Cookline','Griddle','AssemblyBoard','Packing','IngredientRail','Waste'],x,z,name)
        if i%2==0:
            install(['PrepBoard'],x,z,'Prep'+str(i+1))
            if i==0 or n==4:install(['Pantry'],x,z,'Fridge'+str(i+1))
        else:
            b('Rest',x+6.06,3.39,z+1.13,2.36,.057,1.65,'C6D1CD')
            for k in range(8):b('Slat',x+5.2+k*.24,3.43,z+1.13,.064,.034,1.22,'F9F4E6')
        b('ChefMat',x,.031,z+4.44,14.4,.056,2.84,colors[i])
        for side in (-1,1):b('Edge',x,.067,z+4.44+side*1.19,14,.02,.046,MILK)
        for k in range(i+1):c('Button',x+(.56*k-.28*i),.07,z+4.42,.33,.03,MILK)
        b('Spine',x,5.12,z-4.16,15.65,10.24,.83,MILK,collide=True)
        b('BackTrim',x,5.6,z-4.59,15.7,9.5,.12,colors[i])
        b('Crown',x,10.13,z-4.15,15.85,.34,1.22,colors[i])
        for j in range(8):b('Grout',x,3.92+.76*j,z-3.737,15.6,.034,.027,'D1C6B2')
        for j in range(9):b('Seam',x+(j-4)*1.65,6.58,z-3.739,.033,6.57,.03,'DBD2C3')
        install(['Backsplash'],x,z,name,lambda p:p['name'] not in ('Support','Subway','Grout','KickWall','UpperWall','Cap','ChairRail') and abs(p['pos'][0])<7.75 and p['pos'][1]<10)
        b('Panel',x,15.45,z+4,7.5,.26,1.6,TEAK)
        b('StripLight',x,15.26,z+4,7.18,.13,1.33,MILK,NE)
        if z==0 and row:
            for j in range(3):
                b('Frame',x+4.55*(j-1),5.66,z-4.71,3.43,3.61,.16,BEECH,WD)
                b('Art',x+4.55*(j-1),5.66,z-4.81,3.18,3.36,.08,CREAM)
                c('Spot',x+4.55*(j-1),5.81,z-4.89,2.04,.12,colors[(i+j)%4],axis='z')
                b('Caption',x+4.55*(j-1),4.46,z-4.89,1.78,.1,.08,INK)
    if n==3:
        # Storage wall, behind the rear aisle. No extra idle griddle.
        room.group='Larder'
        for x in (step-5,step,step+5):
            b('Cabinet',x,3,back+1.61,4.9,6,2.58,TEAL,collide=True)
            for side in (-1,1):
                b('Door',x+side*1.19,3,back+2.95,2.32,5.55,.11,'56A490')
                b('Pull',x+side*.38,3,back+3.04,.17,1.34,.18,CREAM)
            b('Cap',x,6.11,back+1.63,5,.26,2.94,BEECH,WD)
            room.jar(x-1,6.28,back+1.64,1.5)
            room.herb(x+1,6.26,back+1.56,1.48)
    bars=[mid] if n==2 else [0,step]
    for i,x in enumerate(bars):
        room.group='Service'+str(i+1)
        install(['GuestCounter','Register'],x,0,room.group)
        for j in (-1,0,1):room.pendant(x+j*5,11.9)
        b('Queue',x,.023,15.8,13.7,.032,6.95,'EDBB83')
        for j in (-1,0,1):c('Wait',x+j*4.8,.052,13.2,2.95,.032,MILK)
    # Low glass display partitions close the staff line between tills.
    start=left
    room.group='Display'
    for finish in [x-8 for x in bars]+[right]:
        x=(start+finish)/2
        size=finish-start
        b('Case',x,1.51,10.43,size,3,1.74,TEAL,collide=True)
        b('Trim',x,3.06,10.43,size,.21,1.85,BEECH,WD)
        b('Lip',x,2.78,11.32,size,.16,.12,CREAM)
        if size>5:
            room.herb(x,3.22,10.54,1.25)
            for side in (-1,1):room.jar(x+side*1.57,3.19,10.44,1.21)
        start=finish+16
    # Street-facing cafe, centered marquee, one or two real entrances.
    install(['Storefront','FrontSign'],mid,0)
    room.group='Storefront'
    for side in (-1,1):
        span=w/2-13.25
        x=mid+side*(13.25+span/2)
        b('Fascia',x,13.041,22.117,span,5.58,.565,TEAL,collide=True)
        b('Post',x+side*(span/2-.21),5.32,22,.55,10.65,.73,DEEP,collide=True)
        if side==-1 and n>=3:
            b('EntryMat',x,.04,20,5.05,.068,3.4,TEAL)
            for s in (-1,1):b('Entry',x+s*3.1,5,22,.61,10,.63,DEEP,collide=True)
            b('Lintel',x,9.67,22,span,1.11,.55,DEEP)
        else:
            b('Base',x,1.4,22,span,2.8,.56,TEAL,collide=True)
            b('Sill',x,2.8,22,span,.28,.87,BEECH,WD)
            b('Window',x,6.62,22,span,7.65,.16,'A9E1E2',GL,collide=True,alpha=.8)
            b('Frame',x,6.65,22,.26,7.63,.42,DEEP)
        for a in range(1,round(span/1.18)+1):
            q=mid+side*(11+a)*1.179
            col=RED if a%2==0 else MILK
            b('Awning',q,9.54,24.105,1.18,.2,3.95,col,rot=(19,0,0))
            b('Edge',q,8.54,25.94,1.18,.76,.14,col)
            c('Scallop',q,8.19,25.946,1.18,.139,col,axis='z')
        for k in range(n):c('Pip',x+(k-(n-1)*.5)*1.44,12.55,22.51,1.01,.18,GOLD,axis='z')
        room.herb(x+side*2,0,24,2.35)
        room.lamppost(x,30)
    room.group='Sidewalk'
    b('Walk',mid,-.24,27.45,w+11,.46,10.2,'DED7C5')
    b('Curb',mid,-.22,32.61,w+11,.51,.36,MILK)
    b('Road',mid,-.68,42,w+11,.63,18.6,'566169')
    for j in range(-3,4):b('Crossing',mid+j*2.12,-.35,39,1.32,.037,9,MILK)
    for j in range(3):room.rowhouse(mid+(j-1)*22,55,-1,21.98,2+j%2,'F3CD91' if j%2==0 else 'DB8161',DEEP,TEAL)
    return [p for p in room.parts if not (p['group']=='Sidewalk' and p['name'] in ('Reflection','Mullion','Sill','Stack','Reveal'))]
if __name__=='__main__':
    for n in plans:print(n,positions(n),len(venue(n)))
