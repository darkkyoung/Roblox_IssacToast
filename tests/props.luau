local P=require("../sandbox/shared/PropContract")
local Directory=require("../sandbox/server/Directory")
local Session=require("../sandbox/server/Session")
local D={Config=require("../src/shared/Config"),Catalog=require("../src/shared/Catalog"),Interaction=require("../src/shared/Interaction"),
    ActionRouter=require("../src/server/ActionRouter"),ItemService=require("../src/server/ItemService"),
    ScoreService=require("../src/server/ScoreService"),OrderService=require("../src/server/OrderService"),
    CustomerService=require("../src/server/CustomerService"),CookingRules=require("../src/shared/CookingRules"),
    AssemblyRules=require("../src/server/AssemblyRules")}
local count=0
local function test(n,fn) fn();count+=1;print("PASS "..n) end
local function vector(x,y,z)
    return setmetatable({X=x,Y=y,Z=z},{__mul=function(v,s) return vector(v.X*s,v.Y*s,v.Z*s) end})
end
local function make(d)
    local a=table.clone(d.attrs);local slots={}
    local m={Name="any name",GetAttribute=function(_,k) return a[k] end,SetAttribute=function(_,k,v) a[k]=v end,
        IsA=function(_,cls) return cls=="Model" end}
    m.PrimaryPart={IsDescendantOf=function(_,v) return v==m end}
    m.FindFirstChild=function(_,k) return if k=="Slots" then {GetChildren=function() return slots end} else nil end
    for k,pos in pairs(d.slots) do
        local part={Name=k,Anchored=true,CanQuery=true,Size=vector(1.74,.07,1.68),offset={pos[1]-d.pivot[1],pos[2],pos[3]-d.pivot[3]}}
        part.IsA=function(_,cls) return cls=="BasePart" end
        part.FindFirstChild=function(_,n) return n=="InteractionTarget" and {IsA=function(_,cls) return cls=="Attachment" end} end
        table.insert(slots,part)
    end
    function m:place(x,z,yaw)
        for _,s in ipairs(slots) do
            local c,sn=math.cos(yaw),math.sin(yaw);local o=s.offset
            local pos=vector(x+o[1]*c-o[3]*sn,o[2],z+o[1]*sn+o[3]*c);s.Position=pos
            s.CFrame={PointToObjectSpace=function(_,p)
                local dx,dz=p.X-pos.X,p.Z-pos.Z;return vector(dx*c+dz*sn,p.Y-pos.Y,-dx*sn+dz*c)
            end}
        end
    end
    m:place(d.pivot[1],d.pivot[3],0);return m
end
local function setup(n)
    local clock=1;local roots={};local cat=D.Catalog.new();local ss
    local dir=Directory(P,cat,function(k) ss.retire(k,clock) end)
    local models,defs={},{}
    for _,d in ipairs(fixture) do local m=make(d);models[d.attrs.StationId]=m;defs[d.attrs.StationId]=d;dir.add(m) end
    ss=Session(D,dir,"isolated",function() return clock end,function(a,key)
        local st=dir.get(key);return key=="SelfHand" or st and P.within(roots[a],st.part)
    end)
    local seq=0
    local function req(a,action,k,ord)
        seq+=1;local s=ss.view();return {id=seq,action=action,target=k,match=s.matchId,version=D.Interaction.version(s.objects,s.versions,a,k),order=ord or ""}
    end
    local function work(a,action,k,ord)
        local st=dir.get(k);if st then roots[a]=st.part.Position end
        clock+=.13
        local ok,why=ss.request(a,req(a,action,k,ord));assert(ok,action.." "..k..": "..tostring(why))
    end
    for i=1,n do assert(ss.join(tostring(i))) end
    return {s=ss,r=dir,m=models,d=defs,req=req,work=work,roots=roots,tick=function(t) clock+=t end}
