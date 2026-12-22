-- Run with luau tests/game.luau from the game source root.
local G = require("../src/Game")

local passed = 0
local function test(name, check)
    check()
    passed += 1
    print("PASS", name)
end

local function targetId(s: any, key)
    local i = tonumber(string.match(key, "^Guest_(%d+)$") or "")
    local item = i and s.orders[i] or s.places[key]
    return item and item.id or -1
end

local function act(s: any, uid, op, key, now, expected)
    local id = expected or targetId(s, key)
    local ok, message = G.act(s, uid, op, key, now, id)
    assert(ok, uid .. "/" .. op .. "/" .. key .. " " .. tostring(message))
end

local function no(s: any, uid, op, key, now, expected)
    local id = expected or targetId(s, key)
    local ok = G.act(s, uid, op, key, now, id)
    assert(not ok, "unexpected success: " .. uid .. "/" .. op .. "/" .. key)
end

local function click(s: any, uid, key, now, expected)
    act(s, uid, "click", key, now, expected)
end

local function init(diff, n, now): any
    local s = G.new(diff, now or 0, n or 1)
    act(s, "A", "enter", "", now or 0)
    return s
end

-- No direct model writes. Produce a full toast through the public click and
-- flip actions. Reverse the inner layer order for half of the recipes.
local function make(s: any, uid, recipe, t, lane, reverse)
    local keys = {"Hot_1", "Hot_2", "Hot_3", "Hot_5", "Hot_6", "Hot_7"}
    local layers = G.recipes[recipe].layers
    local cooked = {}
    local hot = 0
    for i, kind in ipairs(layers) do
        if G.times[kind] then
            hot += 1
            click(s, uid, "Bin_"..kind, t)
            click(s, uid, keys[hot], t)
            cooked[i] = keys[hot]
        end
    end
    for _, key in pairs(cooked) do act(s, uid, "flip", key, t+4) end
    local board = "Board_"..lane
    local pass = "Pass_"..lane
    for i=1,#layers do
        local j = i
        if reverse and i > 1 and i < #layers then j = #layers + 1 - i end
        click(s, uid, cooked[j] or "Bin_"..layers[j], t+8)
        click(s, uid, board, t+8)
        assert(not s.hands[uid])
        assert(G.layers(s.places[board],t+8)[i] == layers[j])
        assert(s.places[board].kind == (i==1 and "Bread" or i == #layers and "Toast" or "Stack"))
    end
    assert(s.places[board].recipe == recipe)
    click(s, uid, board, t+8)
    click(s, uid, pass, t+8)
    assert(s.places[pass].kind == "Parcel" and s.places[pass].recipe == recipe)
    assert(s.places[board] == nil)
end

test("8 recipes, real two-sided parallel cooking, both board lanes, correct guest, combo and expansion", function()
    local s = init(3)
    local seen = {}
    for i=1,8 do
        local t, lane = (i-1)*10, (i-1)%2+1
        if i>1 then act(s,"A","enter","",t) end
        if i == 5 then
            act(s,"A","exit","",t);act(s,"A","enter","Fridge",t)
            click(s,"A","Cold_Bread",t,-1);act(s,"A","enter","",t)
            click(s,"A","Bin_Bread",t)
        end
        -- Isolate recipe coverage from the high-pressure arrival schedule.
        local order = s.orders[1]
        order.recipe=i
        order.left=1
        order.expires=t+60
        s.arrival=t+90
        assert(not seen[order.recipe])
        seen[order.recipe] = true
        make(s,"A",order.recipe,t,lane,i%2==1)
        click(s,"A","Pass_"..lane,t+8)
        no(s,"A","click","Guest_1",t+8)
        act(s,"A","exit","",t+8)
        local before = s.score
        click(s,"A","Guest_1",t+9,order.id)
        assert(s.served == i and s.combo == i and s.bestCombo == i)
        assert(s.score >= before + G.recipes[order.recipe].price)
        assert(s.level == 2 and G.active(s,"Hot_4") and G.active(s,"Hot_8"))
        assert(not s.hands.A and not s.locks["Pass_"..lane])
        assert(s.orders[1].id ~= order.id)
    end
    G.finish(s,80)
    assert(s.finished and s.grade == "S")
end)

test("tutorial remains unlimited, closes only on actual delivery", function()
    local s = init(0,1,123)
    local t = 20000
    assert(not G.tick(s,t))
    assert(#s.orders==1 and s.orders[1].recipe==1 and s.missed==0)
    make(s,"A",1,t,1,false)
    act(s,"A","exit","",t+8)
    click(s,"A","Pass_1",t+8)
    click(s,"A","Guest_1",t+9)
    assert(s.finished and s.served==1 and s.grade=="S")
    assert(not s.hands.A and not next(s.locks))
    no(s,"A","click","Guest_1",t+9)
    assert(not G.tick(s,t+10) and s.served==1)
end)

test("invalid keys and wrong mode cannot manipulate a shared counter", function()
    local s = G.new(2,0,2)
    no(s,"A","click","Bin_Bread",0)
    no(s,"A","flip","Hot_1",0)
    no(s,"A","click","Hot_1",0)
    act(s,"A","enter","",0)
    for _, k in ipairs({"Hot_0","Hot_01","Hot_9","Hot_-1","Bin_BreadX","Bin_Toast","Board_3","Pass_0","X",""}) do
        no(s,"A","click",k,0)
    end
    no(s,"A","click","Hot_4",0)
    no(s,"A","click","Hot_8",0)
    no(s,"A","cheat","Guest_1",0)
    no(s,"A","click","Guest_2",0)
    assert(s.score==0 and s.level==1 and next(s.places)==nil)
end)

test("same-slot collision, stale flip and move requests, paused heat on a free move", function()
    local s = init(2,2,0)
    act(s,"B","enter","",0)
    click(s,"A","Bin_Bread",0)
    click(s,"B","Bin_Egg",0)
    click(s,"A","Hot_1",0,-1)
    no(s,"B","click","Hot_1",0,-1)
    assert(s.hands.B.kind=="Egg")
    act(s,"B","cancel","",0)
    local first = s.places.Hot_1.id
    assert(G.status(s.places.Hot_1,2)=="raw")
    assert(G.status(s.places.Hot_1,3)=="flip")
    act(s,"B","flip","Hot_1",3,first)
    no(s,"A","flip","Hot_1",3,first)
    local second = s.places.Hot_1.id
    click(s,"A","Hot_1",4,second)
    no(s,"B","click","Hot_1",4,second)
    no(s,"B","click","Hot_1",4,-1)
    local status,a,b = G.status(s.hands.A,15)
    assert(status=="raw" and a==1 and b==3)
    click(s,"A","Hot_6",15,-1)
    assert(G.status(s.places.Hot_6,17)=="ready")
    no(s,"B","clear","Hot_6",17,second)
    assert(s.locks.Hot_1==nil and s.places.Hot_1==nil)
end)

test("leaving restores a reserved hot cell with the same food and frozen heat", function()
    local s = init(1)
    click(s,"A","Bin_Ham",0)
    click(s,"A","Hot_1",0)
    local id = s.places.Hot_1.uid
    click(s,"A","Hot_1",2)
    G.leave(s,"A",25)
    local item = s.places.Hot_1
    assert(item.uid==id and G.status(item,26)=="flip")
    assert(next(s.hands)==nil and next(s.locks)==nil and not s.cooks.A)
    G.leave(s,"A",26)
    assert(item==s.places.Hot_1)
end)

test("two separate boards, preserve cooked bread, top the other stack and deliver",function()
    for lane=1,2 do
        local s=init(1)
        local bottom,top="Board_"..lane,"Board_"..(3-lane)
        for i,k in ipairs({"Bread","Bread","Egg","Ham"}) do
            click(s,"A","Bin_"..k,0);click(s,"A","Hot_"..(i==4 and 5 or i),0)
        end
        for _,i in ipairs({1,2,3,5}) do act(s,"A","flip","Hot_"..i,4) end
        click(s,"A","Hot_1",8);click(s,"A",bottom,8)
        click(s,"A","Hot_2",8);click(s,"A",top,8)
        assert(G.status(s.places[top],50)=="ready")
        for _,k in ipairs({"Hot_3","Hot_5","Bin_Cheese","Bin_Sauce",top}) do
            click(s,"A",k,8);click(s,"A",bottom,8)
        end
        assert(not s.places[top] and s.places[bottom].recipe==1 and #s.places[bottom].qualities==6)
        click(s,"A",bottom,9);click(s,"A","Pass_1",9);click(s,"A","Pass_1",9)
        act(s,"A","exit","",9);click(s,"A","Guest_1",10)
        assert(s.served==1 and s.score>0 and not next(s.locks))
    end
end)
test("free composition, raw, burnt, duplicate and two stacks; penalize once at delivery",function()
    local s=init(1)
    click(s,"A","Bin_Bread",0);click(s,"A","Hot_1",0)
    for _,k in ipairs({"Bin_Egg","Bin_Sauce","Bin_Sauce"}) do
        click(s,"A",k,0);click(s,"A","Board_1",0)
    end
    for _,k in ipairs({"Bin_Bread","Hot_1"}) do
        click(s,"A",k,10);click(s,"A","Board_2",10)
    end
    click(s,"A","Board_2",10);click(s,"A","Board_1",10)
    local item=s.places.Board_1
    assert(#item.layers==5 and item.qualities[1]=="raw" and item.qualities[5]=="burnt")
    click(s,"A","Board_1",10);click(s,"A","Pass_1",10);click(s,"A","Pass_1",10)
    assert(s.score==0 and not s.hands.A.recipe)
    act(s,"A","exit","",10)
    click(s,"A","Guest_1",11);no(s,"A","click","Guest_1",11)
    assert(s.score==-50 and s.wrong==1 and s.combo==0 and not s.hands.A and s.orders[1].id==1)
end)
test("exact ingredient set still fails if a layer is raw, flipped only, or burnt",function()
    for _,quality in ipairs({"raw","flip","burnt"}) do
        local q={"ready",quality,"ready","cold","cold","ready"}
        assert(not G.match(G.recipes[1].layers,q))
        q[2]="ready";assert(G.match(G.recipes[1].layers,q)==1)
    end
end)
test("layer cap is atomic, parcel cannot be embedded, tutorial retries for free",function()
    local s=init(0)
    for i=1,20 do
        click(s,"A",i%2==0 and "Bin_Cheese" or "Bin_Pickle",0)
        click(s,"A","Board_1",0)
    end
    click(s,"A","Bin_Ham",0);click(s,"A","Board_2",0);click(s,"A","Board_2",0)
    no(s,"A","click","Board_1",0)
    assert(#s.places.Board_1.layers==20 and s.hands.A.kind=="Ham" and s.locks.Board_2=="A")
    click(s,"A","Pass_2",0);click(s,"A","Pass_2",0)
    no(s,"A","click","Board_1",0)
    act(s,"A","exit","",1);click(s,"A","Guest_1",1)
    assert(s.score==0 and not s.finished and s.wrong==1 and not s.hands.A)
end)

test("stock reservation, switching and partial refill respecting reserved units", function()
    local s = init(1,4)
    for i=1,4 do
        local uid = tostring(i)
        act(s,uid,"enter","",0)
        click(s,uid,"Bin_Bread",0)
    end
    assert(s.bins.Bread==G.startStock-4)
    click(s,"1","Bin_Ham",0)
    assert(s.bins.Bread==G.startStock-3 and s.bins.Ham==G.startStock-1)
    click(s,"1","Bin_Ham",0)
    assert(s.bins.Ham==G.startStock and not s.hands["1"])
    act(s,"1","exit","",0)
    act(s,"2","discard","",0)
    act(s,"1","enter","Fridge",0)
    click(s,"1","Cold_Bread",0)
    act(s,"1","enter","",0)
    click(s,"1","Bin_Bread",0)
    assert(s.bins.Bread==G.binCap-2 and s.hands["1"].units==3)
    G.leave(s,"3",5)
    act(s,"4","exit","",5)
    assert(s.bins.Bread==G.binCap)
    no(s,"1","click","Bin_Bread",5)
    act(s,"1","cancel","",5)
    assert(s.reserve.Bread==3)
end)

test("empty basket stays empty until cheese is prepared and transferred",function()
    local s=init(1)
    for _=1,G.startStock do
        click(s,"A","Bin_Cheese",0)
        act(s,"A","discard","",0)
    end
    no(s,"A","click","Bin_Cheese",0)
    act(s,"A","exit","",0);act(s,"A","enter","Fridge",0)
    click(s,"A","Cold_Cheese",0)
    act(s,"A","enter","Prep",0)
    click(s,"A","Prep",0);click(s,"A","Prep",0)
    G.tick(s,4)
    assert(s.bins.Cheese==0)
    click(s,"A","Prep",4);click(s,"A","Bin_Cheese",4)
    assert(s.bins.Cheese==8 and not s.hands.A)
    click(s,"A","Bin_Cheese",4)
    assert(s.hands.A.kind=="Cheese" and s.bins.Cheese==7)
end)

test("two parcel capacity, wrong customer, departure, handoff, duplicate and stale guest",function()
    local s = init(2,4)
    make(s,"A",4,0,1,false)
    make(s,"A",1,9,2,false)
    click(s,"A","Pass_2",17)
    no(s,"A","click","Pass_1",17)
    act(s,"A","exit","",17)
    assert(s.hands.A.kind=="Parcel" and s.locks.Pass_2=="A")
    no(s,"B","click","Pass_2",17)
    G.leave(s,"A",17)
    click(s,"B","Pass_2",17)
    click(s,"C","Pass_1",17)
    local orderId=s.orders[1].id
    click(s,"C","Guest_1",17,orderId)
    assert(not s.hands.C and s.served==0 and s.score==-80)
    click(s,"B","Guest_1",17,orderId)
    no(s,"C","click","Guest_1",17,orderId)
    no(s,"B","click","Guest_1",17,orderId)
    no(s,"C","click","Guest_1",17)
    assert(s.served==1 and s.combo==1 and not next(s.hands))
end)

test("four chefs can split the same ticket without an extra item or duplicate payment", function()
    local s = init(1,4)
    for _, uid in ipairs({"B","C","D"}) do act(s,uid,"enter","",0) end
    local cooks = {"A","B","C","D"}
    for i, kind in ipairs({"Bread","Egg","Ham","Bread"}) do
        local uid = cooks[i]
        click(s,uid,"Bin_"..kind,0)
        click(s,uid,"Hot_"..({1,2,3,5})[i],0)
    end
    for i,key in ipairs({"Hot_1","Hot_2","Hot_3","Hot_5"}) do
        act(s,cooks[5-i],"flip",key,4)
    end
    for i,key in ipairs({"Hot_1","Hot_2","Hot_3","Bin_Sauce","Bin_Cheese","Hot_5"}) do
        local uid = cooks[1+(i-1)%4]
        click(s,uid,key,8)
        click(s,uid,"Board_1",8)
    end
    click(s,"C","Board_1",8)
    click(s,"C","Pass_1",8)
    act(s,"D","exit","",8)
    click(s,"D","Pass_1",8)
    click(s,"D","Guest_1",9)
    assert(s.score>0 and s.served==1 and not next(s.locks) and not next(s.places))
end)

test("partial stacks can be moved, cancelled or handed to a second chef", function()
    local s = init(2,2)
    act(s,"B","enter","",0)
    click(s,"A","Bin_Bread",0)
    click(s,"A","Hot_1",0)
    act(s,"A","flip","Hot_1",3)
    click(s,"A","Hot_1",6)
    click(s,"A","Board_1",6)
    click(s,"A","Board_1",6)
    no(s,"B","click","Board_1",6)
    act(s,"A","cancel","",6)
    click(s,"B","Board_1",6)
    click(s,"B","Board_2",6)
    assert(s.places.Board_2.kind=="Bread")
    click(s,"A","Bin_Bacon",6)
    act(s,"A","exit","",6)
    assert(not s.hands.A and s.bins.Bacon==G.startStock)
end)

test("expiry at equality, team capacity, late tick catch-up, session and difficulty isolation", function()
    for d=1,3 do
        for count=1,4 do
            local a = init(d,count)
            local b = init(d,count)
            local stale = a.orders[1].id
            local deadline = a.orders[1].expires
            assert(G.tick(a,deadline) and a.missed>=1 and a.orders[1].id~=stale)
            assert(#a.orders<=a.capacity and #a.orders<=10)
            assert(not b.finished and b.missed==0 and #b.orders==1)
            G.tick(a,500)
            for t=1,500 do G.tick(b,t) end
            assert(a.missed==b.missed and a.issued==b.issued)
            assert(a.finished==b.finished and a.reputation==b.reputation and not a.ends and a.score<0)
            assert((a.finished and a.forced and a.reputation==0) or (not a.finished and a.reputation>0))
            G.finish(a,500);assert(a.finished and a.grade=="D")
            no(a,"A","enter","",500)
        end
    end
end)

test("delivery at the exact deadline does not count; carrying food at close restores it", function()
    local s = init(1)
    make(s,"A",s.orders[1].recipe,0,1,false)
    click(s,"A","Pass_1",9)
    act(s,"A","exit","",9)
    no(s,"A","click","Guest_1",75,1)
    assert(s.missed==1 and s.score==-30 and s.wrong==0 and s.hands.A)
    G.finish(s,75)
    assert(s.finished and s.served==0 and s.places.Pass_1.kind=="Parcel")
    assert(not next(s.hands) and not next(s.locks))
end)

test("new cook can follow actual Coach hints through one complete tutorial", function()
    local coach = require("../src/Coach")
    local s = init(0,1,0)
    for step=1,150 do
        if s.finished then break end
        local t = step * .5
        local key, message = coach.hint(G,s,"A",t)
        assert(type(message)=="string" and #message>0)
        if not key then
            assert(s.hands.A and s.hands.A.kind=="Parcel" and s.cooks.A)
            act(s,"A","exit","",t)
        elseif key:match("^Hot_") and s.places[key] and not s.hands.A then
            local status=G.status(s.places[key],t)
            if status=="flip" then act(s,"A","flip",key,t)
            elseif status=="ready" then click(s,"A",key,t)
            else assert(status=="raw") end
        else
            click(s,"A",key,t)
        end
    end
    assert(s.finished and s.served==1)
end)

test("4000 mixed four-player inputs retain unique identities, bin bounds and restorable locks", function()
    local s = init(3,4)
    local keys = {"Hot_1","Hot_2","Hot_3","Hot_5","Hot_6","Hot_7","Pass_1","Pass_2","Board_1","Board_2","Prep","Waste","Guest_1"}
    for _,kind in ipairs(G.ingredients) do table.insert(keys,"Bin_"..kind) end
    local seed=241
    local function roll(n)
        seed=seed*48271%2147483647
        return 1+seed%n
    end
    local ops={"cancel","discard","clear","exit","flip","exit"}
    for step=1,4000 do
        local uid=({"A","B","C","D"})[roll(4)]
        local t=step*.04
        G.tick(s,t)
        if s.finished then s=init(3,4,t) end
        local key=keys[roll(#keys)]
        if roll(50)==1 then
            G.leave(s,uid,t)
        elseif not s.cooks[uid] then
            act(s,uid,"enter","",t)
        else
            local op=roll(5)==1 and ops[roll(#ops)] or "click"
            G.act(s,uid,op,key,t,targetId(s,key))
        end
        local ids, bins = {}, table.clone(s.bins)
        for slot, item in pairs(s.places) do
            assert(not s.locks[slot] and not ids[item.uid])
            ids[item.uid]=true
            if slot:match("^Hot_") then assert(item.since and G.times[item.kind]) end
        end
        for player,item in pairs(s.hands) do
            assert(not item.since and not ids[item.uid])
            ids[item.uid]=true
            local source=s.sources[player]
            if source:match("^Bin_") then bins[item.kind]+=1
            else assert(s.locks[source]==player) end
        end
        for k,v in pairs(bins) do assert(v<=G.binCap and s.bins[k]>=0) end
        for k,owner in pairs(s.locks) do assert(s.hands[owner] and s.sources[owner]==k) end
    end
    G.finish(s,180)
    assert(not next(s.locks) and not next(s.cooks) and not next(s.hands))
end)

test("burn boundary on each face and menu ingredient, irreversible under transfer",function()
    for _,k in ipairs({"Bread","Egg","Bacon","Ham"}) do
        for _,turn in ipairs({false,true}) do
            local s=init(1,2)
            act(s,"B","enter","",0)
            click(s,"A","Bin_"..k,0)
            click(s,"A","Hot_1",0)
            local d=G.times[k]
            local t=turn and d or 0
            if turn then act(s,"B","flip","Hot_1",d) end
            local limit=t+d+6
            assert(G.status(s.places.Hot_1,limit-.01)==(turn and "ready" or "flip"))
            assert(G.tick(s,limit) and s.places.Hot_1.charred)
            assert(not G.tick(s,limit+.01))
            no(s,"A","flip","Hot_1",limit+.1)
            click(s,"B","Hot_1",limit+.2)
            assert(G.status(s.hands.B,limit+.21)=="burnt")
            click(s,"B","Board_1",limit+.3);click(s,"B","Board_1",limit+.31)
            no(s,"B","click","Hot_2",limit+.4)
            act(s,"B","discard","",limit+.5)
            assert(not s.hands.B and not s.locks.Hot_1)
            click(s,"A","Bin_Bread",limit+.6)
            click(s,"A","Hot_1",limit+.7)
        end
    end
end)
test("relocation pauses heat but leaving the grill in the middle of a shift does not",function()
    local s=init(0)
    click(s,"A","Bin_Bread",0);click(s,"A","Hot_1",0)
    click(s,"A","Hot_1",8)
    click(s,"A","Hot_3",12)
    act(s,"A","exit","",12.2)
    assert(not G.tick(s,12.99))
    assert(G.tick(s,13) and s.places.Hot_3.charred)
end)
test("equal battle streams even when the blue team serves faster, all tiers and team sizes",function()
    for d=1,3 do
        for n=1,2 do
            local a,b=G.new(d,0,n,true,777),G.new(d,0,n,true,777)
            local sawRider,sawMulti=false,false
            for t=0,179 do
                G.tick(a,t);G.tick(b,t)
                assert(a.arrival==b.arrival and a.issued==b.issued and a.seed==b.seed)
                assert(#b.orders<=10 and a.arrival>=t)
                for _,o in ipairs(a.orders) do
                    local found=false
                    for _,p in ipairs(b.orders) do
                        if p.id==o.id then
                            assert(p.created==o.created and p.expires==o.expires and p.recipe==o.recipe and p.quantity==o.quantity)
                            found=true
                        end
                    end
                    assert(found and (o.guest==4)==o.rider)
                    sawRider=sawRider or o.rider
                    sawMulti=sawMulti or o.quantity>1
                end
                a.peak=10000
                table.clear(a.orders)
            end
            if d==3 then assert(sawRider and sawMulti) end
            assert(G.tick(a,180) and G.tick(b,180) and a.finished and b.finished)
            assert(a.issued==b.issued and b.missed>0)
        end
    end
end)
test("multi-portion delivery: consume one portion once, timeout remaining ticket once, never overfill",function()
    local s=init(1)
    s.orders[1].quantity=2;s.orders[1].left=2
    s.capacity=1;s.arrival=4
    make(s,"A",1,0,1,false)
    click(s,"A","Pass_1",8);act(s,"A","exit","",8);click(s,"A","Guest_1",9)
    local score=s.score
    no(s,"A","click","Guest_1",9)
    assert(#s.orders==1 and s.orders[1].left==1 and s.served==1 and s.score==score)
    G.tick(s,75);G.tick(s,75)
    assert(#s.orders==1 and s.orders[1].id==2 and s.missed==1 and s.score==score-30)
end)
test("real per-face grace and penalty at every difficulty; later ticket may expire first",function()
    for d=1,3 do
        local s=init(d)
        local o=s.orders[1]
        assert(o.expires==({75,45,20})[d])
        click(s,"A","Bin_Ham",0);click(s,"A","Hot_1",0)
        local when=3+({6,5,4})[d]
        assert(G.status(s.places.Hot_1,when-.001)=="flip")
        click(s,"A","Hot_1",when);click(s,"A","Pass_1",when);click(s,"A","Pass_1",when)
        act(s,"A","exit","",when);click(s,"A","Guest_1",when)
        assert(s.score==-({50,80,120})[d] and s.wrong==1 and s.orders[1]==o)
        local extra=table.clone(o);extra.id=99;extra.expires=when+1
        table.insert(s.orders,extra)
        G.tick(s,when+1)
        assert(s.missed==1 and s.lastMiss==99 and s.orders[1]==o)
    end
end)
test("four independent stations, reserved stock, second lane cooking, shared settlement",function()
    local s=G.new(1,0,4)
    for i=1,4 do
        local uid=tostring(i)
        assert(G.seat(s,uid,i));act(s,uid,"enter","",0)
        click(s,uid,"Bin_Bread",0);act(s,uid,"click","Hot_1",0,-1)
        assert(G.counter(s,i).bins.Bread==G.startStock-1)
        assert(not G.seat(s,uid,1))
    end
    for i=1,4 do
        local lane=G.counter(s,i)
        act(s,tostring(i),"click","Hot_1",1,lane.places.Hot_1.id)
        assert(lane.locks.Hot_1==tostring(i))
    end
    G.leave(s,"2",2);assert(G.counter(s,2).places.Hot_1)
    G.finish(s,11)
    for i=1,4 do
        local lane=G.counter(s,i)
        assert(lane.places.Hot_1 and not next(lane.locks))
        assert((lane.places.Hot_1.charred or false)==(i==2))
    end
end)
test("exponential cap, reputation closure, battle and tutorial isolation",function()
    for d,T in ipairs({480,300,180}) do
        local s=G.new(d,0,1,false,100)
        assert(G.pressure(s,T)==2 and G.pressure(s,T*2)==4 and G.pressure(s,T*30)==8)
        G.tick(s,2000)
        assert(s.reputation==0 and s.forced and s.finished and s.missed==20)
        local b=G.new(d,0,2,true,55)
        G.tick(b,179)
        assert(b.reputation==100 and not b.finished and G.pressure(b,120)==4)
    end
    assert(G.pressure(init(0),9000)==1)
end)
test("wrong delivery closing from lane 2 restores reservations to their physical lane",function()
    local s=init(1,3)
    for i,user in ipairs({"A","B","C"}) do
        if i>1 then
            assert(G.seat(s,user,i))
            act(s,user,"enter","",0)
        end
        click(s,user,"Bin_"..({"Bread","Ham","Egg"})[i],0)
        click(s,user,"Hot_1",0,-1)
    end
    local firstId=s.places.Hot_1.uid
    local second=G.counter(s,2)
    local hamId=second.places.Hot_1.uid
    click(s,"A","Hot_1",1)
    click(s,"C","Bin_Cheese",1)
    click(s,"B","Bin_Sauce",1)
    click(s,"B","Pass_1",1,-1)
    click(s,"B","Pass_1",1,second.places.Pass_1.id)
    act(s,"B","exit","",1)
    s.reputation=8
    click(s,"B","Guest_1",2)
    assert(s.finished and s.forced and s.wrong==1)
    assert(s.places.Hot_1 and s.places.Hot_1.uid==firstId and not s.locks.Hot_1,"lane 1 lost reserved bread")
    assert(second.places.Hot_1.uid==hamId,"lane 2 ham overwritten")
    assert(G.counter(s,3).bins.Cheese==G.startStock)
    assert(not next(s.sources) and not next(s.hands) and not next(s.cooks))
end)
print(passed.." rule test groups passed")
