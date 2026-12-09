-- These doubles execute projection/input code, not engine physics or pixels.
test("every live kitchen: 26 registered touch targets, matching capabilities and proximity",function()
    local w=fakeWorld()
    local stations=D.StationRegistry(D.Catalog.new())
    for _,room in ipairs(D.Config.rooms) do
        local n=0
        for key,p in pairs(D.Interaction.resolve(w[room])) do
            n+=1
            local d=D.Interaction.targets()[key]
            local station=stations.get(key)
            assert(station.type==d.kind and station.ingredient==d.ingredient)
            assert(D.Interaction.within(p.Position,p))
            assert(not D.Interaction.within(w.Lobby.Spawn.Position,p))
        end
        assert(n==26)
    end
    local pass=w.normal.ServeStation
    assert(D.Interaction.within({X=15,Y=3,Z=-196},pass))
    assert(not D.Interaction.within({X=15,Y=18,Z=-196},pass))
end)
test("free transport rejects cross-room, dead, missing, forged and distant interactions",function()
    local w=fakeWorld()
    local root={Position=w.easy.Trash.Position}
    local human={Health=100}
    local char={FindFirstChild=function() return root end,FindFirstChildOfClass=function() return human end,PivotTo=function() end}
    local players={a={Character=char}}
    local tr=D.LocalTransport(w,players,D.Interaction)
    tr.enter("a","easy",1)
    assert(root.Anchored==false and tr.active("a","easy","Trash"))
    for _,key in ipairs({"Floor","RestA","../../Lobby","GetChildren"}) do assert(not tr.active("a","easy",key)) end
    assert(not tr.active("a","hard","Trash") and not tr.active("b","easy","Trash"))
    root.Position=w.easy.WrapStation.Position
    assert(tr.active("a","easy","WrapStation"))
    human.Health=0
    assert(not tr.active("a","easy","WrapStation"))
    human.Health=100;tr.remove("a")
    assert(not tr.active("a","easy","WrapStation"))
end)
test("rest transfer preserves ID; same-slot race and item-only revision mismatch refused",function()
    local g=setup();g.start(2,"easy")
    take(g,"1","Ham")
    local before=g.view("1").objects["hand:1"]
    local bad=g.req("1","Rest","RestA")
    bad.version="1/0:0/0"
    assert(not g.run("1",bad))
    g.act("1","Rest","RestA")
    local a,b=g.req("1","Pick","RestA"),g.req("2","Pick","RestA")
    assert(g.run("2",b) and not g.run("1",a))
    local after=g.view("1").objects["hand:2"]
    assert(after.heldBy=="2" and after.itemId==before.itemId and after.revision==before.revision+2)
    denied(g,"1","Rest","RestB")
    g.act("2","Discard","Trash")
    assert(not next(g.view("2").objects))
end)
test("four cooks using real RoomService + LocalTransport, physical work points and one receipt (API doubles)",function()
    local w=fakeWorld()
    local players,roots={},{}
    for i=1,4 do
        local actor=tostring(i)
        local root={Position=w.Lobby.easy.Position}
        roots[actor]=root
        players[actor]={Character={PivotTo=function() end,FindFirstChild=function() return root end,
            FindFirstChildOfClass=function() return {Health=100} end}}
    end
    local g=setup(D,w,D.LocalTransport(w,players,D.Interaction))
    g.start(4,"easy")
    local at=D.Interaction.resolve(w.easy)
    local function approach(actor,key)
        local p=at[key].Position
        -- Front cook aisle, service aisle and bin side are actual walkable points.
        local x,z=p.X,w.easy.Spawn01.Position.Z-.6
        if key=="ServeStation" then z=p.Z+3.5 elseif key=="Trash" then x,z=p.X+2.2,p.Z end
        roots[actor].Position={X=x,Y=3,Z=z}
    end
    local function use(actor,action,key,ticket)
        approach(actor,key)
        g.act(actor,action,key,ticket)
    end
    for _,id in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce","Bread"}) do
        local seconds=D.Catalog.new().ingredient(id).seconds
        local bin=(id=="SweetSauce" and "SauceBin_" or "IngredientBin_")..id
        if seconds then
            if id=="Bread" then use("1","Take","GreaserRack");use("1","Grease",slot);use("1","ReturnTool","GreaserRack")
            elseif id=="CornEgg" then use("1","Take","MoldRack");use("1","Mount",slot) end
            use("1","Take",bin)
            approach("1","Trash");denied(g,"1","Place",slot)
            use("1",id=="CornEgg" and "Pour" or "Place",slot)
            g.wait(seconds);if id=="CornEgg" then use("1","Unmold",slot);use("1","ReturnTool","MoldRack") end;use("1","Flip",slot)
            g.wait(seconds);use("2","Pick",slot)
            use("2","Stack","PrepA")
        else
            use("3","Take",bin);use("3",if id=="SweetSauce" then "ApplySauce" else "Stack","PrepA")
        end
        g.wait(.5)
    end
    local ticket=g.view("1").orders[1].orderId
    use("4","Pick","PrepA");use("4","Rest","WrapStation");use("4","Wrap","WrapStation");use("4","Pick","WrapStation")
    approach("4","IngredientBin_Bread");denied(g,"4","Serve","ServeStation",ticket)
    use("4","Serve","ServeStation",ticket)
    denied(g,"4","Serve","ServeStation",ticket)
    for actor in pairs(players) do
        local s=g.view(actor)
        assert(s.stats.served==1 and not next(s.objects) and s.servedAt["1"]==ticket)
    end
end)
local function harness()
    local objects={}
    local node={}
    function node:GetChildren()
        local kids={}
        for _,p in ipairs(objects) do if p.Parent==self then table.insert(kids,p) end end
        return kids
    end
    function node:Destroy() self:ClearAllChildren();self.Parent=nil;self.dead=true end
    function node:ClearAllChildren() for _,p in ipairs(self:GetChildren()) do p:Destroy() end end
    function node:ScaleTo(n) self.scale=n end
    function node:PivotTo(cf) self.at=cf end
    function node:IsA(c) return self.class==c or c=="BasePart" and self.class=="Part" end
    function node:SetAttribute(k,v) self[k]=v end
    function node:GetAttribute(k) return self[k] end
    local function make(c)
        local obj=setmetatable({class=c},{__index=node})
        table.insert(objects,obj)
        return obj
    end
    local function find(name,parent)
        for _,obj in ipairs(objects) do
            if not obj.dead and obj.Name==name and (not parent or obj.Parent==parent) then return obj end
        end
    end
    local cf={}
    local function frame(x,y,z,angle)
        if type(x)=="table" then return frame(x.X,x.Y,x.Z) end
        return setmetatable({X=x or 0,Y=y or 0,Z=z or 0,angle=angle or 0},cf)
    end
    cf.__mul=function(a,b)
        if type(b)=="number" then return frame(a.X*b,a.Y*b,a.Z*b) end
        return frame(a.X+b.X,a.Y+b.Y,a.Z+b.Z,a.angle+b.angle)
    end
    cf.__add=cf.__mul
    cf.__index={LookVector={Y=0},Lerp=function(a,b,u) return a*(1-u)+b*u end}
    local CS={new=frame,Angles=function(x) return frame(0,0,0,x) end}
    local function rgb(r,g,b) return {r=r,g=g,b=b,Lerp=function(_,v) return v end} end
    local function signal() return {Connect=function(self,f) self.fire=f end} end
    local u={GetMouseLocation=function() return frame(321,222) end,MouseBehavior="Locked",MouseIconEnabled=false,TouchTap=signal(),InputBegan=signal(),GetFocusedTextBox=function() end}
    local game={GetService=function() return u end}
    local workspace=make("Workspace")
    local cam={CameraType="Custom",ViewportSize=frame(840,480),CFrame=frame(),FieldOfView=70}
    cam.CFrame.Position=frame()
    function cam:ViewportPointToRay(x,y)
        self.px,self.py=x,y
        return {Origin=frame(),Direction=frame(0,0,-1)}
    end
    workspace.CurrentCamera=cam
    local enum={PartType={Cylinder=1},Font={},HighlightDepthMode={},RaycastFilterType={},
        CameraMode={Classic="Classic"},CameraType={Custom="Custom",Scriptable="Scriptable"},MouseBehavior={Default="Free"},TextXAlignment={},ScrollingDirection={},UserInputType={MouseButton1=1},
        KeyCode={V=8,Q=2,E=3,One=4,Two=5,Three=6,Four=7,Five=8,Six=9}}
    local function module(loader)
        return loader(game,workspace,{new=make},enum,{new=frame},CS,{fromRGB=rgb},
            {fromScale=frame,fromOffset=frame},{new=function() return {} end},{new=frame},{new=frame})
    end
    local w=fakeWorld()
    local room=w.easy
    for path,data in pairs(geometry) do
        local p=w
        for name in path:gmatch("[^/]+") do p=p[name] end
        p.Position=frame(unpack(data[2]))
        p.CFrame=frame(p.Position)
        p.GetAttribute=node.GetAttribute
    end
    local hand={CFrame=frame(37,3,2)}
    local root={Position=room.GrillA.Slot01.Position}
    local player={CameraMode="Classic",Character={FindFirstChildOfClass=function() return {} end,
        FindFirstChild=function(_,name) return if name=="HumanoidRootPart" then root else hand end}}
    local players={LocalPlayer=player,GetPlayerByUserId=function() return player end,GetPlayers=function() return {player} end}
    local F=module(loadFoodModels)
    local v=module(loadKitchenView)(w,D.Catalog.new(),D.CookingRules,D.Config,D.Interaction,F,
        module(loadCustomerView),players,"1",function(k) return k end,module(loadWorkMotion))
    return {v=v,find=find,room=room,hand=hand,ws=workspace,input=u,players=players,frame=frame,module=module,F=F,world=w}
