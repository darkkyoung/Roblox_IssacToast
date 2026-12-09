-- Compiled with production modules + transforms deserialized from the built place.
local total=0
local function test(label,fn)
    local ok,msg=pcall(fn)
    assert(ok,label..": "..tostring(msg))
    total+=1
    print("PASS "..label)
end
local function reject(fn)
    local ok=pcall(fn)
    assert(not ok,"expected rejection")
end
local function fakeWorld()
    local function node()
        return {FindFirstChild=function(self,key) return self[key] end}
    end
    local world=node()
    for path,data in pairs(geometry) do
        local child=world
        for name in string.gmatch(path,"[^/]+") do
            child[name]=child[name] or node()
            child=child[name]
        end
        child.Anchored=true
        child.IsA=function(_,kind) return kind=="BasePart" end
        child.Position={X=data[2][1],Y=data[2][2],Z=data[2][3]}
        child.Size={X=data[3][1],Y=data[3][2],Z=data[3][3]}
        child.CFrame={GetComponents=function() return unpack(data[2]) end}
    end
    return world
end
local function setup(deps,world,realTransport)
    local seats,errors={},{}
    local count=0
    local function uid() count+=1;return "match"..count end
    local transport=realTransport or {
        enter=function(actor,room,seat) seats[actor]={room,seat} end,
        active=function(actor,room) return seats[actor] and seats[actor][1]==room end,
        back=function(actor) seats[actor]=nil end,remove=function(actor) seats[actor]=nil end,
    }
    local function report(e) table.insert(errors,e) end
    local room,net,parts=D.Bootstrap(deps or D,world or fakeWorld(),{FindFirstChild=function() return nil end},
        function(class) return {ClassName=class} end,transport,uid,report)
    local seq,time=0,0
    local function request(actor,action,key,order)
        seq+=1
        local s=room.view(actor)
        local version=""
        if s.versions then version=D.Interaction.version(s.objects,s.versions,actor,key)
        elseif s.room then version=tostring(s.rooms[s.room].revision) end
        return {id=seq,action=action,match=s.matchId or "",target=key or "",order=order or "",version=version}
    end
    local function advance(t)
        assert(t>=time)
        time=t
        room.tick(t)
    end
    local function run(actor,req) return room.request(actor,req,time) end
    local function act(actor,action,key,order)
        local ok,msg=run(actor,request(actor,action,key,order))
        assert(ok,actor.." "..action.." "..tostring(key).." "..tostring(msg))
    end
    local function join(actor,id)
        room.join(actor,time)
        act(actor,"Join",id)
    end
    local function start(n,id)
        for i=1,n do join(tostring(i),id) end
        if n==4 then advance(time+5) else act("1","Start",id) end
    end
    return {room=room,net=net,parts=parts,view=room.view,seats=seats,errors=errors,run=run,req=request,act=act,
        start=start,join=join,advance=advance,wait=function(dt) advance(time+dt) end,
        remove=function(id) room.remove(id,time) end,now=function() return time end}
end
local slot="GrillA/Slot01"
local function take(g,a,key)
    g.act(a,"Take",(key=="SweetSauce" and "SauceBin_" or "IngredientBin_")..key)
end
local function coat(g,actor,key)
    g.act(actor,"Take","GreaserRack");g.act(actor,"Grease",key);g.act(actor,"ReturnTool","GreaserRack")
end
local function mount(g,actor,key)
    g.act(actor,"Take","MoldRack");g.act(actor,"Mount",key)
end
local function freeMold(g,actor,key)
    g.act(actor,"Unmold",key);g.act(actor,"ReturnTool","MoldRack")
end
local function denied(g,actor,action,target,order)
    assert(not g.run(actor,g.req(actor,action,target,order)),action)
