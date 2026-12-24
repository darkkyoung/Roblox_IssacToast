from pathlib import Path
import sys,subprocess
import tempfile
# python tools/profile_client.py [optional older game folder] [optional VM executable]
base=Path(__file__).resolve().parents[1]
target=Path(sys.argv[1]).resolve() if len(sys.argv)>1 else base
vm=sys.argv[2] if len(sys.argv)>2 else 'luau'
data=(target/'tests/client.txt').read_text()
# Exclude synthetic room/grill stress checks from first-frame counters.
data=data.replace('local function loadDisplay(require)','pivots,rays,updates,created,clones,views,destroys=0,0,0,0,0,0,0\nlocal function loadDisplay(require)')
data=data[:data.index('frameStep(2)\nprint(portrait')]+'''
local packet=shift(1,84)
local s=packet.state
s.level=3
s.stage=1
for i=2,3 do
    local o=copy(s.orders[1]);o.recipe=i==2 and 5 or 8;o.id=i;o.guest=i;o.expires=now+(i==2 and 35 or 13)
    table.insert(s.orders,o)
end
for i=1,12 do
    local k=i%2==0 and "Ham" or "Bread"
    assert(G.act(s,"101","click","Bin_"..k,now))
    assert(G.act(s,"101","click","Hot_"..i,now))
end
receive(packet)
aim("Hot_6")
frameStep(60)
local function report(title)
 print("COUNT",title,"PivotTo",pivots,"ray",rays,"update",updates,"new",created,"clone",clones,"ViewportFrame",views,"destroys",destroys)
 pivots,rays,updates,created,clones,views,destroys=0,0,0,0,0,0,0
end
report("setup")
frameStep(600)
report("static10s")
for i=1,4 do
 button("레시피 [R]");button("닫기")
end
report("fourBooks")
packet=shift(1,85)
s=packet.state
s.level=3
receive(packet)
report("newShift")
for i=1,12 do
    local k=i%2==0 and "Ham" or "Bread"
    for _,key in ipairs({"Bin_"..k,"Hot_"..i}) do
        aim(key)
        local n=#remote.calls
        input()
        expect("click",key,n)
        assert(G.act(s,"101","click",key,now))
        receive(packet,nil,{op="click",key=key,user="101"})
    end
end
report("24clicks")
frameStep(90)
for i=1,12 do
    local key="Hot_"..i
    aim(key)
    local n=#remote.calls
    input(Enum.KeyCode.E)
    expect("flip",key,n)
    assert(G.act(s,"101","flip",key,now))
    receive(packet,nil,{op="flip",key=key,user="101"})
end
frameStep(210)
report("12flips")
receive({phase="home",room=0,offset=0,best=0,q={0,0,0}})
report("street")
frameStep(1450)
report("board24s")
end
scenario(false)
'''
for module,src in [('SCENERY','Scenery'),('GRIDDLES','Griddles'),('DISPLAY','Display'),('INTERFACE','Interface'),('MAIN','Main.client')]:
 if '-- INSERT '+module+' HERE' not in data:continue
 data=data.replace('-- INSERT '+module+' HERE',(target/('src/'+src+'.lua')).read_text())
data=data.replace('local now=1200','local pivots,rays,updates,created,clones,views,destroys=0,0,0,0,0,0,0\nlocal now=1200')
for code,add in [('function N:PivotTo(cf)','pivots+=1'),('function N:ViewportPointToRay(x,y,depth)','rays+=1'),('function V:update(s,now,uid)','updates+=1'),('function N:Destroy()','destroys+=1'),('function N:Clone()','clones+=1'),('function Instance.new(kind,parent)','created+=1;if kind=="ViewportFrame" then views+=1 end')]:
 assert code in data;data=data.replace(code,code+'\n    '+add)
with tempfile.TemporaryDirectory(dir=target) as tmp:
    f=Path(tmp)/'counts.luau'
    if vm!='luau':
        # VM shell without the Luau CLI filesystem require.
        prefix='local modules,loaded={},{}\nlocal function require(k) local n=k:match("([^/]+)$"); if not loaded[n] then loaded[n]=assert(modules[n],n)() end; return loaded[n] end\n'
        for p in sorted((target/'src').glob('*.lua')):
            if p.stem not in ('Interface','Display','Main.client','Service.server'):
                prefix+='modules["'+p.stem+'"]=function()\n'+p.read_text()+'\nend\n'
        data=prefix+data
    f.write_text(data)
    subprocess.run([vm,f],check=True)
