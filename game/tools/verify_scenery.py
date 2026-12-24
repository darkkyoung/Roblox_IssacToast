"""Replay the shipped Scenery and Griddles on all XML parts. Python 3.10+, Luau."""
from collections import Counter
from pathlib import Path
from xml.etree import ElementTree as ET
import subprocess,sys,tempfile
root=Path(__file__).resolve().parents[1]
before=Path(sys.argv[1])
after=root/'build/ToastRush-v0.8.0-p2.rbxlx'
vm=sys.argv[2] if len(sys.argv)>2 else 'luau'
def name(item):return item.find('Properties/*[@name="Name"]').text
def rooms(file):
    tree=ET.parse(file)
    byname={name(m):m for m in tree.iter('Item') if m.get('class')=='Model'}
    return [byname[k] for k in ('Shop','Team2','Team3','Team4')],tree
def prop(p,k):return p.find('Properties/*[@name="'+k+'"]').text
def signature(p):
    # Include lights, rotation, material, shape and all collision flags. Only translations vary.
    def fields(node):
        return tuple((v.get('name'),tuple(float(x.text) for x in v)[3:] if v.tag=='CoordinateFrame'
                      else (v.text or '').strip() or tuple(x.text for x in v)) for v in node.find('Properties')
                     if v.get('name')!='Name'),tuple((c.get('class'),fields(c)) for c in node.findall('Item'))
    return fields(p)
def parts(room):
    for g in room.findall('Item'):
        for p in g.findall('Item'):
            assert p.get('class')=='Part'
            x,y,z=[float(t.text) for t in p.find('Properties/CoordinateFrame')][:3]
            yield name(g),name(p),p,x,y,z
catalog={}
def sig(p):return catalog.setdefault(signature(p),len(catalog))
def key(n,i,x,y,z):return n,i,round(x,5),round(y,5),round(z,5)
old,_=rooms(before)
new,tree=rooms(after)
wanted=Counter()
for n,room in enumerate(old,1):
    for g,k,p,x,y,z in parts(room):
        if (g=='Griddle' or g.startswith('Grill')) and k.split('_')[0] in ('Burner','HotPlate','Skirt','SkirtEdge','GreaseTrap','Trough','Rim','Corner'):continue
        wanted[key(n,sig(p),x,y,z)]+=1
src={name(m):prop(m,'Source') for m in tree.iter('Item') if m.get('class')=='ModuleScript'}
mock=(root/'tests/client.txt').read_text()
lua=mock[mock.index('local now=1200'):mock.index('local workspace=')]+'''
function N:SetAttribute(k,v) self[k]=v end
function N:GetAttribute(k) return self[k] end
function N:Clone()
    local q=Instance.new(self.ClassName)
    q.Name=self.Name;q.CFrame=self.CFrame;q.sig=self.sig;q.CanCollide=self.CanCollide
    for _,c in ipairs(self:GetChildren()) do c:Clone().Parent=q end
    return q
end
function N:PivotTo(p)
    local delta=p.Position-self:GetPivot().Position
    for _,c in ipairs(self:GetDescendants()) do
        if c:IsA("BasePart") then c.CFrame=c.CFrame+delta end
    end
    self.WorldPivot=p
end
local function folder(n,d) return add(d,"Model",n) end
local rs,venues,world,street=folder("rs"),folder("venues"),folder("workspace"),folder("street")
local shop=folder("Shop",world)
local room,group
local function part(k,id,x,y,z,col)
    local p=add(group,"Part",k)
    p.CFrame=CFrame.new(x,y,z)
    p.sig=id;p.CanCollide=col;p.CanTouch=false;p.CanQuery=col
end
'''
for module in ('Scenery','Griddles','Layout'):
    lua+='local '+module+'=(function()\n'+src[module]+'\nend)()\n'
lua+='Layout.setup({ingredients={}})\n'
lines=[]
for n,room in enumerate(new,1):
    lines.append('room=shop' if n==1 else f'room=folder("Team{n}",venues)')
    for group in room.findall('Item'):
        lines.append('group=folder("'+name(group)+'",room)')
        for p in group.findall('Item'):
            x,y,z=[float(t.text) for t in p.find('Properties/CoordinateFrame')][:3]
            c=prop(p,'CanCollide')
            assert prop(p,'CanQuery')==c and prop(p,'CanTouch')=='false'
            lines.append(f'part("{name(p)}",{sig(p)},{x},{y},{z},{c})')
