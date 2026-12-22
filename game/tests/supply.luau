local G=require("../src/Game")
local L=require("../src/Layout").setup(G)
local P=G.Supply
local n=0
local function test(name,fn)
    fn();n+=1;print("PASS supply",name)
end
local function act(s,u,op,key,t,want,old)
    local lane=G.counter(s,s.seats[u] or 1)
    local version=old or P.version(lane,key)
    local ok,msg=G.act(s,u,op,key,t,version)
    assert(ok==(want~=false),u.." "..op.."/"..key.." "..tostring(msg))
end
local function click(s,u,key,t,want,old)
    act(s,u,"click",key,t,want,old)
end
local function enter(s,u,key,t) act(s,u,"enter",key,t) end
local function get(s,u,k,t)
    enter(s,u,"Fridge",t)
    click(s,u,"Cold_"..k,t)
    assert(not s.cooks[u] and not s.mode[u] and s.hands[u].ingredient==k)
end
test("all eight shelves, intermediate jobs, partial fills and exact reservation returns",function()
    for _,k in ipairs(G.ingredients) do
        local s=G.new(1,0,2)
        get(s,"a",k,0)
        local id=s.hands.a.uid
        local time=P.process[k][1]
        assert(s.bins[k]==8 and s.hands.a.units==8)
        if time>0 then
            enter(s,"a","Prep",0)
            click(s,"a","Prep",0)
            local first=s.places.Prep.id
            assert(not s.hands.a and s.places.Prep.kind=="RawBundle")
            click(s,"a","Prep",0)
            click(s,"a","Prep",.05,false,first)
            assert(s.places.Prep.kind=="PrepJob" and s.places.Prep.uid==id)
            click(s,"a","Prep",time-.001,false)
            local stale=s.places.Prep.id
            click(s,"a","Prep",time,false,stale)
            assert(s.places.Prep.kind=="PreparedBundle")
            click(s,"a","Prep",time)
            assert(not s.mode.a and s.cooks.a)
        else enter(s,"a","",0) end
        assert(s.hands.a.uid==id and s.hands.a.kind=="PreparedBundle")
        for _,key in ipairs({"Board_1","Pass_1","Hot_1","Guest_1",k=="Egg" and "Bin_Bread" or "Bin_Egg"}) do
            click(s,"a",key,3,false)
        end
        click(s,"a","Bin_"..k,3)
        assert(s.bins[k]==12 and s.hands.a.units==4)
        click(s,"a","Bin_"..k,3,false)
        act(s,"a","exit","",3)
        assert(s.hands.a.units==4)
        G.leave(s,"a",3)
        assert(s.reserve[k]==4 and not s.hands.a)
        get(s,"b",k,4)
        assert(s.reserve[k]==0 and s.hands.b.units==4 and s.hands.b.kind=="PreparedBundle")
        act(s,"b","discard","",4)
        assert(s.reserve[k]==0 and s.bins[k]==12)
    end
end)
test("team job survives exit, reset and change of chef; only one collection",function()
    local s=G.new(1,0,4)
    for i=1,4 do assert(G.seat(s,tostring(i),3)) end
    get(s,"1","Egg",0)
    enter(s,"1","Prep",0)
    click(s,"1","Prep",0)
    G.leave(s,"1",.1)
    local lane=G.counter(s,3)
    enter(s,"2","Prep",.2);enter(s,"3","Prep",.2)
    local raw=lane.places.Prep.id
    click(s,"2","Prep",.2,true,raw)
    click(s,"3","Prep",.2,false,raw)
    act(s,"2","exit","",.24)
    G.leave(s,"2",.25)
    G.tick(s,3)
    local done=lane.places.Prep.id
    enter(s,"4","Prep",3)
    click(s,"4","Prep",3,true,done);click(s,"3","Prep",3,false,done)
    assert(not lane.places.Prep and not s.hands["3"])
    act(s,"4","exit","",3)
    assert(G.seat(s,"4",1))
    enter(s,"4","",3);click(s,"4","Bin_Egg",3)
    assert(s.bins.Egg==12 and lane.bins.Egg==8 and s.hands["4"].units==4)
    G.finish(s,4);assert(s.reserve.Egg==4 and not next(s.hands) and not next(s.mode))
end)
test("raw auto-restock uses fresh version, no regeneration in bins or completed jobs",function()
    local s=G.new(1,0,2)
    enter(s,"a","Fridge",0);enter(s,"b","Fridge",0)
    click(s,"a","Cold_Cabbage",0)
    click(s,"b","Cold_Cabbage",.01,false,-1)
    click(s,"b","Cold_Ham",.01)
    enter(s,"a","Prep",.1);enter(s,"b","Prep",.1)
    click(s,"a","Prep",.1);click(s,"b","Prep",.1,false)
    assert(s.hands.b.ingredient=="Ham" and s.places.Prep.ingredient=="Cabbage")
    act(s,"b","cancel","",.2);act(s,"b","exit","",.2)
    enter(s,"b","Fridge",.3)
    click(s,"b","Cold_Cabbage",P.cooldown,false,-1)
    click(s,"b","Cold_Cabbage",P.cooldown)
    act(s,"b","discard","",1.5)
    click(s,"a","Prep",2)
    local quantity=s.bins.Cabbage
    G.tick(s,6);local id=s.places.Prep.id
    for i=7,30 do G.tick(s,i) end
    assert(s.places.Prep.id==id and s.bins.Cabbage==quantity and not next(s.reserve))
    assert(not next(s.supply.shelves))
end)
test("free resource cannot bypass preprocessing, duplicate starts or reach rules",function()
    local s=G.new(1,0,1)
    click(s,"a","Cold_Ham",0,false)
    enter(s,"a","Fridge",0)
    for _,key in ipairs({"Hot_1","Bin_Ham","Prep","Cold_A","Cold_","Board_1"}) do click(s,"a",key,0,false) end
    click(s,"a","Cold_Ham",0)
    enter(s,"a","",0)
    for _,key in ipairs({"Bin_Ham","Guest_1","Board_1","Hot_1","Pass_1","Cold_Egg"}) do click(s,"a",key,0,false) end
    click(s,"a","Prep",0)
    click(s,"a","Prep",0)
    act(s,"a","exit","",.2)
    G.tick(s,3);assert(s.places.Prep.kind=="PreparedBundle" and s.bins.Ham==8)
    assert(not L.canReach(0,3,4,"enter","Fridge",false))
    assert(not L.canReach(11,3,4,"click","Bin_Ham",true))
    assert(L.canReach(11,3,4,"click","Cold_Ham",true))
    assert(L.canReach(6,3,4,"click","Prep",true))
    assert(not L.canReach(11,3,12,"click","Cold_Ham",true))
end)
test("empty bread basket to direct refill, cooker consumes exactly two units",function()
    local s=G.new(1,0,1)
    enter(s,"a","",0)
    for _=1,G.startStock do click(s,"a","Bin_Bread",0);act(s,"a","discard","",0) end
    act(s,"a","exit","",0);get(s,"a","Bread",0)
    enter(s,"a","",0);click(s,"a","Bin_Bread",0)
    assert(s.bins.Bread==8 and not s.hands.a)
    for i=1,2 do click(s,"a","Bin_Bread",0);click(s,"a","Hot_"..i,0) end
    assert(s.bins.Bread==6 and s.places.Hot_1.uid~=s.places.Hot_2.uid)
end)
print(n.." supply test groups passed")
