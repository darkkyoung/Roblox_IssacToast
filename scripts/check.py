"""Run from a source checkout, with pinned tools on PATH. No Roblox login."""
import subprocess,sys,os
from pathlib import Path
from validate import validate,ROOT,lua

os.chdir(ROOT)
if not __debug__:raise RuntimeError('Run Python without -O')
def run(*args,**kw):
    subprocess.run(args,check=True,**kw)
run(sys.executable,'scripts/world.py')
files=sorted(Path('src').glob('*/*.lua'))
run('luau-analyze',*files)
for file in files:run('luau-compile',file,stdout=subprocess.DEVNULL)
print('PASS analyze + compile',len(files),'sources',flush=True)
Path('build').mkdir(exist_ok=True)
for suffix in ['rbxl','rbxlx']:run('rojo','build','default.project.json','-o','build/ToastRush-P1F.'+suffix)
coords=validate()
from sightlines import check as sightlines
sightlines(coords)
test=Path('tests/_generated.luau')
try:
    code=['local D={}']
    for p in files:
        if p.parent.name!='client' and not p.name.endswith('.server.lua'):
            code.append(f'D.{p.stem}=require("../{p.with_suffix("").as_posix()}")')
    code.append('local inputFactory=require("../src/client/InputController")')
    code.append('local function main(game,workspace,script,Instance,require,task,warn)')
    code.append(Path('src/server/Main.server.lua').read_text(encoding='utf8'))
    code.append('end')
    code.append('local function client(game,workspace,script,require,Enum,UDim2,Color3)')
    code.append(Path('src/client/Main.client.lua').read_text(encoding='utf8'))
    code.append('end')
    code.append('local geometry={')
    for path,(kind,frame,size) in coords.items():code.append('['+lua(path)+']='+lua([kind,frame,size])+',')
    code.append('}')
    for module in ['StreetView','WorkMotion','FoodModels','CustomerView','KitchenView','WorldInput','CameraController','RecipeBook','OrderView']:
        code.append(f'local function load{module}(game,workspace,Instance,Enum,Vector3,CFrame,Color3,UDim2,RaycastParams,UDim,Vector2)')
        code.append(Path('src/client/'+module+'.lua').read_text(encoding='utf8'))
        code.append('end')
    code.append('local function instanceFactory(Vector3)\n'+Path('src/server/KitchenInstances.lua').read_text(encoding='utf8')+'\nend')
    for name in ['spec','interactive','phase1b','sprint1','phase1e','phase1f']:
        code.append(Path('tests/'+name+'.luau').read_text(encoding='utf8'))
    test.write_text('\n'.join(code),encoding='utf8')
    sys.stdout.flush()
    run('luau',test)
finally:test.unlink(missing_ok=True)
print('NOT RUN: Roblox Studio F5, multiplayer clients, mobile, rendering and network replication.')
