"""Morning Club pantry. Handheld props have a bottom centre pivot. Door hinge is at the right."""
from models import Kit
KINDS=['Bread','Egg','Ham','Cheese','Sauce','Bacon','Cabbage','Pickle']
WHITE='FFF5D9';DARK='153B40';MINT='94DCC5';COLD='C3F1ED';RED='EB5447';GOLD='FFBD3E'
def cabinet():
 k=Kit()
 def b(n,c,x,y,z,w,h,d,col=False):
  k.part(n,c,(11+x,y,z),(w,h,d))
  if col:k[-1]['collide']=True
 b('Back',DARK,0,4.15,-2.74,3.46,8.30,1.14,True)
 b('Liner','79B4B3',0,4.14,-2.14,3.18,7.77,.11)
 for x in [-1,1]:
  b('Side','157A71',x*1.65,4.15,-1.04,.20,8.3,2.26,True)
  b('Wall',COLD,x*1.53,4.12,-1.01,.055,7.65,2.16)
  b('Gasket',DARK,x*1.65,4.17,.12,.19,8.1,.11)
  b('Lamp','DCFDF6',x*1.49,4.28,-.28,.039,7.14,.12);k[-1]['material']='Neon'
 for i in range(10): b('Louver','629F9B',0,1+i*.71,-2.064,2.78,.065,.05)
 for y in [.38,8.0]:b('Trim','238878',0,y,-1.01,3.50,.59,2.39,True)
 for i in range(4):
  y=6.38-i*1.76
  b('Deck','CEE7DD',0,y-.085,-.96,3.02,.17,2)
  b('Lip',WHITE,0,y-.075,.061,3.05,.13,.11)
  b('Riser','85B4AC',0,y+.27,-1.76,2.9,.55,.42)
  for x in [-.74,.74]:
   b('Tab',GOLD if i%2==0 else RED,x,y-.077,.124,.53,.071,.022)
 b('Base',DARK,0,.43,.16,3.36,.77,.2)
 for i in range(13):b('Vent','678A84',-1.38+i*.23,.44,.27,.098,.32,.04)
 b('Blocker',DARK,0,4,-.13,3.24,7.5,.15,True);k[-1]['transparency']=1
 return k
def door():
 k=Kit()
 def b(n,c,x,y,z,w,h,d):k.part(n,c,(x,y,z),(w,h,d))
 k.roundface('Enamel',MINT,(-1.71,4.51,.08),(3.44,7.41,.24),.16)
 b('Seal',DARK,-1.71,4.51,-.065,3.25,7.25,.07)
 b('Panel','B6ECDD',-1.71,4.52,-.13,3.04,7.05,.11)
 for y in (1.7,3.48,5.24,7.01):
  b('Rack','68B9AD',-1.71,y,-.315,2.89,.37,.32)
  b('Stripe',WHITE,-1.71,y+.18,-.32,2.92,.05,.34)
 for y in (3.25,5.52):b('Mount',DARK,-3.02,y,.356,.21,.24,.36)
 b('Grip','D8F2ED',-3.02,4.385,.56,.16,2.46,.21)
 b('Apron','318B7D',-1.71,6.29,.21,3.4,.071,.057)
 k.roundface('Emblem',RED,(-.87,7.54,.24),(1.23,.45,.064),.12)
 for i in range(3):b('Mark',WHITE,-1.085+i*.225,7.54,.28,.132,.24,.03)
 k.part('GroceryList',WHITE,(-1.27,4.86,.255),(1.26,1.59,.045),(0,0,7))
 for i in range(4):b('Check',DARK,-1.27,5.16-i*.23,.288,.77 if i!=3 else .49,.045,.02)
 k.disc('Pin',GOLD,(-1.25,5.54,.30),.26,.26,.14)
 return k