end
local function scene(g,h)
    local s=g.view("1")
    h.v.refresh(s,g.now(),s.orders and s.orders[1] and s.orders[1].orderId)
    h.v.animate(g.now());h.v.gestures(g.now())
    return s
end
test("project real food geometry, handoff, 180 degree flip, burn smoke and disposal (API doubles)",function()
    local g,h=setup(),harness();g.start(2,"easy");scene(g,h)
    local find=h.find
    assert(find("Crown").CanQuery and find("Corn") and find("Bottle") and find("Butter") and find("Sheet"))
    assert(h.v.lookup(find("Crown"))=="IngredientBin_Bread")
    assert(h.v.lookup(h.room.GrillA.Surface,h.room.GrillA.Slot01.Position)==slot)
    coat(g,"1",slot);scene(g,h);assert(find("MargarineCoat") and not find("MargarineCoat").CanQuery)
    take(g,"1","Bread")
    local id=scene(g,h).objects["hand:1"].itemId
    local held=find(id)
    assert(held.at.Z<0 and not find("Crown",held).CanQuery)
    g.act("1","Place",slot);scene(g,h)
    local hot=find(id)
    assert(not find("MargarineCoat"))
    assert(held.dead and h.v.lookup(find("Crust",hot))==slot)
    local a,b
    for _,p in ipairs(hot:GetChildren()) do
        if p.Name=="Crumb" then if p.CFrame.Y<0 then a=p else b=p end end
    end
    assert(a.Color.r==b.Color.r)
    g.wait(1);scene(g,h);assert(not find("MeltingButter",hot) and a.Color.g~=b.Color.g)
    g.wait(2);g.act("1","Flip",slot);scene(g,h)
    g.wait(.14);scene(g,h);assert(hot.at.angle>0 and hot.at.angle<math.pi)
    g.wait(.2);scene(g,h);assert(hot.at.angle==math.pi and a.Color.r==205)
    g.wait(6);scene(g,h);assert(b.Color.r==40 and a.Color.r==205)
    assert(hot.PrimaryPart:GetChildren()[2].Enabled)
    g.act("2","Pick",slot);scene(g,h)
    local peer=find(id)
    assert(hot.dead and peer.at.X==37)
    h.hand.CFrame=h.frame(40,3,2);h.v.animate(g.now());assert(peer.at.X==40)
    g.act("2","Discard","Trash");scene(g,h);assert(peer.dead and not find(id))
    g.advance(180);scene(g,h);assert(#find("ToastDisplay"):GetChildren()==0)
end)
test("stack layers, wrapping, receipt, customer departure and timeout without receipt (API doubles)",function()
    local g,h=setup(),harness();g.start(1,"easy")
    local o=scene(g,h).orders[1]
    local npc=h.find(o.customerId)
    local start=npc.at.X
    g.wait(3);scene(g,h)
    local key,_,ticket=h.v.lookup(h.find("Head",npc))
    assert(key=="ServeStation" and ticket==o.orderId and npc.at.X~=start)
    local last
    local act=g.act
    g.act=function(a,op,k,id)
        act(a,op,k,id)
        local s=scene(g,h)
        if op=="Stack" or op=="ApplySauce" then
            local m=h.find(s.objects[k].itemId)
            assert(not last or last.dead)
            last=m
            if s.objects[k].state=="Closed" then
                assert(h.find("Egg",m) and h.find("Ham",m) and h.find("Slice",m) and h.find("Drizzle",m))
                assert(h.find("Drizzle",m).CFrame.Y>h.find("Egg",m).CFrame.Y)
            end
        end
    end
    solo(g)
    local id=g.view("1").objects["hand:1"].itemId
    local wrap=h.find(id)
    assert(h.find("Sleeve",wrap) and not h.find("Crust",wrap))
    g.act("1","Serve","ServeStation",o.orderId)
    assert(wrap.dead and not h.find(id) and h.find("sandwich") and not h.find("Head",npc).CanQuery)
    g.wait(3);local nextOrder=scene(g,h).orders[1]
    assert(npc.dead and not h.find("sandwich"))
    g.advance(nextOrder.deadline);scene(g,h)
    assert(not h.find("sandwich"))
end)
test("mouse center, E, touch coordinates, ignored UI / multitouch, camera restore (API doubles)",function()
    local h=harness()
    local cam=h.ws.CurrentCamera
    local camera=h.module(loadCameraController)(h.players.LocalPlayer)
    camera(true);assert(h.players.LocalPlayer.CameraMaxZoomDistance==.5 and h.players.LocalPlayer.CameraMode=="Classic" and cam.CameraType=="Custom")
    camera(false);assert(h.players.LocalPlayer.CameraMode=="Classic" and cam.FieldOfView==70)
    local g=setup();g.start(1,"easy");scene(g,h)
    local count,alt=0,false
    h.ws.Raycast=function() return {Instance=h.room.GrillA.Slot01} end
    local controls=h.module(loadWorldInput)(h.v,h.players,D.Interaction,function(k) return {key=k} end,
        function(hit,secondary) assert(hit.near and hit.key==slot);count+=1;alt=secondary end,{blocked=function() return false end,reading=function() return false end,overBook=function() return false end})
    controls.update(true)
    h.input.InputBegan.fire({UserInputType=1},false)
    assert(count==1 and cam.px==321 and cam.py==222)
    h.input.InputBegan.fire({KeyCode=3},false);assert(count==2 and alt)
    h.input.InputBegan.fire({KeyCode=5},false);h.input.InputBegan.fire({KeyCode=2},false);assert(count==2)
    local tap=h.frame(30,46)
    h.input.TouchTap.fire({tap},false)
    assert(count==3 and not alt and cam.px==30 and cam.py==46)
    h.input.TouchTap.fire({tap},true);h.input.TouchTap.fire({tap,tap},false)
    h.input.InputBegan.fire({UserInputType=1},true)
    controls.update(false);h.input.TouchTap.fire({tap},false);assert(count==3)
end)
