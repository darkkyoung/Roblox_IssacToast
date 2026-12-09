"""Optional documentation renderer. The Studio build does not depend on matplotlib."""
from world import ROOT,layout,geometry
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle,Circle
g=geometry(layout())
ox=g['normal/Floor'][1][0];oz=g['normal/GrillA/Surface'][1][2]
fig,ax=plt.subplots(figsize=(10,8),layout='constrained')
ax.set_aspect('equal');ax.set_xlim(-23,23);ax.set_ylim(16,-22)
ax.set_facecolor('#fff9eb')
def draw(k,c,n='',fs=8):
    _,cf,sz=g['normal/'+k];x,z=cf[0]-ox,cf[2]-oz
    ax.add_patch(Rectangle((x-sz[0]/2,z-sz[2]/2),sz[0],sz[2],facecolor=c,edgecolor='#394748',linewidth=.8))
    if n:ax.text(x,z,n,ha='center',va='center',fontsize=fs,color='#152e2d',weight='bold')
draw('Floor','#f6e6c9');draw('Waiting','#e2cdc0','CUSTOMER AREA',11)
draw('ServeStation','#fdac71','GUEST COUNTER')
draw('FuturePickup','#c6cac4','reserve',6)
for k in ['A','B']:
    draw('Grill'+k+'/Surface','#566673')
    for n in range(1,7): draw('Grill'+k+'/Slot%02d'%n,'#aec6cf',k+str(n))
for k,n in [('PrepA','Prep A'),('PrepB','Prep B'),('RestA','Rest A'),('RestB','Rest B'),('Trash','Bin'),('WrapStation','Wrap')]:
    draw(k,'#94c8ba',n)
for k,n in [('IngredientBin_Bread','Bread'),('IngredientBin_CornEgg','Batter'),('IngredientBin_Ham','Ham'),('IngredientBin_Cheddar','Cheese'),('SauceBin_SweetSauce','Sauce'),('MoldRack','Mold'),('GreaserRack','Pad')]:
    draw(k,'#f1ce80',n,7)
for i in range(1,7):
    _,cf,_=g['normal/Customer%02d'%i];ax.add_patch(Circle((cf[0]-ox,cf[2]-oz),.48,color='#a77c6c'))
ax.scatter([0],[0],color='#174e46',s=62,zorder=5)
ax.annotate('Solo work point',(0,0),(0,10.3),ha='center',arrowprops=dict(arrowstyle='->',color='#174e46',connectionstyle='arc3,rad=.45'),fontsize=9)
ax.set_xlabel('Local X (studs)');ax.set_ylabel('Local Z (studs)')
ax.set_title('TOAST RUSH  /  P1-E     •     working kitchen',loc='left',fontsize=17,weight='bold',pad=12)
ax.text(.01,-.10,'Scale drawing from the baked place. Overhead fixtures and ceiling omitted.',transform=ax.transAxes,fontsize=9)
fig.savefig(ROOT/'docs/KITCHEN_P1E.png',dpi=126);plt.close(fig)