end
local function prepare(g,n,wrong)
    local b,c,d=tostring(math.min(n,2)),tostring(math.min(n,3)),tostring(n)
    local function grill(i) return "GrillA/Slot0"..i end
    g.act("1","Take","GreaserRack");g.act("1","Grease",grill(1));g.act("1","Grease",grill(2));g.act("1","ReturnTool","GreaserRack")
    mount(g,"1",grill(4));g.wait(1)
    for i,key in ipairs({"Bread","Bread","Ham","CornEgg"}) do
        take(g,"1",key)
        g.act("1",key=="CornEgg" and "Pour" or "Place",grill(i))
    end
    g.wait(3)
    for i=1,3 do g.act("1","Flip",grill(i)) end
    g.wait(2)
    freeMold(g,"1",grill(4));g.act("1","Flip",grill(4))
    g.wait(1)
    for i=1,3 do
        g.act(b,"Pick",grill(i))
        if i==2 then
            -- Pause the top slice off heat by holding it last instead.
            g.act(b,"Place",grill(2))
        else g.act(b,"Stack","PrepA") end
    end
    g.act(b,"Pick",grill(2))
    -- Solo can hold only one: park top on a separate plate by scheduling egg first
    -- in the solo fixture below. This fixture exercises a team handoff.
    assert(n>=2)
    g.wait(4)
    local other=if c==b then "1" else c
    g.act(other,"Pick",grill(4))
    g.act(other,"Stack","PrepA")
    for _,key in ipairs({"Cheddar","SweetSauce"}) do
        take(g,other,key)
        g.act(other,if key=="SweetSauce" then "ApplySauce" else "Stack","PrepA")
    end
    if wrong then take(g,other,"SweetSauce");g.act(other,"ApplySauce","PrepA") end
    g.act(b,"Stack","PrepA")
    g.act(c,"Pick","PrepA")
    g.act(c,"Rest","WrapStation")
    g.act(c,"Wrap","WrapStation")
    g.act(d,"Pick","WrapStation")
    return d
end
local function solo(g,wrong)
    for _,id in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce","Bread"}) do
        if wrong and id=="Cheddar" then continue end
        if id=="Bread" then coat(g,"1",slot) elseif id=="CornEgg" then mount(g,"1",slot) end
        take(g,"1",id)
        local def=D.Catalog.new().ingredient(id)
        if def.seconds then
            g.act("1",id=="CornEgg" and "Pour" or "Place",slot)
            g.wait(def.seconds)
            if id=="CornEgg" then freeMold(g,"1",slot) end
            g.act("1","Flip",slot)
            g.wait(def.seconds)
            g.act("1","Pick",slot)
        end
        g.act("1",if id=="SweetSauce" then "ApplySauce" else "Stack","PrepA")
        g.wait(.4)
    end
    g.act("1","Pick","PrepA")
    denied(g,"1","Serve","ServeStation",g.view("1").orders[1].orderId)
    g.act("1","Rest","WrapStation")
    g.act("1","Wrap","WrapStation")
    g.act("1","Pick","WrapStation")
end

