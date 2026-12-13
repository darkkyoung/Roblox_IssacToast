"""Generate an editable Rojo place specification. All coordinates are in studs."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
world = {"$className":"Workspace","$properties":{"StreamingEnabled":False}}
props = {"$className":"Folder"}
world["FunctionalProps"] = props
def model(name):
    result = {"$className":"Model"}
    props[name] = result
    return result
def part(parent, name, pos, size, rgb, *, cls="Part", material="SmoothPlastic", **extra):
    parent[name] = {"$className":cls, "$properties":{"Anchored":True, "Size":size,
        "CFrame":[*pos,1,0,0,0,1,0,0,0,1],"Color":[c/255 for c in rgb],
        "Material":material,"TopSurface":"Smooth","BottomSurface":"Smooth",**extra}}
def table_top(m,x,z,w,d):
    part(m,"Worktop",[x,3.35,z],[w,.4,d],[140,161,156],material="Metal")
    for i,(dx,dz) in enumerate([(a,b) for a in [-1,1] for b in [-1,1]]):
        part(m,"Leg"+str(i),[x+dx*(w/2-.44),1.57,z+dz*(d/2-.42)],[.42,3.14,.42],[66,86,85])
def seat(m,key,x,z,w,d,color,y=3.7):
    part(m,key,[x,y,z],[w,.31,d],color)
part(world,"Floor",[0,-.45,1],[78,.9,58],[201,205,190],material="Concrete")
part(world,"Start",[0,.1,9],[4,.2,3],[132,168,149],cls="SpawnLocation",Transparency=1,Neutral=True,Duration=0)
ingredients = ["Bread","CornEgg","Ham","Cheddar","SweetSauce"]
colors = [[241,198,139],[254,217,85],[226,144,135],[248,172,61],[184,120,78]]
g=model("Griddle")
w=12.8
left=-w/2
table_top(g,0,-.95,w,7.1)
for i in range(4):
    dx=-1 if i<2 else 1
    dz=-1 if i%2==0 else 1
    part(g,"Leg"+str(i),[dx*(w/2-.44),1.57,-.95+dz*3.1],[.42,3.14,.42],[66,86,85])
part(g,"HotSurface",[left+3.15+.25,3.73,-1.05],[6.3,.28,4.65],[57,66,67],material="Metal")
for i,(k,col) in enumerate(zip(ingredients,colors)):
    seat(g,"Bin_"+k,left+(i+.5)*w/5,-3.89,w/5-.12,1.1,col,y=3.79)
for i in range(8):
    col,row=divmod(i,2)
    part(g,"Hot_"+str(i+1),[left+.25+(col+.5)*3.15,3.88,-2.19+row*2.28],[3.13,.04,2.26],[57,66,67],Transparency=1,CanCollide=False,CanQuery=i<4)
for i in range(4):
    col,row=divmod(i,2)
    seat(g,"Rack_"+str(i+1),left+6.3+.62+(col+.5)*2.75,-2.19+row*2.28,2.62,2.15,[131,165,140],y=3.79)
seat(g,"Focus",-.65,2.02,w-3,.55,[59,107,94],y=3.79)
seat(g,"Waste",w/2-1.4,2.02,2.6,.55,[166,84,75],y=3.79)
part(g,"ViewAnchor",[0,3.82,-.95],[.12,.12,.12],[255,255,255],Transparency=1,CanQuery=False,CanCollide=False)
p=model("Preparation")
table_top(p,-13.0,-.5,7.4,7.0)
for i,(k,col) in enumerate(zip(ingredients,colors)):
    x=-15.30+(i%3)*2.27
    z=-2.62+(i//3)*1.48
    seat(p,"Raw_"+k,x,z,2.03,1.32,col)
seat(p,"Prep",-13,1.39,6.23,1.55,[195,155,107])
d=model("Pickup")
table_top(d,13.60,-.45,7.4,6.5)
seat(d,"Wrap",11.87,.50,2.98,2.93,[228,207,165])
seat(d,"Guest",15.38,.50,3.08,2.93,[125,166,155])
# A customer waiting behind the pickup counter, facing the grill operator.
part(d,"Apron",[15.38,3.20,-3.86],[1.70,2.60,1.0],[59,98,87])
part(d,"Face",[15.38,5.03,-3.86],[1.54,1.42,1.26],[239,200,159])
part(d,"Cap",[15.38,5.76,-3.77],[1.73,.40,1.45],[186,102,72])
for i,dx in enumerate([-.30,.30]):
    part(d,"Eye"+str(i),[15.38+dx,5.13,-3.21],[.13,.15,.07],[58,57,51])
    part(d,"Foot"+str(i),[15.38+dx,.87,-3.86],[.62,1.72,.82],[74,80,74])
u=model("Expansion")
table_top(u,8.2,6.0,3.2,2.6)
seat(u,"Upgrade",8.2,6,2.73,2.13,[231,175,81])
# Leave an aisle at the maximum griddle tier.
for group,dx in [(p,-2.4),(d,2.4)]:
    for v in group.values():
        if isinstance(v,dict) and "CFrame" in v.get("$properties",{}):
            v["$properties"]["CFrame"][0]+=dx
tree={"$className":"DataModel","Workspace":world,
    "ReplicatedStorage":{"CounterShared":{"$path":"rebuild/shared",
        "Catalog":{"$path":"src/shared/Catalog.lua"},"CookingRules":{"$path":"src/shared/CookingRules.lua"}}},
    "ServerScriptService":{"CounterServer":{"$path":"rebuild/server","DomainEvents":{"$path":"src/server/DomainEvents.lua"}}},
    "StarterPlayer":{"StarterPlayerScripts":{"CounterClient":{"$path":"rebuild/client"}}},
    "Lighting":{"$className":"Lighting","$properties":{"ClockTime":14,"Brightness":2,"Ambient":[.56,.58,.56],"OutdoorAmbient":[.64,.67,.66]}}}
(ROOT/"counter.project.json").write_text(json.dumps({"name":"Toast Rush - Shared Griddle","tree":tree},indent=2)+"\n")
