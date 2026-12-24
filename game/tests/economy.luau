local G=require("../src/Game")
local L=require("../src/Layout").setup(G)
local E=G.Economy
local P=require("../src/Profiles")
local M=require("../src/Griddles")
local now=50000
local function clock() return now end
local scheduler={wait=function() end}
local mem=P.open(nil,clock,scheduler,true)
local function award(id,amount)
    return {kind="reward",id=id,at=now,reward={active=true,amount=amount,score=102,highStage=2,victory=false}}
end
local function purchase(id,key,level) return {kind="buy",id=id,at=now,key=key,level=level} end
local migrated=assert(P.decode({coins=8,schemaVersion=0,trained=true,best=400,memo="x"}))
assert(migrated.schemaVersion==1 and migrated.memo=="x" and migrated.best==400 and migrated.coins==8 and migrated.trained)
assert(not P.decode({schemaVersion=2}) and not P.decode({coins=-1}) and not P.decode({equipment={basket=5}}))
local p,status=mem.commit("a",purchase("1","grill",2))
assert(status=="poor" and p.coins==0 and p.equipment.grill==1)
p,status=mem.commit("a",award("2",60));assert(status=="committed" and p.earned==60)
p,status=mem.commit("a",award("2",60));assert(status=="repeat" and p.coins==60 and p.shifts==1)
p,status=mem.commit("a",purchase("3","grill",3));assert(status=="changed" and p.coins==60)
p,status=mem.commit("a",purchase("4","grill",2));assert(status=="committed" and p.coins==0 and p.spent==60)
p,status=mem.commit("a",purchase("4","grill",2));assert(status=="repeat" and p.equipment.grill==2)
p,status=mem.commit("a",purchase("5","grill",2));assert(status=="changed" and p.coins==0)
assert(mem.load("b").coins==0)
print("PASS economy: schema migration, unknown version, price, balance, duplicate and stale purchase")
local values={}
local failRead,failWrite,uncertain=false,false,true
local db={}
function db:GetAsync(key) if failRead then error("read outage") end;return values[key] end
function db:UpdateAsync(key,fn)
    if failWrite then error("write outage") end
    fn(values[key])
    local v=fn(values[key])
    if v then values[key]=v end
    if uncertain then uncertain=false;error("response lost after commit") end
    return v
end
local one,two=P.open(db,clock,scheduler,false),P.open(db,clock,scheduler,false)
local r=award("once",100)
p,status=one.commit("1",r)
assert(status=="repeat" and p.coins==100 and p.shifts==1)
p,status=two.commit("1",r);assert(p.coins==100 and status=="repeat")
p,status=two.commit("1",purchase("buy","basket",2));assert(p.coins==70 and p.equipment.basket==2)
p,status=one.commit("1",purchase("race","basket",2));assert(p.coins==70 and status=="changed")
p,status=one.commit("1",{kind="practice",at=now,id="qa"});assert(not p and status=="blocked")
failRead=true;assert(not one.load("1"));failRead=false
failWrite=true;assert(not two.commit("1",award("later",25)));failWrite=false
assert(one.load("1").coins==70)
assert(two.commit("1",award("later",25)).coins==95)
assert(P.open(db,clock,scheduler,false).load("1").equipment.basket==2)
values.p_BAD={schemaVersion=99,coins=14}
p,status=one.commit("BAD",r);assert(not p and status=="schema" and values.p_BAD.coins==14)
now+=P.window+2
p,status=one.commit("1",r);assert(status=="expired" and one.load("1").coins==95)
print("PASS economy: two adapters, retry after unknown commit, read/write failure, reconnect, old receipt expiry")
local function serve(s,uid,t)
    local order=s.orders[1]
    local layers=G.recipes[order.recipe].layers
    local q={}
    for i,k in ipairs(layers) do q[i]=G.times[k] and "ready" or "fresh" end
    s.hands[uid]={kind="Parcel",layers=layers,qualities=q,id=9000+s.served}
    s.sources[uid]="Pass_1";s.locks.Pass_1=uid
    assert(G.act(s,uid,"click","Guest_1",t,order.id))
