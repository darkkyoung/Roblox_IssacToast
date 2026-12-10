test("fixed move / function contract across all four heat states and disabled hints",function()
    local intent=D.Interaction.intent
    local cat=D.Catalog.new()
    local bread,cheese,sauce=cat.ingredient("Bread"),cat.ingredient("Cheddar"),cat.ingredient("SweetSauce")
    local held={definitionId="Bread"}
    for _,stage in ipairs({"Raw","Cooking","Ready","Burnt"}) do
        local move,act=intent("grill",nil,{definitionId="Bread",stage=stage})
        assert(move=="Flip" and act=="Pick")
        assert(intent("grill",held,nil,bread,stage,nil,{coated=true})=="Place")
        assert((intent("prep",held,nil,bread,stage)=="Stack")==(stage=="Ready"))
    end
    assert(not intent("grill",held,nil,cheese))
    local move,act=intent("prep",{definitionId="SweetSauce"},{state="Open",layers={"Bread"}},sauce,"Ready")
    assert(move=="ApplySauce" and not act)
    move,act=intent("serve",{state="Closed"},nil,nil,nil,"o")
    assert(not move and not act)
    move,act=intent("trash",held)
    assert(move=="Discard" and not act)
end)
test("undercooked pickup and teammate re-placement preserve ID, paused heat and face",function()
    local g=setup();g.start(2,"normal")
    take(g,"1","Ham")
    local id=g.view("1").objects["hand:1"].itemId
    g.act("1","Place",slot);g.wait(1);g.act("1","Flip",slot);g.wait(.5)
    g.act("2","Pick",slot);g.wait(8);denied(g,"2","Stack","PrepA")
    local other="GrillB/Slot06"
    g.act("2","Place",other);g.wait(1)
    local obj=g.view("1").objects[other]
    local a,b=D.CookingRules.heat(obj,g.now())
    assert(obj.itemId==id and obj.side==2 and a==1 and b==1.5)
end)
local function baseSlice(g)
    coat(g,"1",slot);take(g,"1","Bread");g.act("1","Place",slot);g.wait(3);g.act("1","Flip",slot)
    g.wait(3);g.act("1","Pick",slot);g.act("1","Stack","PrepA")