end
local function k(st,i) return st..string.format("/Slot%02d",i or 1) end
test("17 tagged authored props and 29 slots register; duplicate author id, trusted cap and bad schema",function()
    local g=setup(1);local n=0;for _ in pairs(g.r.all()) do n+=1 end;assert(n==29)
    local clone=make(g.d.BreadDispenser);clone:SetAttribute("RuntimeId","BreadDispenser")
    local b=g.r.add(clone);assert(b.runtimeId=="BreadDispenser~2" and g.r.get(k(b.runtimeId)).part~=g.r.get(k("BreadDispenser")).part)
    local bad=make(g.d.BreadDispenser);bad:SetAttribute("Capabilities","Serve")
    assert(not pcall(g.r.add,bad))
    local changed=make(g.d.BreadDispenser);changed:SetAttribute("IngredientId","Ham")
    local c=g.r.add(changed);g.work("1","Take",k(c.runtimeId));assert(g.s.view().objects["hand:1"].definitionId=="Ham")
end)
test("translated/rotated griddle: reach follows current oriented surface; old position fails",function()
    local g=setup(1);local p=g.r.get(k("Griddle")).part;local old=p.Position
    g.m.Griddle:place(74,-29,math.pi*.5);local q=g.r.get(k("Griddle",2)).part.Position
    assert(math.abs((q.Z-p.Position.Z)-1.77)<.0001 and math.abs(q.X-p.Position.X)<.0001)
    g.work("1","Take",k("GreaserRack"));g.roots["1"]=old
    assert(not g.s.request("1",g.req("1","Grease",k("Griddle"))))
    -- Non-square target would give the opposite result if the rotated bounds were ignored.
    p.Size=vector(12,.07,1)
    assert(P.within(vector(p.Position.X,p.Position.Y,p.Position.Z+10),p))
    assert(not P.within(vector(p.Position.X+10,p.Position.Y,p.Position.Z),p))
    g.work("1","Grease",k("Griddle"));assert(g.s.view().coated[k("Griddle")])
end)
test("two cloned griddles and supply can run independently; removal recovers original IDs and stops heat",function()
    local g=setup(2);local hot=g.r.add(make(g.d.Griddle));local supply=g.r.add(make(g.d.HamDispenser))
    g.work("1","Take",k("HamDispenser"));g.work("2","Take",k(supply.runtimeId))
    g.work("1","Place",k("Griddle"));g.work("2","Place",k(hot.runtimeId))
    local before=g.s.view();local a,b=before.objects[k("Griddle")],before.objects[k(hot.runtimeId)]
    assert(a.itemId~=b.itemId);g.tick(3);g.r.remove(hot.model);g.s.restore()
    local after=g.s.view().objects;assert(after[k("TransferTable")].itemId==b.itemId and not after[k("TransferTable")].since and after[k("Griddle")].itemId==a.itemId)
    assert(g.r.add(hot.model).runtimeId~=hot.runtimeId)
end)
test("late join / fifth cook / reset / foreign match / replay / concurrent transfer",function()
    local g=setup(1);for i=2,4 do assert(g.s.join(tostring(i))) end;assert(not g.s.join("5"))
    local tray=k("TransferTable");g.work("1","Take",k("BreadDispenser"));g.work("1","Rest",tray)
    local id=g.s.view().objects[tray].itemId;g.roots["2"]=g.r.get(tray).part.Position;g.roots["3"]=g.roots["2"]
    local a,b=g.req("2","Pick",tray),g.req("3","Pick",tray)
    assert(g.s.request("2",a) and not g.s.request("3",b) and not g.s.request("2",a))
    assert(g.s.view().objects["hand:2"].itemId==id);local bad=g.req("2","DropHeld","SelfHand");bad.match="other"
    assert(not g.s.request("2",bad));g.s.reset("2");assert(not g.s.view().objects["hand:2"])
    g.s.leave("4");assert(g.s.join("5"))
end)
test("retiring a cold filled mold preserves the two original items without bypassing egg set time",function()
    local g=setup(1);local hot=k("Griddle");g.work("1","Take",k("MoldRack"));local mold=g.s.view().objects["hand:1"].itemId
    g.work("1","Mount",hot);g.work("1","Take",k("EggBatterDispenser"));local dose=g.s.view().objects["hand:1"].itemId
    g.work("1","Pour",hot);g.r.remove(g.m.Griddle);g.s.restore();local o=g.s.view().objects
    assert(o[k("TransferTable")].itemId==dose and o[k("TransferTable")].definitionId=="Batter")
    assert(o[k("TransferTable",2)].itemId==mold and not o[hot])
end)
for _,n in ipairs({1,2,4}) do test(n.." cooks: wrong-order recovery, two-sided heat, stack, sauce, wrap, score once and repeat untimed order",function()
    local g=setup(n);local base=k("Griddle");local b=tostring(math.min(2,n));local c=tostring(math.min(3,n));local d=tostring(n)
    local stack=if n==2 then k("PrepClone") elseif n==4 then base else k("AssemblyStation")
    if n==2 then local station=make(g.d.AssemblyStation);station:SetAttribute("StationId","PrepClone");g.r.add(station) end
    local work=g.work;local tray=k("TransferTable")
    local order=g.s.view().orders[1].orderId;g.tick(864000);assert(g.s.view().orders[1].orderId==order)
    work("1","Take",k("BreadDispenser"));local id=g.s.view().objects["hand:1"].itemId;work("1","Rest",tray)
    for step,food in ipairs({"Bread","Batter","Ham","Cheese","Sauce","Bread"}) do
        if n==4 and food=="Cheese" then continue end
        if food=="Bread" then
            work("1","Take",k("GreaserRack"));work("1","Grease",base)
            if g.s.view().objects[tray] then work("1","Pick",tray);assert(g.s.view().objects["hand:1"].itemId==id)
            else work("1","Take",k("BreadDispenser")) end
        elseif food=="Batter" then work("1","Take",k("MoldRack"));work("1","Mount",base);work("1","Take",k("EggBatterDispenser"))
        else work("1","Take",k(food.."Dispenser")) end
        local baked=food=="Batter" or food=="Bread" or food=="Ham"
        if baked then
            local sec=if food=="Batter" then 5 else 3
            work("1",if food=="Batter" then "Pour" else "Place",base);g.tick(sec)
            if food=="Batter" then work(b,"Unmold",base);work(b,"DropHeld","SelfHand") end
            work(b,"Flip",base);g.tick(sec)
            if n==4 and step==1 then
                -- Start the insulated stack on a hot slice; the second slot keeps cooking independently.
                work(c,"Take",k("CheeseDispenser"));work(c,"Stack",stack)
                assert(not g.s.view().objects[stack].since);base=k("Griddle",2);continue
            end
            work(c,"Pick",base)
        end
        work(if baked then c else "1",if food=="Sauce" then "ApplySauce" else "Stack",stack)
    end
    work(d,"Pick",stack);work(d,"Rest",k("WrappingStation"));work(d,"Wrap",k("WrappingStation"));work(d,"Pick",k("WrappingStation"))
    local target=k(if n==4 then "CustomerHandoff" else "ServingCounter");work(d,"Serve",target,order)
    local s=g.s.view();assert(s.stats.points>0 and s.stats.served==1 and s.orders[1].orderId~=order and not next(s.objects))
    assert(not g.s.request(d,g.req(d,"Serve",target,order)) and g.s.view().stats.points==s.stats.points)
end) end
local function signal()
    local listeners={}
    return {Connect=function(_,f) listeners[f]=true;return {Disconnect=function() listeners[f]=nil end} end,
        fire=function(...) for f in pairs(listeners) do f(...) end end}
