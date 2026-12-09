"""Documentation only: use the baked geometry. No simulated Studio screenshot."""
from world import ROOT,layout,geometry,cfg
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle,Circle,FancyArrowPatch
g=geometry(layout());ox,_,oz=cfg['kitchens']['normal']
fig,(room,line)=plt.subplots(1,2,figsize=(14,7),gridspec_kw={'width_ratios':[1,1.42]},layout='constrained')
fig.set_facecolor('#faf8f1')
def draw(ax,k,fill,label='',fs=8):
    _,cf,size=g['normal/'+k];x,z=cf[0]-ox,cf[2]-oz;w,d=size[0],size[2]
    ax.add_patch(Rectangle((x-w/2,z-d/2),w,d,facecolor=fill,edgecolor='#43565a',lw=.7))
    if label:ax.text(x,z,label,ha='center',va='center',fontsize=fs,color='#203139',weight='bold')
for ax in (room,line):
    ax.set_aspect('equal'); ax.set_facecolor('#faf8f1');ax.tick_params(labelsize=8,colors='#56676b')
    ax.set_xlabel('Local X · studs');ax.set_ylabel('Local Z · studs')
    for side in ['top','right']:ax.spines[side].set_visible(False)
room.set_xlim(-23,23);room.set_ylim(15,-22);draw(room,'Floor','#f1e5d3');draw(room,'Waiting','#ead1ae')
draw(room,'ServeStation','#e9a16d','GUEST COUNTER')
draw(room,'CounterTop','#718c90','COOK LINE');draw(room,'Trash','#cf907b','',6)
for i in range(1,7):draw(room,'Customer%02d'%i,'#ac6e45')
room.text(0,-16,'Customers',ha='center',fontsize=9)
room.plot([8.8,12.6,12.6,9],[3.2,3.2,-6.1,-6.1],color='#147e74',ls='--',lw=2)
room.text(4,10,'Front aisle',ha='center',color='#375454')
for i,(x,z) in enumerate(cfg['cookSpawns']):
    for ax in (room,line):
        ax.add_patch(Circle((x,z),.9,fc='#1b756f',ec='white'))
        ax.text(x,z,str(i+1),ha='center',va='center',color='white',fontsize=8)
line.set_xlim(-12,12);line.set_ylim(5.6,-5.6);draw(line,'CounterTop','#bcc9ca')
for k in ['GrillA','GrillB']:
    draw(line,k+'/Surface','#586669')
    for i in range(1,7):draw(line,k+'/Slot%02d'%i,'#819294',k[-1]+str(i),7)
for name,title in [('IngredientBin_Bread','Bread'),('GreaserRack','Pad'),('IngredientBin_CornEgg','Batter'),
    ('MoldRack','Mold'),('IngredientBin_Ham','Ham'),('IngredientBin_Cheddar','Cheese'),('SauceBin_SweetSauce','Sauce')]:
    draw(line,name,'#efcb88',title,7)
for name,title in [('RestA','Park'),('RestB','Park'),('PrepA','Build'),('PrepB','Build'),('WrapStation','Wrap')]:
    draw(line,name,'#92c8bb' if title=='Park' else '#e3be95',title)
room.set_title('01   Room & guest flow',loc='left',fontsize=14,weight='bold')
line.set_title('02   Worktop detail',loc='left',fontsize=14,weight='bold')
fig.suptitle('TOAST RUSH    /    P1-F     •     One continuous cook line',x=.04,ha='left',fontsize=22,weight='bold',color='#243a3a')
fig.text(.52,.05,'A / B are logical zones on one level plate.\nMint = parking. Numbered circles = four cooks at spawn.\nDashed route = example walk around the counter end.',fontsize=11,color='#3d5857',linespacing=1.55)
fig.savefig(ROOT/'docs/KITCHEN_P1F.png',dpi=135)