def pack(kind,stage):
 k=Kit(); raw=stage=='Raw'; ready=stage=='Tub'
 def b(n,c,x,y,z,w,h,d,r=0):k.part(n,c,(x,y,z),(w,h,d),(0,0,r))
 if not raw or kind in ('Egg','Bacon','Ham','Cheese'):
  k.slab('Tray',DARK,(0,.077,0),(1.17,.148,.94),.12)
  b('Stripe',MINT,0,.095,.468,1.01,.055,.035)
 if kind=='Bread':
  for i in range(5):
   z=i*.19-.38
   k.roundface('Crust','C67437',(0,.49,z),(1.06,.925,.175),.24)
   k.roundface('Loaf','FFE5A6',(0,.49,z+.071),(.93,.80,.072),.19)
  b('Band',RED,0,.5,.513,1.045,.29,.035)
  k.disc('Seal',WHITE,(0,.5,.54),.32,.32,.055)
  k.disc('Bun',GOLD,(0,.5,.58),.19,.19,.025)
 elif kind=='Egg':
  if raw:
   for x in (-.36,0,.36):
    for z in (-.207,.206):k.ball('Egg',WHITE if z>0 else 'E7AC72',(x,.411,z),(.34,.51,.36))
   b('Carton','D39656',0,.235,.407,1.14,.23,.14)
   b('Label',RED,0,.26,.488,.48,.157,.025)
  else:
   k.coin('Bowl',MINT,(0,.316,0),.897,.337)
   k.coin('Rim',WHITE,(0,.47,0),.997,.092)
   k.coin('Mix',GOLD if ready else 'FFE9AF',(0,.519,0),.84,.047)
   for x in [-.18,.18]:k.ball('Yolk','FF8F20' if not ready else 'FFDA62',(x,.548,0),(.29,.135,.29) if not ready else (.11,.022,.08))
 elif kind=='Cabbage':
  if raw:
   k.ball('Head','B3D94F',(0,.565,0),(1.05,1.12,1.04))
   for i in [-1,1]:
    k.ball('Leaf','429A5A',(i*.367,.486,.077),(.53,.982,.988),(0,0,-24*i))
    k.ball('Wing','78BE48',(i*.19,.364,.329),(.713,.674,.559),(0,0,-25*i))
   k.ball('Core','DDEE77',(0,1.036,0),(.5,.174,.58))
  elif not ready:
   for x in [-.283,.283]:
    k.ball('Half','78BC50',(x,.45,0),(.55,.64,.85))
    k.ball('Vein','D9ED80',(x,.65,0),(.42,.29,.72))
  else:
   for i in range(13):
    k.part('Shred',['97CA42','CCE667','65B554'][i%3],(.15*(i%3-1),.193+i*.023,.14*(i%5-2)),(.72,.084,.113),(0,i*37,0))
 elif kind in ('Pickle','Sauce'):
  if raw:
   d=.84 if kind=='Pickle' else .61
   k.coin('Jar','72A035' if kind=='Pickle' else 'DC4332',(0,.445,0),d,.872)
   k.coin('Paper',WHITE,(0,.454,0),d+.025,.405)
   k.disc('Label','2A774B' if kind=='Pickle' else RED,(0,.456,d/2+.013),.294,.293,.042)
   k.coin('Cap',GOLD,(0,.927,0),d+.04,.125)
   if kind=='Sauce':k.coin('Tip',RED,(0,1.084,0),.17,.217)
  elif kind=='Pickle':
   for i in range(7 if ready else 3):
    x,y,z=(i%3-1)*.292,.2+.061*i,(-1)**i*.189
    k.coin('Skin','39744E',(x,y,z),.46,.081)
    k.coin('Heart','BFDA57',(x,y+.043,z),.37,.023)
  else:
   k.coin('Cup',WHITE,(0,.377,0),.813,.446)
   k.coin('Sauce','D93825',(0,.60,0),.733,.076)
   k.coin('Shine','FF9654',(-.128,.641,.083),.189,.018,.092)
   if ready:k.coin('Cap',RED,(0,.69,0),.86,.108)
 else:
  meat,edge={'Cheese':('FFBB27','FFDE65'),'Ham':('F39A83','C55248'),'Bacon':('CE5642','F7C99A')}[kind]
  if kind=='Bacon':
   for j in range(3 if not ready else 5):
    z=(j%3-1)*.27;y=.24+.039*j
    b('Rasher',meat,0,y,z,.96,.157,.235)
    b('Fat',edge,0,y+.084,z,.95,.023,.075)
  else:
   for i in range(5):
    y=.213+i*(.117 if raw else .081)
    k.part('Slice',edge if i%2==0 else meat,((0 if raw else .04*(i-2)),y,0),(1,.113,.78),(0,0 if raw else (i-2)*4,0))
  if raw:
   b('Sleeve',WHITE,0,.414,.448,.48,.58,.071)
   b('Brand',RED,0,.45,.493,.372,.22,.031)
   b('Seal',WHITE,0,.45,.51,.218,.043,.022)
  elif ready:b('Band',GOLD,0,.18,.49,.53,.087,.032)
 if ready:
  for x in [-.555,.555]:b('Side',MINT,x,.262,0,.078,.302,.917)
  b('Lip',WHITE,0,.329,.452,1.16,.067,.064)
 return k
def tools():
 k=Kit()
 k.part('Steel','B5CCD3',(0,.232,-.07),(.077,.455,.927))
 k.part('Bevel','F3F8EE',(0,.045,-.07),(.081,.086,.928))
 k.part('Bolster','546373',(0,.371,.426),(.147,.215,.125))
 k.part('Handle','8B4029',(0,.376,.789),(.157,.167,.67))
 for i in range(2):k.part('Rivet',GOLD,(0,.37,.661+i*.27),(.176,.058,.06),(0,90,0),'Cylinder')
 w=Kit()
 w.coin('Stem',DARK,(0,.813,0),.11,.87)
 for a in (0,45,90,135):w.part('Whisk','CBD8D3',(0,.24,0),(.474,.495,.042),(0,a,0),'Ball')
 return {'PrepKnife':k,'PrepWhisk':w}
def props():
 d={'ChillerDoor':door(),**tools()}
 for kind in KINDS:
  for stage in ('Raw','Cut','Tub'):
   if kind=='Bread' and stage=='Cut':continue
   d[stage+kind]=pack(kind,stage)
 return d
def slots():
 for i,k in enumerate(KINDS):yield k,(11+(.735 if i%2 else -.735),6.38-(i//2)*1.76,-.646)