end
test("sauce uses a single fresh dose; bad target, wrong action and stale repeat cannot consume",function()
    local g=setup();g.start(2,"easy");baseSlice(g)
    take(g,"2","Cheddar");denied(g,"2","ApplySauce","PrepA");g.act("2","Stack","PrepA")
    take(g,"1","SweetSauce")
    local id=g.view("1").objects["hand:1"].itemId
    denied(g,"1","Stack","PrepA");denied(g,"1","ApplySauce","PrepB")
    assert(g.view("2").objects["hand:1"].itemId==id)
    local a,b=g.req("1","ApplySauce","PrepA"),g.req("1","ApplySauce","PrepA")
    assert(g.run("1",a) and not g.run("1",b))
    local s=g.view("2").objects
    assert(not s["hand:1"] and #s.PrepA.layers==3 and s.PrepA.layers[3]=="SweetSauce")
    take(g,"1","SweetSauce");assert(g.view("2").objects["hand:1"].itemId~=id)
end)
test("wrap on table only; racing wraps, recovery and re-parking credit exactly once",function()
    local g=setup();g.start(2,"easy")
    take(g,"1","Ham");denied(g,"1","Rest","WrapStation");g.act("1","Discard","Trash")
    baseSlice(g);baseSlice(g);g.act("1","Pick","PrepA")
    local id=g.view("1").objects["hand:1"].itemId
    denied(g,"1","Wrap","WrapStation")
    g.act("1","Rest","WrapStation")
    local item=g.view("2").objects.WrapStation
    assert(item.itemId==id and item.state=="Closed")
    g.act("2","Pick","WrapStation");g.act("2","Rest","WrapStation")
    local a,b=g.req("1","Wrap","WrapStation"),g.req("2","Wrap","WrapStation")
    assert(g.run("2",b) and not g.run("1",a))
    g.act("1","Pick","WrapStation");g.act("1","Rest","WrapStation")
    denied(g,"1","Wrap","WrapStation")
    local s=g.view("1")
    assert(s.objects.WrapStation.itemId==id and s.objects.WrapStation.state=="Wrapped")
    assert(s.stats.personal["2"].wrapped==1 and s.stats.personal["1"].wrapped==0)
end)
test("catalog and recipe pages agree including future registration; guide order is advisory",function()
    local cat=D.Catalog.new()
    assert(#cat.ids()==1 and cat.ids()[1]=="ham_cheese")
    local guide=D.RecipeGuide(cat,"ham_cheese")
    assert(table.concat(guide.layers,",")=="Bread,CornEgg,Ham,Cheddar,SweetSauce,Bread")
    cat.register("fixture",{Bread=2,Ham=2,Cheddar=1},101)
    assert(#cat.ids()==2)
    for _,id in ipairs(cat.ids()) do
        local book=D.RecipeGuide(cat,id)
        local recipe=cat.recipe(id)
        local counts={}
        for _,k in ipairs(book.layers) do counts[k]=(counts[k] or 0)+1 end
        for _,row in ipairs(book.rows) do
            assert(row.count==recipe.ingredients[row.id] and row.seconds==cat.ingredient(row.id).seconds)
        end
        for k,n in pairs(recipe.ingredients) do assert(counts[k]==n) end
    end
    local g=setup();g.start(2,"easy")
    local actor=prepare(g,2) -- Ham before egg, unlike the recommendation.
    g.act(actor,"Serve","ServeStation",g.view(actor).orders[1].orderId)
    assert(g.view("1").stats.served==1)
end)

-- Run the production client, ray input, order strip, recipe sheet, view and camera
-- against an in-memory room. The ray hit and GUI geometry are supplied by the test.
local function rig(touch,training)
    local h,g=harness(),setup()
    g.room.join("1",0,training)
    local widgets={}
    local function signal()
        return {Connect=function(self,fn) self.fire=fn end}
    end
    local function obj(props)
        props.WaitForChild=function(self,k) return self[k] end
        props.GetAttribute=function() return nil end
        return props
    end
    local W={ink=1,steel=2,orange=3,paper=4,green=5,red=6}
    function W.make(parent,class,props)
        props.Parent=parent
        props.Triggered=signal();props.MouseClick=signal()
        props.class=class
        props.AbsoluteSize={X=390,Y=740}
        props.ClearAllChildren=function(self)
            for _,widget in ipairs(widgets) do if widget.Parent==self then widget.Visible=false end end
        end
        table.insert(widgets,props)
        return props
    end
    W.panel=function(parent) return W.make(parent,"Frame",{}) end
    W.text=function(parent,label,_,click)
        return W.make(parent,click and "TextButton" or "TextLabel",{Text=label,press=click})
    end
    W.rect=function(p,x,y,w,height) p.box={x,y,w,height} end
    local function widget(text)
        for i=#widgets,1,-1 do
            local v=widgets[i]
            if v.Text==text or v.Name==text then
                local p=v
                while p and p.Visible~=false and p.Enabled~=false do p=p.Parent end
                if not p then return v end
            end
        end
        return nil
    end
    local player=obj(h.players.LocalPlayer)
    player.UserId=1
    player.DisplayName="Guest"
    player.LocaleId="ko"
    player.PlayerGui={GetGuiObjectsAtPosition=function() return {} end}
    h.input.TouchEnabled=touch
    local heartbeat,snapshot,ack=signal(),signal(),signal()
    local sent={}
    local draws={}
    local net=obj({ActionResult={OnClientEvent=ack},StateSnapshot={OnClientEvent=snapshot}})
    local function sync() snapshot.fire(g.view("1")) end
    net.ActionRequest={FireServer=function(_,req)
        table.insert(sent,req)
        local ok,msg=g.run("1",req)
        assert(ok,msg);ack.fire(req.id,ok,msg);sync()
    end}
    local storage=obj({Toast=obj(table.clone(D)),ToastNet=net})
    local services={Players=h.players,ReplicatedStorage=storage,UserInputService=h.input,
        RunService={Heartbeat=heartbeat,BindToRenderStep=function(_,_,priority,fn) draws[priority]=fn end}}
    local modules=obj({Widgets=W,StreetView=h.module(loadStreetView),InputController=inputFactory,OrderView=h.module(loadOrderView),
        RecipeBook=h.module(loadRecipeBook),WorldInput=h.module(loadWorldInput),
        CameraController=h.module(loadCameraController),KitchenView=h.module(loadKitchenView),
        WorkMotion=h.module(loadWorkMotion),FoodModels=h.F,CustomerView=h.module(loadCustomerView)})
    local world=obj(h.world)
    obj(world.Lobby)
    local ws=obj(h.ws)
    ws.Blockout=world
    ws.GetServerTimeNow=g.now
    local ray
    ws.Raycast=function() return ray and {Instance=ray} end
    client({GetService=function(_,k) return services[k] end},ws,{Parent=modules},function(v) return v end,
        {ScreenInsets={},ZIndexBehavior={},RenderPriority={Camera={Value=100}}},
        {new=h.frame,fromScale=h.frame,fromOffset=h.frame},{fromRGB=h.frame})
    local function step(dt)
        g.wait(dt or .1);sync();heartbeat.fire(.1);draws[101]();draws[102]()
    end
    local function press(key)
        local b=assert(widget(key),"missing button "..key)
        b.press();step(.1)
    end
    local function aim(part)
        ray=part
        if ray then
            local pos=if part.KitchenKey=="ServeStation" then h.room.ServeStation.Position else part.Position
            player.Character:FindFirstChild("HumanoidRootPart").Position=pos
        end
        heartbeat.fire(.1)
    end
    local function click() h.input.InputBegan.fire({UserInputType=1},false) end
    local function e() h.input.InputBegan.fire({KeyCode=3},false) end
    local function tap() h.input.TouchTap.fire({h.frame(141,190)},false) end
    if training then h.world["Class_1"]=h.room;sync();step(.1)
    else assert(widget("Enter_easy")).MouseClick.fire();step(.1);g.join("2","easy");sync();press("시작") end
    return {h=h,g=g,widget=widget,press=press,step=step,aim=aim,click=click,e=e,tap=tap,sent=sent}
end

test("recipe button, live multiplayer heat and expiry, world lock, close guard and camera restore",function()
    local r=rig(false)
    local cam=r.h.ws.CurrentCamera
    r.aim(r.h.room.GreaserRack);r.click();r.aim(r.h.room.GrillA.Slot01);r.click();r.aim(r.h.room.GreaserRack);r.click()
    r.aim(r.h.room.IngredientBin_Bread);r.click();r.aim(r.h.room.GrillA.Slot01);r.click()
    r.press("RecipeBook")
    assert(r.widget("RecipeSheet") and r.widget("식빵 × 2") and r.widget("한 면 5초 × 양면"))
    assert(cam.CameraType=="Scriptable" and r.h.input.MouseBehavior=="Free" and r.h.input.MouseIconEnabled)
    local before=#r.sent
    r.click();r.tap()
    assert(#r.sent==before)
    r.step(6)
    local s=r.g.view("2")
    assert(D.CookingRules.evaluate(s.objects[slot],r.g.now(),D.Catalog.new().ingredient("Bread"),D.Config.levels.easy)=="Burnt")
    r.step(85)
    assert(r.widget("RecipeSheet") and r.g.view("2").stats.expired>=1)
    r.press("닫기");r.tap()
    assert(not r.widget("RecipeSheet") and cam.CameraType=="Custom" and r.h.input.MouseBehavior=="Locked")
    assert(r.h.input.MouseIconEnabled and r.h.players.LocalPlayer.CameraMode=="Classic")
    assert(r.g.view("1").objects[slot])
    r.step(.3);r.e();assert(r.g.view("1").objects["hand:1"])
    r.aim(nil);r.e();assert(not r.widget("RecipeSheet"));r.press("RecipeBook")
    r.step(90);assert(not r.widget("RecipeSheet") and r.h.players.LocalPlayer.CameraMode=="Classic")
end)
test("persistent book button and narrow HUD keep cards usable without a world click",function()
    local r=rig(false)
    r.h.ws.CurrentCamera.CFrame.LookVector={Y=.7}
    r.aim(nil)
    local before=#r.sent
    r.click()
    assert(before==#r.sent)
    r.press("RecipeBook")
    assert(r.widget("RecipeSheet") and r.widget("닫기"))
    r.press("닫기");assert(not r.widget("RecipeSheet"))
    for _,size in ipairs({{320,490},{568,240},{800,350},{1280,700}}) do
        local l=D.Layout(unpack(size))
        assert(l.bookX+l.cardH-2<=size[1] and l.cardX+l.cardW<l.bookX)
        assert(l.cardY+l.cardH<=l.bookTop and size[2]-l.bookTop>110)
    end
end)
test("touch flips, separate recovery button retrieves; book taps and closing never transfer",function()
    local r=rig(true)
    r.aim(r.h.room.IngredientBin_Ham);r.tap()
    r.aim(r.h.room.GrillA.Slot01);r.tap()
    r.step(1);r.tap()
    assert(r.g.view("2").objects[slot].side==2)
    r.press("RecipeBook");r.step(1);r.tap();r.press("닫기");r.tap()
    assert(r.g.view("2").objects[slot].side==2)
    r.step(.3);r.press("회수");assert(r.g.view("1").objects["hand:1"].definitionId=="Ham")
end)
test("full click/E production input, two matching tickets, direct aimed customer overrides card",function()
    local r=rig(false)
    local room=r.h.room
    local function move(part) r.aim(part);r.click() end
    for _,id in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce","Bread"}) do
        if id=="Bread" then move(room.GreaserRack);move(room.GrillA.Slot01);move(room.GreaserRack)
        elseif id=="CornEgg" then move(room.MoldRack);move(room.GrillA.Slot01) end
        move(room[(id=="SweetSauce" and "SauceBin_" or "IngredientBin_")..id])
        local sec=D.Catalog.new().ingredient(id).seconds
        if sec then
            move(room.GrillA.Slot01);r.step(sec);if id=="CornEgg" then r.e();move(room.MoldRack);r.aim(room.GrillA.Slot01) end;r.click();r.step(sec);r.e()
        end
        r.aim(room.PrepA)
        if id=="SweetSauce" then
            local n=#r.sent;r.e();assert(n==#r.sent);r.click()
        else r.click() end
        r.step(.5)
    end
    r.aim(room.PrepA);r.e();move(room.WrapStation)
    assert(r.g.view("2").objects.WrapStation.state=="Closed")
    r.click();r.e()
    r.step(4)
    local one,two=unpack(r.g.view("1").orders)
    assert(two and two.recipeId==one.recipeId)
    r.press("RecipeBook")
    local left=math.ceil(one.deadline-r.g.now())
    r.press(string.format("#%02d  ·  %ds\n햄치즈 토스트",one.number,left))
    r.step(.3)
    r.aim(r.h.find("Head",r.h.find(two.customerId)))
    r.click();r.click()
    local s=r.g.view("2")
    assert(s.stats.served==1 and s.orders[1].orderId==one.orderId and not s.objects["hand:1"])
end)
