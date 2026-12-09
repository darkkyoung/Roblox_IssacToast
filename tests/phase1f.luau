-- Metatable-backed properties: existing keys must not bypass __newindex.
local function strictJoint(class,h)
    local cf=h.frame(0,1,0)
    local data={ClassName=class,C0=cf,C1=cf,Part0={},Part1={},Parent={},Transform=cf}
    local reads,writes={},{}
    return setmetatable({},{
        __index=function(_,k) reads[k]=true;return data[k] end,
        __newindex=function(_,k,v)
            writes[k]=(writes[k] or 0)+1
            if class=="AnimationConstraint" and (k=="C0" or k=="C1" or k=="Part0" or k=="Part1") then
                error("Unable to assign property "..k..". Property is read only")
            end
            data[k]=v
        end,
    }),reads,writes
end
test("AJU double reproduces P1E restore exception; legacy Motor6D has a different write contract",function()
    local h=harness()
    local j=strictJoint("AnimationConstraint",h)
    for _,key in ipairs({"C0","C1","Part0","Part1"}) do
        local ok,msg=pcall(function() j[key]=j[key] end)
        assert(not ok and msg:find("Property is read only",1,true))
    end
    local motor=strictJoint("Motor6D",h);motor.C0=h.frame(7);assert(motor.C0.X==7)
end)
test("R6, legacy R15 and AJU peer gestures follow hand parts on draw, expiry and reset without touching joints",function()
    for _,rigType in ipairs({"R6","R15","AJU"}) do
        local h=harness();local j,reads,writes=strictJoint(rigType=="AJU" and "AnimationConstraint" or "Motor6D",h)
        local peer={Character={FindFirstChild=function(_,n)
            if n==(rigType=="R6" and "Right Arm" or "RightHand") then return h.hand end
            if n=="RightShoulder" or n=="Right Shoulder" then return j end
        end}}
        local fx=h.module(loadWorkMotion)(h.F,{GetPlayerByUserId=function() return peer end},"1",h.ws)
        fx.set({["2"]={action="Flip",at=0}});fx.draw(.20,h.ws.CurrentCamera,false)
        local tool=assert(h.find("WorkingSpatula"));local mitt=assert(h.find("WorkingMitt"));local old=tool.at.X
        h.hand.CFrame=h.frame(70,5,0);fx.draw(.21,h.ws.CurrentCamera,false);assert(tool.at.X~=old)
        fx.draw(1,h.ws.CurrentCamera,false);fx.clear()
        assert(mitt.dead and tool.dead and not next(reads) and not next(writes))
    end
end)
test("optional animation fault trips once; snapshot, carried mesh, customers and subsequent moves still render",function()
    local h,g=harness(),setup();g.start(1,"easy");local draws,errors=0,0
    local v=h.module(loadKitchenView)(h.world,D.Catalog.new(),D.CookingRules,D.Config,D.Interaction,h.F,
        h.module(loadCustomerView),h.players,"1",tostring,function()
            return {clear=function() end,set=function() end,draw=function() draws+=1;error("injected expired rig") end}
        end,function(e) assert(e:find("injected expired rig"));errors+=1 end)
    take(g,"1","Bread");local s=g.view("1");local id=s.objects["hand:1"].itemId
    for n=1,4 do v.refresh(s,n,nil);v.gestures(n);v.animate(n) end
    assert(draws==1 and errors==1 and h.find(id).Parent and h.find(s.orders[1].customerId).at)
    g.act("1","Rest","RestA");v.refresh(g.view("1"),5,nil);v.animate(5)
    assert(h.find(id).Parent and h.find("Crust",h.find(id)).KitchenKey=="RestA")
    g.act("1","Pick","RestA");g.act("1","DropHeld","SelfHand");v.refresh(g.view("1"),6,nil)
    assert(not h.find(id))
end)
test("first bread: coach parks, coats and returns the original slice without discarding or dispensing a second",function()
    local g=setup();g.room.join("1",0,true);local cat=D.Catalog.new()
    local function tip(expected,station)
        local a,b=D.PracticeGuide(g.view("1"),"1",g.now(),cat,D.CookingRules,D.Config.levels.easy)
        assert(a==expected and (not station or station==b),a.." "..tostring(b));return b
    end
    take(g,"1","Bread");local bread=g.view("1").objects["hand:1"].itemId
    local tray=tip("GuideTray","RestA");g.act("1","Rest",tray)
    g.act("1","Take",tip("GuidePad","GreaserRack"));local k=tip("GuideCoat");g.act("1","Grease",k)
    g.act("1","Pick",tip("GuideTrayPick",tray));assert(g.view("1").objects["hand:1"].itemId==bread)
    g.act("1","Place",tip("GuideHeat",k));assert(g.view("1").objects[k].itemId==bread)
    assert(next(g.view("1").objects,k)==nil and not g.view("1").objects[tray])
end)
test("two cooks race for a parked item: losing tool stays in hand, winner's tool returns; no food swap or replay",function()
    local g=setup();g.start(2,"easy");take(g,"1","Bread");local id=g.view("1").objects["hand:1"].itemId
    g.act("1","Rest","RestB");take(g,"2","Ham");denied(g,"2","Pick","RestB")
    g.act("2","Rest","RestA");g.act("2","Take","MoldRack");g.act("1","Take","GreaserRack")
    local before=g.view("1").objects["hand:2"].itemId;local a,b=g.req("1","Pick","RestB"),g.req("2","Pick","RestB")
    assert(g.run("1",a) and not g.run("2",b) and not g.run("1",a))
    local o=g.view("2").objects;assert(o["hand:2"].itemId==before and o["hand:1"].itemId==id and o.RestA and not o.RestB)
    denied(g,"2","Pick","RestB");assert(g.view("2").objects["hand:2"].itemId==before)
end)
test("keyboard and touch: real HUD and visible mesh track same snapshot ID through V, Q, rest and recovery",function()
    for _,touch in ipairs({false,true}) do
        local r=rig(touch,true);local h=r.h;local function primary() if touch then r.tap() else r.click() end;r.step(.1) end
        local function cmd(key,label) if touch then r.press(label) else h.input.InputBegan.fire({KeyCode=key},false);r.step(.12) end end
        h.ws.CurrentCamera.Focus={Position=setmetatable({},{__sub=function() return {Magnitude=7} end})}
        r.aim(h.room.IngredientBin_Bread);primary()
        local id=r.g.view("1").objects["hand:1"].itemId
        assert(r.widget("🍞  식빵 · 생") and h.find(id).Parent and h.find(id).at.Z<0)
        cmd(8,"V · 시점");assert(h.find(id).at.X==h.hand.CFrame.X and r.widget("🍞  식빵 · 생"))
        r.aim(h.room.RestA);primary();assert(not r.widget("🍞  식빵 · 생") and h.find("Crust",h.find(id)).KitchenKey=="RestA")
        if touch then r.press("회수") else r.e();r.step(.1) end
        cmd(8,"V · 시점");assert(h.find(id).at.Z<0 and r.widget("🍞  식빵 · 생"))
        cmd(2,"Q · 버리기");assert(not h.find(id) and not r.widget("🍞  식빵 · 생") and not r.g.view("1").objects["hand:1"])
    end
end)
print(total.." checks passed (Luau + API doubles, NOT Studio)")
