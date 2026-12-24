"""Replay the instrumented client test with both matching source checkouts.
Usage python3 test_recorder.py path/to/p1/game path/to/p2/game [luau]
"""
from pathlib import Path
import subprocess,sys,tempfile
here=Path(__file__).resolve().parent
tail=(here/'Recorder.luau').read_text()
vm=sys.argv[3] if len(sys.argv)>3 else 'luau'
captures=[]
for ix,path in enumerate(sys.argv[1:3],1):
    root=Path(path).resolve()
    source=(root/'tests/client.txt').read_text()
    for key,file in [('SCENERY','Scenery'),('GRIDDLES','Griddles'),('DISPLAY','Display'),('INTERFACE','Interface'),('MAIN','Main.client')]:
        if '-- INSERT '+key+' HERE' in source:
            body=(root/('src/'+file+'.lua')).read_text()
            source=source.replace('-- INSERT '+key+' HERE',body+(tail if key=='MAIN' else ''))
    source=source.replace('local function boot(require)','''
function RS:FindFirstChild(name) return self[name] end
function Run:IsStudio() return true end
Run.PreRender=event()
UIS.WindowFocused=event()
game.HttpService={GenerateGUID=function() return "01234abc-11bb-42cc-aabb-ff0000001234" end}
game.Stats={mb=512,GetTotalMemoryUsageMb=function(self)
    if not self.mb then error("unavailable") end
    return self.mb
end}
local function boot(require)''').replace('Run.RenderStepped:fire(1/60)','Run.RenderStepped:fire(1/60);Run.PreRender:fire(1/60)')
    source=source.replace('expect("sync")','''expect("sync")
assert(gui:FindFirstChild("ToastBenchmark"))
if not touch then
    local function toggle() UIS.InputBegan:fire({KeyCode=Enum.KeyCode.P,UserInputType=Enum.UserInputType.Keyboard},false) end
    toggle()
    assert(gui:FindFirstChild("Snapshot",true))
    toggle()
    assert(not gui:FindFirstChild("Snapshot",true))
end''')
    # Luau CLI require resolves relative to game/tests. Bare VM uses an embedded loader.
    if vm!='luau':
        pre='local modules,loaded={},{}\nlocal function require(k) local n=k:match("([^/]+)$"); if not loaded[n] then loaded[n]=assert(modules[n],n)() end; return loaded[n] end\n'
        for p in sorted((root/'src').glob('*.lua')):
            if p.stem not in ('Interface','Display','Main.client','Service.server'):
                pre+='modules["'+p.stem+'"]=function()\n'+p.read_text()+'\nend\n'
        source=pre+source
    fixed=source[:source.index('frameStep(2)\nprint(portrait')]+'''
local packet=shift(1,234)
receive(packet)
frameStep(298)
local function step(n,d) for i=1,n do Run.PreRender:fire(d) end end
step(120,1/60)
game.Stats.mb=768
step(30,1/30)
UIS.WindowFocusReleased:fire()
step(20,1)
UIS.WindowFocused:fire()
step(1,9)
step(1,.1)
local function toggle() UIS.InputBegan:fire({KeyCode=Enum.KeyCode.P,UserInputType=Enum.UserInputType.Keyboard},false) end
toggle()
step(10,1)
toggle()
step(1,5)
game.Stats.mb=nil
step(120,1/60)
toggle()
toggle()
receive({phase="home",room=0,offset=0,best=0,q={0,0,0}})
step(190,1/60)
toggle()
end
scenario(false)
'''
    for text,kind in ((fixed,'fixed'),(source,'full')):
        with tempfile.TemporaryDirectory(dir=root) as tmp:
            f=Path(tmp)/'client.luau';f.write_text(text)
            output=subprocess.check_output([vm,f],text=True)
            rows=[s.split('|') for s in output.splitlines() if s.startswith('TRBENCH1|')]
            assert rows and all(len(r)==17 and r[1]=='p'+str(ix) and r[-1]=='END' for r in rows)
            if kind=='fixed':
                row=next(r for r in rows if r[5]=='solo_d1_cook_6' and 3<float(r[6])<4)
                print('Synthetic input',row)
                assert float(row[6])==3.1 and abs(float(row[7])-151/3.1)<.01
                assert list(map(float,row[8:15]))==[30,10,597.33,768,768,3,1]
                assert any(r[5]=='solo_d1_cook_6' and float(r[6])==5.1 and r[13]=='3' for r in rows)
                assert {'home','change','all'}<={r[5] for r in rows}
                print('PASS startup, time-weighted FPS, worst frame, low window, focus, pause, failed memory read, transition')
            else:
                captures.append(output)
                assert '14 client test groups per input mode passed' in output
                assert {'tutorial_d0_cook_6','home','all'}<={r[5] for r in rows}
                print('PASS p'+str(ix),'full client regression PC and two touch sizes, P toggle, scenes',sorted({r[5] for r in rows}))

with tempfile.TemporaryDirectory() as tmp:
    path=Path(tmp)/"client.log";path.write_text("\n".join(captures))
    subprocess.run(["node",here/"test_compare.cjs",path],check=True)