test("production Bootstrap, all XML markers & remotes (API doubles)",function()
    local g=setup()
    assert(g.parts==364 and g.net.ActionRequest.Parent.Name=="ToastNet")
    assert(g.net.StateSnapshot and g.net.ActionResult and g.view("1").phase=="Lobby")
end)
test("actual Main entry to READY, input adapter, free respawn and shutdown via API doubles",function()
    local function signal()
        local callbacks={}
        return {Connect=function(_,fn) table.insert(callbacks,fn) end,
            fire=function(...) for _,fn in ipairs(callbacks) do fn(...) end end}
    end
    local function folder()
        return {FindFirstChild=function(self,k) return self[k] end,GetChildren=function(self) return self.modules or {} end}
    end
    local storage=folder()
    storage.Toast=folder()
    storage.SetAttribute=function(self,k,v) self[k]=v end
    local server=folder()
    server.modules={}
    for k in pairs(D) do table.insert(server.modules,{Name=k,IsA=function() return true end}) end
    local world=fakeWorld()
    local clock=0
    local ws=folder()
    ws.GetServerTimeNow=function() return clock end
    ws.Blockout=world
    local players={PlayerAdded=signal(),PlayerRemoving=signal(),GetPlayers=function() return {} end}
    local services={Players=players,ReplicatedStorage=storage,HttpService={GenerateGUID=function() return "testId" end},
        RunService={IsStudio=function() return false end,Heartbeat=signal()},DataStoreService={GetDataStore=function() return {GetAsync=function() return {tutorialComplete=true} end} end}}
    local game={BindToClose=function() end,GetService=function(_,k) return services[k] end}
    local remotes,snapshot,feedback={},nil,nil
    local function create(class)
        local obj={ClassName=class}
        if class=="RemoteEvent" then
            obj.OnServerEvent=signal()
            obj.FireClient=function(self,_,first,ok)
                if self.Name=="StateSnapshot" then snapshot=first else feedback=ok end
            end
            table.insert(remotes,obj)
        end
        return obj
    end
    main(game,ws,{Parent=server},{new=create},function(m) return D[m.Name] end,{spawn=function(fn,...) fn(...) end},error)
    assert(storage.ToastBoot=="READY" and #remotes==3)
    local player={LoadCharacterAsync=function() end,UserId=12,CharacterAdded=signal(),CharacterRemoving=signal()}
    players.PlayerAdded.fire(player)
    local input=inputFactory({ActionRequest={FireServer=function(_,req) remotes[1].OnServerEvent.fire(player,req) end}},"12",D.Interaction)
    player.Character={FindFirstChild=function() return {Position=world.Lobby.easy.Position} end,
        FindFirstChildOfClass=function() return {Health=100} end,PivotTo=function() end}
    input(snapshot,"Join","easy")
    input(snapshot,"Start","easy")
    assert(snapshot.phase=="Playing")
    local function spawn()
        local char=folder()
        char.WaitForChild=char.FindFirstChild
        char.HumanoidRootPart={Position=world.easy.Spawn01.Position}
        char.FindFirstChildOfClass=function() return {Health=100,Died=signal()} end
        char.PivotTo=function(self,cf) self.pivot=cf end
        player.Character=char
        player.CharacterAdded.fire(char)
        assert(not char.HumanoidRootPart.Anchored and char.pivot==world.easy.Spawn01.CFrame)
    end
    spawn()
    player.Character.HumanoidRootPart.Position=world.easy.WrapStation.Position
    input(snapshot,"Take","IngredientBin_Bread")
    assert(not feedback and not snapshot.objects["hand:12"])
    player.Character.HumanoidRootPart.Position=world.easy.IngredientBin_Bread.Position
    input(snapshot,"Take","IngredientBin_Bread")
    assert(feedback and snapshot.objects["hand:12"])
    player.CharacterRemoving.fire(player.Character);spawn()
    assert(not snapshot.objects["hand:12"])
    player.Character.HumanoidRootPart.Position=world.easy.IngredientBin_Ham.Position
    input(snapshot,"Take","IngredientBin_Ham")
    player.Character.HumanoidRootPart.Position=world.easy.GrillA.Slot01.Position
    input(snapshot,"Place",slot)
    assert(feedback and snapshot.objects[slot])
    clock=180;services.RunService.Heartbeat.fire(.2)
    assert(snapshot.phase=="Finished")
    players.PlayerRemoving.fire(player)
end)
test("client world callbacks to room actions: solo service and lobby return (UI doubles)",function()
    local g=setup()
    g.room.join("1",0)
    local buttons={}
    local function signal()
        local s={}
        s.Connect=function(_,fn) s.fire=fn end
        return s
    end
    local function obj(props)
        local t=props or {}
        t.WaitForChild=function(self,k) return self[k] end
        t.GetAttribute=function() return nil end
        return t
    end
    local function widget(parent)
        return {Parent=parent,AbsoluteSize={X=390,Y=740}}
    end
    local W={ink=1,steel=2,orange=3,paper=4,green=5,red=6,panel=widget,rect=function() end}
    function W.make(parent,_,props)
        props.Parent=parent
        props.Triggered=signal()
        return props
    end
    function W.text(parent,label,_,click)
        local w=widget(parent)
        w.Text=label
        w.press=click
        if click then table.insert(buttons,w) end
        return w
    end
    local heartbeat=signal()
    local snapshot,ack=signal(),signal()
    local net=obj({ActionResult={OnClientEvent=ack},StateSnapshot={OnClientEvent=snapshot}})
    net.ActionRequest={FireServer=function(_,req)
        local ok,msg=g.run("1",req)
        assert(ok,msg)
        ack.fire(req.id,ok,msg)
        snapshot.fire(g.view("1"))
    end}
    local player=obj({PlayerGui={},UserId=1,LocaleId="en-us"})
    local storage=obj({Toast=obj(table.clone(D)),ToastNet=net})
    local services={Players={LocalPlayer=player,GetPlayerByUserId=function() return player end},
        ReplicatedStorage=storage,UserInputService={TouchEnabled=false},RunService={Heartbeat=heartbeat,BindToRenderStep=function() end}}
    player.DisplayName="Demo"
    local world=obj({Lobby=obj({easy={},normal={},hard={}})})
    local function standin() return function() end end
    local function orders() return function() end end
    local use
    local function controller(_,_,_,inspect,perform)
        use=function(key,functionKey,ticket)
            local target=inspect(key,ticket)
            target.near=true
            perform(target,functionKey)
        end
        return {update=function() end}
    end
    local enterShop
    local modules=obj({Widgets=W,StreetView=function(_,_,_,_,join) enterShop=join;return function() end end,RecipeBook=function() return {icon=widget,update=function() end} end,OrderView=orders,CameraController=standin,KitchenView=function()
        return {refresh=function() end} end,WorkMotion={},FoodModels={},CustomerView={},WorldInput=controller,InputController=inputFactory})
    local function stub() return {} end
    client({GetService=function(_,k) return services[k] end},obj({Blockout=world,GetServerTimeNow=g.now}),
        {Parent=modules},function(v) return v end,{ScreenInsets={},ZIndexBehavior={},RenderPriority={Camera={Value=100}}},{new=stub,fromScale=stub,fromOffset=stub},{fromRGB=stub})
    local function tap(label)
        for _,w in ipairs(buttons) do
            local p=w
            while p and p.Visible~=false do p=p.Parent end
            if not p and w.Text==label then
                w.press()
                heartbeat.fire(.1)
                return
            end
        end
        error("Not visible: "..label)
    end
    enterShop("easy");tap("Start")
    for _,key in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce","Bread"}) do
        if key=="Bread" then use("GreaserRack");use(slot);use("GreaserRack")
        elseif key=="CornEgg" then use("MoldRack");use(slot) end
        use((key=="SweetSauce" and "SauceBin_" or "IngredientBin_")..key)
        local seconds=D.Catalog.new().ingredient(key).seconds
        if seconds then
            use(slot)
            g.wait(seconds);if key=="CornEgg" then use(slot,true);use("MoldRack") end;use(slot)
            g.wait(seconds);use(slot,true)
        end
        use("PrepA")
        g.wait(.5)
    end
    use("PrepA",true);use("WrapStation")
    assert(g.view("1").objects.WrapStation.state=="Closed")
    use("WrapStation");use("WrapStation",true)
    use("ServeStation",false,g.view("1").orders[1].orderId)
    assert(g.view("1").stats.served==1)
    g.advance(180);snapshot.fire(g.view("1"));tap("Lobby   15s")
    assert(g.view("1").phase=="Lobby")
end)
test("boot rejects displaced grill, missing marker and wrong rotation",function()
    local w=fakeWorld()
    w.easy.GrillA.Slot01.Size.X=99
    reject(function() setup(nil,w) end)
    w=fakeWorld();w.hard.Entrance=nil
    reject(function() setup(nil,w) end)
    w=fakeWorld();w.normal.Exit.CFrame.GetComponents=function() return 0,2,-192,0,1,0,1,0,0,0,0,1 end
    reject(function() setup(nil,w) end)
end)
test("dual membership, non-host start and locked kitchen refused",function()
    local g=setup()
    g.join("1","easy");g.join("2","easy")
    denied(g,"1","Join","hard");denied(g,"2","Start","easy")
    g.act("1","Start","easy")
    g.room.join("3",0)
    denied(g,"3","Join","easy")
    assert(g.view("3").objects==nil)
end)
test("fifth refused, countdown cancels, host transfers and empty lane resets",function()
    local g=setup()
    for i=1,4 do g.join(tostring(i),"normal") end
    g.room.join("5",0);denied(g,"5","Join","normal")
    g.advance(4.99);assert(g.view("1").phase=="Lobby")
    g.remove("1");g.advance(6)
    assert(g.view("2").rooms.normal.phase=="Waiting" and g.view("2").players[1]=="2")
    g.act("2","Leave","normal");g.remove("3");g.remove("4")
    assert(g.view("5").rooms.normal.count==0)
end)
test("four seats depart exactly at five seconds",function()
    local g=setup()
    g.start(4,"easy")
    for i=1,4 do assert(g.seats[tostring(i)][2]==i and g.view(tostring(i)).round.start==5) end
end)
for _,difficulty in ipairs(D.Config.rooms) do
    for n=1,4 do
        test(difficulty.." / "..n.."P complete shared cook, score, finish, return",function()
            local g=setup()
            g.start(n,difficulty)
            local s=g.view("1")
            assert(s.round.cap==math.ceil(D.Config.levels[difficulty].cap*D.Config.sizes[n]))
            assert(s.round.target==math.ceil(D.Config.levels[difficulty].target*D.Config.sizes[n]))
            local actor="1"
            if n==1 then solo(g) else actor=prepare(g,n) end
            g.act(actor,"Serve","ServeStation",s.orders[1].orderId)
            for i=1,n do
                local a=g.view(tostring(i)).stats
                assert(a.served==1 and a.points>=130 and a.points<=150 and a.combo==1)
                assert(a.personal[actor].served==1 and a.personal[tostring(math.min(n,2))].cooked== (n==1 and 4 or 3))
            end
            g.advance(s.round.finish)
            assert(g.view(actor).phase=="Finished" and not next(g.view(actor).objects))
            denied(g,actor,"Take","IngredientBin_Ham")
            g.act(actor,"Return","")
            assert(g.view(actor).phase=="Lobby" and not g.seats[actor])
            g.wait(15)
            assert(not next(g.seats) and g.view(actor).rooms[difficulty].count==0)
        end)
    end
end
test("heat only on active face; held pause; raw and burnt assembly refused",function()
    local g=setup();g.start(1,"easy")
    coat(g,"1",slot);take(g,"1","Bread");denied(g,"1","Stack","PrepA")
    g.act("1","Place",slot);g.wait(2);g.act("1","Pick",slot);g.wait(30)
    local a,b=D.CookingRules.heat(g.view("1").objects["hand:1"],g.now())
    assert(a==2 and b==0)
    g.act("1","Place",slot);g.wait(1);g.act("1","Flip",slot);g.wait(6)
    g.act("1","Pick",slot);denied(g,"1","Stack","PrepA")
    g.act("1","Discard","Trash")
    assert(not next(g.view("1").objects))
end)
test("inclusive heat thresholds at epoch scale and 1 ms either side",function()
    local level=D.Config.levels.hard
    local def=D.Catalog.new().ingredient("Ham")
    local start=1796612345.4
    local item={heat={3,0},side=2,since=start}
    for _,row in ipairs({{2.999,"Cooking"},{3,"Ready"},{3.75,"Ready"},{3.751,"Burnt"}}) do
        assert(D.CookingRules.evaluate(item,start+row[1],def,level)==row[2])
    end
end)
test("same slot first writer wins; stale flip and concurrent pickup refused",function()
    local g=setup();g.start(2,"normal")
    coat(g,"1",slot);take(g,"1","Bread");take(g,"2","Ham")
    local first,second=g.req("1","Place",slot),g.req("2","Place",slot)
    assert(g.run("1",first) and not g.run("2",second))
    g.act("2","Discard","Trash")
    local a,b=g.req("1","Flip",slot),g.req("2","Flip",slot)
    assert(g.run("1",a) and not g.run("2",b))
    a,b=g.req("1","Pick",slot),g.req("2","Pick",slot)
    assert(g.run("2",b) and not g.run("1",a))
    assert(g.view("1").objects["hand:2"].heldBy=="2")
end)
test("session spoof, invalid station capability, forged NPC identity and replay rejected",function()
    local g=setup();g.start(1,"easy")
    g.join("2","hard");g.act("2","Start","hard")
    local req=g.req("1","Take","IngredientBin_Bread")
    req.match=g.view("2").matchId
    assert(not g.run("1",req))
    req=g.req("1","Take","IngredientBin_Bread");req.actor="NPC"
    assert(not g.run("1",req))
    denied(g,"1","Wrap",slot)
    req=g.req("1","Take","IngredientBin_Bread")
    assert(g.run("1",req) and not g.run("1",req))
    assert(not next(g.view("2").objects))
    g.seats["1"]=nil;denied(g,"1","Discard","Trash")
end)
test("input budget drops spam and refills; invalid field types rejected",function()
    local g=setup();g.start(1,"hard")
    local _,msg
    for i=1,20 do _,msg=g.run("1",g.req("1","Sync")) end
    assert(msg=="Rate")
    g.wait(1)
    assert(not g.run("1",false))
    local bad=g.req("1","Take","IngredientBin_Ham");bad.id=0/0
    assert(not g.run("1",bad))
    take(g,"1","Ham")
end)
test("duplicate sauce and missing cheese do not score; wrapped item can be discarded",function()
    for n=1,2 do
        local g=setup();g.start(n,"easy")
        if n==1 then solo(g,true) else prepare(g,n,true) end
        local id=tostring(n)
        denied(g,id,"Serve","ServeStation",g.view(id).orders[1].orderId)
        assert(g.view(id).stats.wrong==1 and g.view(id).stats.points==0)
        g.act(id,"Discard","Trash")
    end
end)
test("early closed sandwich can be cleared; stale clearing cannot destroy replacement",function()
    local g=setup();g.start(1,"easy")
    coat(g,"1",slot);take(g,"1","Bread");g.act("1","Place",slot);g.wait(3);g.act("1","Flip",slot)
    g.wait(3);g.act("1","Pick",slot);g.act("1","Stack","PrepA")
    local stale=g.req("1","Clear","PrepA")
    stale.id+=20
    take(g,"1","Cheddar");g.act("1","Stack","PrepA")
    local ok,reason=g.run("1",stale)
    assert(not ok and reason=="Stale" and #g.view("1").objects.PrepA.layers==2)
    local fresh=g.req("1","Clear","PrepA")
    fresh.id=stale.id+1
    assert(g.run("1",fresh) and not next(g.view("1").objects))
end)
test("deadline equality expires once; old ticket cannot steal replacement",function()
    local g=setup();g.start(1,"hard")
    local key=g.view("1").orders[1].orderId
    solo(g);g.advance(45)
    denied(g,"1","Serve","ServeStation",key)
    assert(g.view("1").stats.expired==1 and g.view("1").objects["hand:1"])
    g.act("1","Serve","ServeStation",g.view("1").orders[1].orderId)
    assert(g.view("1").stats.served==1)
end)
test("round boundary rejects queued submission, freezes final score",function()
    local g=setup();g.start(1,"easy");solo(g)
    g.advance(160)
    local key=g.view("1").orders[1].orderId
    local req=g.req("1","Serve","ServeStation",key)
    g.advance(180);assert(not g.run("1",req))
    local stats=g.view("1").stats
    g.wait(3);assert(g.view("1").stats.expired==stats.expired and stats.served==0)
end)
test("disconnect disposes held item and leaves party scaling fixed; last exit frees room",function()
    local g=setup();g.start(2,"easy")
    take(g,"2","Ham");g.remove("2")
    local s=g.view("1")
    assert(not next(s.objects) and s.leaver and s.round.partySize==2)
    g.remove("1");g.join("3","easy");g.act("3","Start","easy")
    assert(g.view("3").matchId~=s.matchId and not next(g.view("3").objects))
end)
test("different customers with identical menu; only selected order served",function()
    local g=setup();g.start(4,"hard")
    local actor=prepare(g,4)
    g.wait(1)
    local a,b=unpack(g.view(actor).orders)
    assert(a.customerId~=b.customerId and a.recipeId==b.recipeId)
    g.act(actor,"Serve","ServeStation",b.orderId)
    assert(g.view("1").orders[1].orderId==a.orderId and #g.view("1").orders==1)
end)
test("two completed sandwiches racing one order commit exactly once",function()
    local g=setup();g.start(2,"normal")
    local key=g.view("1").orders[1].orderId
    prepare(g,2);solo(g)
    local a,b=g.req("1","Serve","ServeStation",key),g.req("2","Serve","ServeStation",key)
    assert(g.run("1",a) and not g.run("2",b))
    local s=g.view("1")
    assert(s.stats.served==1 and s.objects["hand:2"] and not s.objects["hand:1"])
end)
test("test-only incident subscriber: post-commit once, errors isolated, OFF parity and cleanup",function()
    local calls,failures=0,0
    local function fixture(enabled)
        local deps=table.clone(D)
        deps.Config=table.clone(D.Config)
        deps.Config.enabledIncidentIds=enabled and {"test"} or {}
        deps.install=function(_,_,_,incidents)
            incidents.register("test",function(subscribe)
                subscribe("OrderServed",function(e)
                    assert(e.payload.customerId and e.revision>1 and e.serverTime>0 and e.eventId)
                    calls+=1
                end)
                subscribe("OrderServed",function() error("deliberate observer error") end)
            end)
        end
        local g=setup(deps);g.start(1,"easy")
        local order=g.view("1").orders[1].orderId
        denied(g,"1","Serve","ServeStation",order)
        solo(g)
        local req=g.req("1","Serve","ServeStation",order)
        assert(g.run("1",req) and not g.run("1",req))
        denied(g,"1","Serve","ServeStation",order)
        failures+=#g.errors
        return g.view("1").stats.points
    end
    assert(fixture(true)==fixture(false) and calls==1 and failures==1)
    assert(#D.Config.enabledIncidentIds==0)
    local events=D.DomainEvents("t",error)
    local off=events.subscribe("test",function() end)
    off();assert(events.empty())
    events.subscribe("test",function() end);events.close();assert(events.empty())
end)
test("two live matches isolate items, scores, event subscriptions; close releases all",function()
    local deps=table.clone(D)
    local seen={}
    deps.Config=table.clone(D.Config);deps.Config.enabledIncidentIds={"audit"}
    deps.install=function(_,_,_,registry)
        registry.register("audit",function(subscribe)
            subscribe("OrderServed",function(e) table.insert(seen,e.matchId) end)
        end)
    end
    local g=setup(deps);g.start(1,"normal")
    g.join("2","easy");g.act("2","Start","easy")
    solo(g)
    local s=g.view("1")
    denied(g,"1","Serve","ServeStation",g.view("2").orders[1].orderId)
    g.act("1","Serve","ServeStation",s.orders[1].orderId)
    assert(#seen==1 and seen[1]==s.matchId and g.view("2").stats.points==0)
    local m=D.MatchContext(deps,"cleanup","easy",{"1"},0,error)
    assert(not m.empty());m.leave("1",1);assert(m.empty() and m.snapshot().phase=="Closed")
    m.tick(50);assert(#m.snapshot().orders==0)
    m=D.MatchContext(deps,"done","easy",{"1"},0,error)
    m.tick(180);assert(m.empty())
end)
test("recipe, station, action extension without changing rules; duplicate and missing references rejected",function()
    local deps=table.clone(D)
    deps.Config=table.clone(D.Config);deps.Config.menuPool={"test_toast"}
    local called=0
    deps.install=function(catalog,stations,router)
        catalog.register("test_toast",{Bread=2,Ham=1,SweetSauce=1,CornEgg=1},115)
        reject(function() catalog.register("test_toast",{Bread=2},1) end)
        reject(function() catalog.register("bad",{Bread=2,Missing=1},1) end)
        stations.register("TestStation","test",{Probe=true},{"TestStation"})
        reject(function() stations.register("TestStation","test",{Probe=true},{"Test2"}) end)
        reject(function() stations.register("Bad","test",{Probe=true},{"Trash"}) end)
        router.register("Probe",function(req) return req.order=="" end,function() called+=1;return true,"" end)
        reject(function() router.register("Probe",print,print) end)
    end
    local g=setup(deps);g.start(1,"easy")
    g.act("1","Probe","TestStation")
    solo(g,true)
    g.act("1","Serve","ServeStation",g.view("1").orders[1].orderId)
    assert(g.view("1").stats.points>=145 and called==1)
    local invalid=table.clone(D)
    invalid.install=function(_,reg) reg.register("Test","test",{Unregistered=true},{"Unused"}) end
    reject(function() D.MatchContext(invalid,"bad","easy",{"1"},0,error) end)
    deps.Config.menuPool={"unknown"}
    reject(function() D.MatchContext(deps,"bad","easy",{"1"},0,error) end)
end)
test("HUD bounds for phone and desktop, KO/EN key parity",function()
    for _,size in ipairs({{320,520},{360,740},{568,250},{740,310},{1024,540},{1920,1000}}) do
        local l=D.Layout(unpack(size))
        assert(l.cardX+l.cardW<=size[1] and l.cardH>=44 and l.cardY+l.cardH<size[2]/2)
        assert(l.hintW<=size[1] and math.min(l.hintY,size[2]-108)>size[2]/2)
        assert(l.short and l.cardX>l.stats or not l.short and l.cardY>=27)
    end
    for k in pairs(D.Strings.ko) do assert(D.Strings.en[k]) end
    for k in pairs(D.Strings.en) do assert(D.Strings.ko[k]) end
end)