end
local team=G.new(1,0,4,false,77)
for i=1,4 do G.seat(team,tostring(i),i) end
local function act(s,id,op,k,t) assert(G.act(s,id,op,k,t)) end
act(team,"2","enter","",0);act(team,"2","click","Bin_Egg",0);act(team,"2","cancel","",0)
assert(not team.economy.active["2"])
act(team,"2","click","Bin_Egg",0);act(team,"2","click","Hot_1",0)
act(team,"3","enter","Fridge",0);act(team,"3","click","Cold_Ham",0)
act(team,"3","enter","Prep",0);act(team,"3","click","Prep",0);act(team,"3","click","Prep",0)
serve(team,"1",1)
G.tick(team,3000)
assert(team.finished and team.forced)
local room={game=team,teams={team},diff=1,roster={}}
for i=1,4 do table.insert(room.roster,{id=tostring(i),side=1,name="A"}) end
local result=G.Operations.result(room,"A",8)
local pay=E.plan(result,room.teams,{})
assert(pay["1"].amount==4 and pay["2"].amount==3 and pay["3"].amount==3 and pay["4"].amount==0)
assert(pay["1"].count==3 and pay["3"].active and not pay["4"].active and pay["1"].stage==0)
local again=E.plan(result,room.teams,{["3"]=true})
assert(again["1"].amount==5 and again["3"].amount==0)
for pool=0,107 do
    for n=1,4 do
        local ids={};for i=n,1,-1 do table.insert(ids,tostring(i)) end
        local amounts=E.split(pool,ids);local sum=0
        for _,amt in pairs(amounts) do sum+=amt;assert(math.abs(amt-pool/n)<1) end
        assert(sum==pool)
    end
end
print("PASS economy: forced close, support cook, idle and leaver exclusion, 432 exact pool splits")
local s=G.new(1,0,1)
for stage=1,4 do
    for i=1,2 do
        local t=(stage-1)*480+i
        s.arrival=t+9999
        s.orders[1].expires=t+50
        serve(s,"a",t)
    end
end
assert(s.economy.stageCoins==70 and s.served==8)
local noWork=G.new(1,0,1)
G.tick(noWork,2000);assert(noWork.economy.stageCoins==0)
assert(not next(E.plan({difficulty=0},{},{})))
print("PASS economy: per-stage first real delivery only and no passive/tutorial payouts")
for tier=1,3 do
    local spec=M.parts(L,tier)
    local plate,marks=nil,{}
    for _,piece in ipairs(spec) do
        if piece.name=="HotPlate" then plate=piece end
        local k=piece.name:match("^Mark(%d+)$")
        if k then marks[tonumber(k)]=true end
        assert(piece.w>0 and piece.h>0 and piece.d>0)
    end
    local s=G.new(1,0,1,false,25,{{grill=tier}})
    act(s,"a","enter","",0)
    local n=0
    for i=1,12 do
        local key="Hot_"..i;local t=L.targets[key]
        if G.active(s,key) then
            n+=1;assert(marks[i] and math.abs(t.x-plate.x)+.74<=plate.w/2 and math.abs(t.z-plate.z)+.74<=plate.d/2)
            act(s,"a","click",i<=6 and "Bin_Bread" or "Bin_Ham",0)
            act(s,"a","click",key,0)
        else assert(not marks[i] and not G.act(s,"a","click",key,0)) end
    end
    assert(n==E.size("grill",tier))
    for k in pairs(s.places) do act(s,"a","flip",k,3) end
    for _,food in pairs(s.places) do assert(G.status(food,6)=="ready") end
    print("PASS equipment: cook plate",tier,n,plate.w,plate.d)
end
local x=G.new(1,0,2,false,2,{{basket=2},{carry=3,grill=2}})
assert(x.binCap==16 and x.bundle==16 and x.level==2)
act(x,"b","enter","Fridge",0);act(x,"b","click","Cold_Bread",0)
assert(x.hands.b.units==16)
act(x,"b","enter","",0);act(x,"b","click","Bin_Bread",0)
assert(x.bins.Bread==16 and x.hands.b.units==8)
act(x,"b","cancel","",0);assert(x.reserve.Bread==8)
act(x,"b","click","Bin_Ham",0);act(x,"b","click","Hot_8",0)
local food=x.places.Hot_8
serve(x,"a",1)
assert(x.level==3 and x.places.Hot_8==food and food.since==0 and G.active(x,"Hot_12"))
G.leave(x,"b",1);assert(x.binCap==16 and x.bundle==16 and x.level==3)
print("PASS equipment: mixed team maxima, carry, partial refill, active food preserved through expansion and exit")
