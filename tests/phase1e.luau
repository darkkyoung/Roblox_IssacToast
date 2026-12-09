test("12 real storefronts cover every capacity and difficulty; solo departs, full counts down",function()
    local world=fakeWorld();local ids={}
    for _,def in ipairs(D.Stores.list) do
        assert(world.Lobby[def.id] and world.Lobby[def.id.."Door"] and not ids[def.id]);ids[def.id]=true
        local g=setup();for i=1,def.capacity do g.join(tostring(i),def.id) end
        if def.capacity>1 then assert(g.view("1").rooms[def.id].phase=="Countdown");g.advance(5) end
        local s=g.view("1")
        assert(s.phase=="Playing" and s.kitchen==def.id and s.round.partySize==def.capacity and s.round.difficulty==def.difficulty)
        g.room.join("overflow",g.now());denied(g,"overflow","Join",def.id)
        g.advance(s.round.finish);g.act("1","Return","")
        assert(g.view("1").phase=="Lobby")
    end
    assert(#D.Stores.list==12)
end)
test("same-difficulty stores run concurrently; free seats allow host start, lobby re-entry",function()
    local g=setup();g.join("a","easy2");g.join("b","easy3");g.act("a","Start","easy2");g.act("b","Start","easy3")
    take(g,"a","Ham");local a,b=g.view("a"),g.view("b")
    assert(a.matchId~=b.matchId and a.kitchen~=b.kitchen and not next(b.objects))
    local spoof=g.req("b","Take","IngredientBin_Ham");spoof.match=a.matchId;assert(not g.run("b",spoof))
    g.advance(a.round.finish);g.act("a","Return","");g.act("a","Join","easy1")
    assert(g.view("a").kitchen=="easy1" and g.view("a").matchId~=a.matchId)
end)
test("street server rejects far and dead join; center workstation reaches all hot slots and seven supplies",function()
    local w=fakeWorld();local root={Position=w.hard.Spawn01.Position};local health={Health=100}
    local players={x={Character={FindFirstChild=function() return root end,FindFirstChildOfClass=function() return health end,PivotTo=function() end}}}
    local tr=D.LocalTransport(w,players,D.Interaction);assert(not tr.nearStore("x","easy"))
    root.Position=w.Lobby.easy.Position;assert(tr.nearStore("x","easy"));health.Health=0;assert(not tr.nearStore("x","easy"))
    for _,room in ipairs(D.Config.rooms) do
        local r=w[room];local pos={X=r.Floor.Position.X,Y=3,Z=r.GrillA.Surface.Position.Z}
        for key,p in pairs(D.Interaction.resolve(r)) do
            if key:find("/Slot") or key:find("Bin_") or key:find("Rack") then assert(D.Interaction.within(pos,p),key) end
        end
    end
end)
test("hand-only Q: stale duplicate, teammate, ended, book lock and fresh tool supply",function()
    local g=setup();g.start(2,"easy");denied(g,"1","DropHeld","SelfHand")
    take(g,"1","Bread");denied(g,"2","DropHeld","hand:1");denied(g,"1","DropHeld","Trash")
    g.act("1","BookOpen","");denied(g,"1","DropHeld","SelfHand");g.act("1","BookClose","")
    local a,b=g.req("1","DropHeld","SelfHand"),g.req("1","DropHeld","SelfHand")
    assert(g.run("1",a) and not g.run("1",b));g.wait(1)
    g.act("1","Take","GreaserRack");local id=g.view("1").objects["hand:1"].itemId
    g.act("1","DropHeld","SelfHand");g.act("2","Take","GreaserRack")
    assert(g.view("1").objects["hand:2"].itemId~=id)
    g.advance(180);denied(g,"2","DropHeld","SelfHand")
end)
test("atomic supply switch returns reusable tool but never silently drops food",function()
    local g=setup();g.start(1,"easy");g.act("1","Take","GreaserRack");g.act("1","Grease",slot)
    take(g,"1","Bread");local id=g.view("1").objects["hand:1"].itemId
    denied(g,"1","Take","IngredientBin_Ham");assert(g.view("1").objects["hand:1"].itemId==id)
    g.act("1","Place",slot);assert(g.view("1").objects[slot].buttered)
end)
test("private tutorials isolate two students, have no expiry, reject forged completion and wrong food",function()
    local g=setup();local calls=0;g.room.onComplete(function() calls+=1 end)
    for _,a in ipairs({"a","b"}) do g.room.join(a,0,true) end
    local a,b=g.view("a"),g.view("b");local ticket=a.orders[1].orderId
    assert(a.kitchen~=b.kitchen and a.matchId~=b.matchId and a.round.practice)
    g.advance(7200);assert(g.view("a").orders[1].orderId==ticket and g.view("a").phase=="Playing")
    take(g,"a","Ham");denied(g,"a","Serve","ServeStation",ticket);denied(g,"b","CompleteTutorial","")
    denied(g,"a","ReplayTutorial","");assert(calls==0 and not next(g.view("b").objects))
    g.remove("a");assert(g.view("b").phase=="Playing")
end)
test("production coach recovers burnt bread and teaches one real order, saved once, street and replay",function()
    local g=setup();g.room.join("1",0,true)
    local profile=D.PlayerProfile.new(D.PlayerProfile.memory(),function() end,error)
    local count=0
    g.room.onComplete(function(actor) count+=1;assert(profile.complete(actor));g.room.profileStatus(actor,"SessionOnly") end)
    local cat=D.Catalog.new();local level=D.Config.levels.easy
    coat(g,"1",slot);take(g,"1","Bread");g.act("1","Place",slot);g.wait(30)
    local seen={};local actions={GuidePad="Take",GuideMold="Take",GuideTake="Take",GuideCoat="Grease",GuideSwitch="Take",
        GuideReturn="ReturnTool",GuideMount="Mount",GuidePour="Pour",GuideUnmold="Unmold",GuideHeat="Place",GuideFlip="Flip",
        GuideRecover="Pick",GuideDiscard="DropHeld",GuideStack="Stack",GuideSauce="ApplySauce",GuideWrap="Wrap",GuidePark="Rest",GuideServe="Serve"}
    for _=1,400 do
        local s=g.view("1");if s.phase=="Lobby" then break end
        local tip,k=D.PracticeGuide(s,"1",g.now(),cat,D.CookingRules,level);seen[tip]=true
        local op=actions[tip]
        if op then g.act("1",op,k or "SelfHand",if op=="Serve" then s.orders[1].orderId else nil)
        else assert(tip=="GuideSet" or tip=="GuideWait",tip) end
        g.wait(.26)
    end
    for _,tip in ipairs({"GuideDiscard","GuideCoat","GuideSwitch","GuideMount","GuidePour","GuideUnmold","GuideFlip","GuideStack","GuideSauce","GuideWrap","GuideServe"}) do assert(seen[tip],tip) end
    assert(count==1 and g.view("1").phase=="Lobby" and g.view("1").profile=="SessionOnly")
    g.remove("1");local ok,done=profile.load("1");assert(ok and done);g.room.join("1",g.now(),not done)
    assert(g.view("1").phase=="Lobby");g.act("1","ReplayTutorial","");assert(g.view("1").round.practice)
end)
test("profile load/write failures retry, never report saved, retry preserves other fields",function()
    local n,w=0,0;local row={other=55};local faults=0
    local store={GetAsync=function() n+=1;if n<=3 then error("offline") end;return row end,
        UpdateAsync=function(_,key,fn) assert(key=="u:1");w+=1;if w<=3 then error("offline") end;row=fn(row) end}
    local p=D.PlayerProfile.new(D.PlayerProfile.data(store),function() end,function() faults+=1 end)
    local ok,done=p.load("1");assert(not ok and not done and n==3)
    assert(not p.complete("1") and not row.tutorialComplete and faults==6)
    assert(p.complete("1") and row.other==55);ok,done=p.load("1");assert(ok and done)
end)
test("mobile and desktop view / discard, live hand HUD and recipe modal share one contract",function()
    for _,touch in ipairs({false,true}) do
        local r=rig(touch);local h=r.h;local p=h.players.LocalPlayer
        local function key(k) h.input.InputBegan.fire({KeyCode=k},false);r.step(.22) end
        assert(p.CameraMaxZoomDistance==.5)
        if touch then r.press("V · 시점") else key(8) end
        assert(p.CameraMinZoomDistance==6)
        r.aim(h.room.IngredientBin_Ham);if touch then r.tap() else r.click() end;r.step(.1)
        assert(r.widget("🥩  햄 · 생") and r.g.view("1").objects["hand:1"].definitionId=="Ham")
        r.press("RecipeBook");key(2);key(8)
        assert(p.CameraMinZoomDistance==6 and r.g.view("1").objects["hand:1"])
        r.press("닫기");r.step(.3)
        if touch then r.press("Q · 버리기") else key(2) end
        assert(not r.g.view("1").objects["hand:1"] and not r.widget("🥩  햄 · 생"))
        if touch then r.press("V · 시점") else key(8) end
        assert(p.CameraMaxZoomDistance==.5)
    end
end)
test("new student sees current guide and a highlighted real station in the client",function()
    local r=rig(true,true)
    local function target()
        for _,v in ipairs(r.h.ws:GetChildren()) do if v.Name=="CoachTarget" and v.Enabled then return v.Adornee end end
        return nil
    end
    assert(r.widget("나의 첫 토스트 · 시간 제한 없음") and target()==r.h.room.GreaserRack)
    r.aim(r.h.room.GreaserRack);r.tap();r.step(.1)
    assert(target()==r.h.room.GrillA.Slot01 and r.g.view("1").round.practice)
end)
test("runtime clone lease uses template offset, validates reach against its own clone and releases slot",function()
    local w=fakeWorld()
    local mt={}
    local function v(x,y,z) return setmetatable({X=x,Y=y,Z=z},mt) end
    mt.__sub=function(a,b) return v(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
    mt.__add=function(a,b) return v(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
    function w.easy:Clone()
        local r=fakeWorld().easy
        setmetatable(r,{__newindex=function(self,k,val) rawset(self,k,val);if k=="Parent" then val[self.Name]=self end end})
        r.GetPivot=function() return v(0,0,0) end
        r.PivotTo=function(_,delta)
            for path in pairs(geometry) do
                if not path:match("^easy/") then continue end
                local piece=r
                for part in path:sub(6):gmatch("[^/]+") do piece=piece[part] end
                piece.Position=delta+piece.Position
            end
        end
        r.Destroy=function(self) w[self.Name]=nil end
        return r
    end
    local inst=instanceFactory({new=v})(w)
    inst.open("Class_a","easy");inst.open("easy2","easy")
    local root={Position=w.Class_a.GrillA.Slot01.Position}
    local char={FindFirstChild=function() return root end,FindFirstChildOfClass=function() return {Health=100} end,PivotTo=function() end}
    local tr=D.LocalTransport(w,{a={Character=char}},D.Interaction,inst)
    tr.enter("a","Class_a",1);assert(tr.active("a","Class_a",slot))
    root.Position=w.easy2.GrillA.Slot01.Position;assert(not tr.active("a","Class_a",slot) and not tr.active("a","easy2",slot))
    local x=w.Class_a.Floor.Position.X;tr.remove("a");tr.close("Class_a");assert(not w.Class_a and w.easy2)
    inst.open("Class_b","easy");assert(w.Class_b.Floor.Position.X==x and w.easy.Floor.Position.X~=x)
end)
test("failed tutorial save is visible and retryable only after validated service",function()
    local g=setup();g.room.join("1",0,true);local attempts=0
    g.room.onComplete(function(a) attempts+=1;g.room.profileStatus(a,if attempts==1 then "SaveFailed" else "Saved") end)
    denied(g,"1","RetrySave","");solo(g);g.act("1","Serve","ServeStation",g.view("1").orders[1].orderId)
    assert(g.view("1").phase=="Lobby" and g.view("1").profile=="SaveFailed")
    g.act("1","RetrySave","");assert(attempts==2 and g.view("1").profile=="Saved")
    denied(g,"1","RetrySave","")
end)
print(total.." checks passed (Luau + API doubles, NOT Studio)")