end
test("actual sandbox server entry: Studio-only boot, 17 tags, join, first order, reach rejection and cloned supply",function()
    local clock=0
    local world={GetServerTimeNow=function() return clock end,DescendantAdded=signal(),DescendantRemoving=signal()}
    local found={};local fixtures={}
    for _,f in ipairs(fixture) do local m=make(f);fixtures[f.attrs.StationId]=f
        m.IsDescendantOf=function(_,parent) return parent==world end
        local slots=m:FindFirstChild("Slots"):GetChildren()
        for _,p in ipairs(slots) do p.IsDescendantOf=m.IsDescendantOf end
        table.insert(found,m)
    end
    local added,removed=signal(),signal()
    local tags={GetTagged=function() return found end,GetInstanceAddedSignal=function() return added end,GetInstanceRemovedSignal=function() return removed end}
    local p={UserId=101,CharacterAdded=signal()}
    local ps={GetPlayers=function() return {p} end,PlayerAdded=signal(),PlayerRemoving=signal(),GetPlayerByUserId=function(_,id) return id==101 and p end}
    local root={Position=vector(0,3,0)}
    local run={IsStudio=function() return true end,Heartbeat=signal()}
    local function mods()
        local list={};for name,v in pairs(D) do table.insert(list,{Name=name,value=v,IsA=function(_,cls) return cls=="ModuleScript" end}) end
        return {GetChildren=function() return list end}
    end
    local rs={PropContract=P,ToastRules=mods()}
    local services={ReplicatedStorage=rs,Players=ps,RunService=run,CollectionService=tags,HttpService={GenerateGUID=function() return "SERVER" end}}
    local game={GetService=function(_,k) return services[k] end};local made={};local data,result
    local instance={new=function(cls)
        local i={OnServerEvent=signal(),FireAllClients=function(_,s) data=s end,FireClient=function(_,_,ok) result=ok end}
        table.insert(made,i);return i
    end}
    startServer(game,world,{Parent={Directory=Directory,Session=Session,Core={GetChildren=function() return {} end}}},
        function(v) return type(v)=="table" and v.value or v end,instance,{defer=function(f,...) f(...) end},error)
    local events={};for _,v in ipairs(made) do events[v.Name]=v end
    assert(events.ToastSandboxNet.Parent==rs)
    clock=1;run.Heartbeat.fire(.3);assert(data.orders[1].recipeId=="ham_cheese" and data.phase=="Playing")
    p.Character={FindFirstChild=function() return root end,FindFirstChildOfClass=function() return {Health=100} end}
    local m=make(fixtures.HamDispenser);m.IsDescendantOf=function() return true end;m:place(111,0,0)
    local part=m:FindFirstChild("Slots"):GetChildren()[1];part.IsDescendantOf=m.IsDescendantOf
    added.fire(m);assert(m:GetAttribute("RuntimeId")=="HamDispenser~2")
    local k=m:GetAttribute("RuntimeId").."/Slot01"
    local rq={match="SERVER",id=1,target=k,order="",action="Take",version=D.Interaction.version(data.objects,data.versions,"101",k)}
    events.ActionRequest.OnServerEvent.fire(p,rq);assert(result==false)
    root.Position=part.Position;rq.id=2;events.ActionRequest.OnServerEvent.fire(p,rq)
    assert(result==true and data.objects["hand:101"].definitionId=="Ham")
    removed.fire(m);assert(not m:GetAttribute("RuntimeId"))
    ps.PlayerRemoving.fire(p);clock=2;run.Heartbeat.fire(.3);assert(not next(data.objects))
    run.IsStudio=function() return false end;local warned=false
    startServer(game,nil,nil,nil,nil,nil,function() warned=true end);assert(warned)
end)
test("client discovery suppresses ambiguous replicated clone ids and tracks renamed/reparented models",function()
    local world={};local d
    for _,f in ipairs(fixture) do if f.attrs.StationId=="BreadDispenser" then d=f end end
    local function clientProp()
        local m=make(d);local attr=signal();m.IsDescendantOf=function() return true end
        m.GetAttributeChangedSignal=function() return attr end;m.AncestryChanged=signal();m.DescendantAdded=signal();m.DescendantRemoving=signal()
        m:SetAttribute("RuntimeId","BreadDispenser");return m,attr
    end
    local a=clientProp();local add,rem=signal(),signal()
    local idx=clientIndex(world)({GetTagged=function() return {a} end,GetInstanceAddedSignal=function() return add end,
        GetInstanceRemovedSignal=function() return rem end},P,D.Catalog.new())
    idx.update();local key=k("BreadDispenser");assert(idx.parts[key])
    local b,attr=clientProp();add.fire(b);idx.update();assert(not idx.parts[key])
    b:SetAttribute("RuntimeId","BreadDispenser~2");b.Name="My custom bread";attr.fire();idx.update()
    assert(idx.desc[key].model==a and idx.desc[k("BreadDispenser~2")].model==b)
    rem.fire(a);idx.update();assert(not idx.parts[key] and idx.parts[k("BreadDispenser~2")])
end)
print(count.." sandbox Luau groups passed (not Studio)")