lua+='\n'.join(lines)+'''
Scenery.publish(shop,venues,rs)
local render=Scenery.new(Scenery.ready(rs),Layout,Griddles,street,world,function() end)
for n=1,4 do
    local shell=n==1 and shop or venues:FindFirstChild("Team"..n)
    local function record(m,base)
        local count=0
        for _,p in ipairs(m:GetDescendants()) do
            if p.sig then
                assert(p.CanCollide==(m==shell))
                local v=p.CFrame.Position
                print("P",n,p.sig,v.X-base,v.Y,v.Z)
                count+=1
            end
        end
        return count
    end
    local count=record(shell,0)
    local packet={phase="play",state={players=n,base=130,level=1}}
    render(packet)
    local scene=world.LocalCafe
    assert(scene:FindFirstChild("FrontSignPlate",true))
    assert((scene:FindFirstChild("KitchenSignPlate",true)~=nil)==(n==1))
    render({phase="home"})
    assert(street.Parent==world)
    packet.state.base=610
    for _,tier in ipairs({2,3,1}) do
        packet.state.level=tier
        render(packet)
        local plates=0
        for _,p in ipairs(scene:GetDescendants()) do
            if p.Name=="HotPlate" then
                plates+=1
                assert(p.CFrame.Position.X>600)
            end
        end
        assert(scene==world.LocalCafe and plates==n)
    end
    print("PASS",n,"player room",count,"colliders",record(scene,610),"decor")
end
'''
with tempfile.TemporaryDirectory(dir=root) as tmp:
    f=Path(tmp)/'scene.luau';f.write_text(lua)
    rows=subprocess.check_output([vm,f],text=True)
found=Counter()
for line in rows.splitlines():
    if line.startswith('P\t'):
        _,n,i,x,y,z=line.split()
        found[key(int(n),int(i),float(x),float(y),float(z))]+=1
    else:print(line)
assert wanted==found,(list((wanted-found).items())[:4],list((found-wanted).items())[:4])
print('PASS',sum(found.values()),'translated static parts (excluding replaceable cook surfaces) incl. color, lights, shape, flags and rotation')

# Populate the client double with actual Art child names for the layer budget test.
source=(root/'tests/client.txt').read_text()
source=source[:source.index('local function loadInterface')]
names=[]
art=next(a for a in tree.iter('Item') if a.get('class')=='Folder' and name(a)=='Art')
for m in art.findall('Item'):
    for p in m.findall('Item'):
        names.append('add(bank.'+name(m)+',"Part","'+name(p)+'")')
source=source.replace('local remote={','\n'.join(names)+'\nlocal remote={')
source=source.replace('-- INSERT DISPLAY HERE',src['Display']).replace('-- INSERT GRIDDLES HERE',src['Griddles']).replace('-- INSERT SCENERY HERE',src['Scenery'])
source+='''
local v=RS.Display.new()
v:reset(0,0)
local s=G.new(1,now,1)
for _,n in ipairs({8,24,4,0,8}) do
    for _,k in ipairs(G.ingredients) do s.bins[k]=n end
    v:update(s,now,"101")
    local original,compact=0,0
    for _,k in ipairs(G.ingredients) do
        local e=v.objects["Bin_"..k]
        if n==0 then assert(not e);continue end
        local full=bank:FindFirstChild(k=="Sauce" and "SauceBottle" or k)
        local copies=math.min(k=="Sauce" and 1 or 5,math.ceil(n/4))
        original+=copies*#full:GetChildren()
        for _,p in ipairs(e.model:GetDescendants()) do
            if p:IsA("Part") then compact+=1 end
        end
        if k~="Sauce" then
            assert(#e.pieces==copies and e.pieces[1].Name==k)
            for _,part in ipairs(full:GetChildren()) do assert(e.pieces[1]:FindFirstChild(part.Name)) end
            for i=2,copies do
                assert(e.pieces[i].Name=="Stock_"..k and #e.pieces[i]:GetChildren()<#full:GetChildren())
            end
        end
    end
    assert(n>4 and compact<original or n<=4 and compact==original)
    print("PASS bin stock",n,"p1",original,"p2",compact)
end
for i=1,50 do
    s.hands["101"]={kind="Bread",side=1,heat={0,0},id=i}
    v:update(s,now,"101")
    local leaf=assert(v.carry["101"].m:FindFirstChild("Bread"))
    assert(#leaf:GetChildren()==25)
    s.hands["101"]=nil
    v:update(s,now,"101")
    assert(not leaf.Parent)
    s.places.Hot_1={kind="Bread",side=1,heat={0,0},id=i+100}
    v:update(s,now,"101")
    assert(v.objects.Hot_1.model:FindFirstChild("Bread")==leaf)
    s.places.Hot_1=nil
    v:update(s,now,"101")
end
print("PASS 50 ingredient reuse cycles, full-detail hand and plate")
end
scenario(false)
'''
prefix='local modules,loaded={},{}\nlocal function require(k) local n=k:match("([^/]+)$"); if not loaded[n] then loaded[n]=assert(modules[n],n)() end; return loaded[n] end\n'
for module,content in src.items():
    if module not in ('Display','Interface','Scenery','Griddles'):
        prefix+='modules["'+module+'"]=function()\n'+content+'\nend\n'
with tempfile.TemporaryDirectory(dir=root) as tmp:
    f=Path(tmp)/'food.luau';f.write_text(prefix+source)
    subprocess.run([vm,f],check=True)
