local R=require("../src/Ranking")
local keys={}
for _,k in ipairs(R.keys) do assert(not keys[k] and R.title(k));keys[k]=true end
assert(#R.keys==14 and keys.P43 and keys.B2)
local rows,events={},{}
for i=1,14 do rows,events=R.merge(rows,{{id=tostring(i),score=i*10,name="Chef"..i}}) end
assert(#rows==10 and rows[1].id=="14" and rows[10].score==50)
rows,events=R.merge(rows,{{id="5",score=45,name="Chef5"}})
assert(#events==0 and rows[10].score==50)
rows,events=R.merge(rows,{{id="5",score=145,name="Chef5"}})
assert(#events==1 and rows[1].score==145 and #rows==10)
local stat=R.stat(nil,"match",true)
assert(R.stat(stat,"match",true).wins==1 and R.stat(stat,"loss",false).streak==0)
local function player(i) return {id=tostring(i),side=i%2+1,name="p"..i,player={}} end
local a,b=player(1),player(2)
local calls=0
local api=R.open({}, {IsStudio=function()return true end},{spawn=function(fn,...) fn(...) end},function() calls+=1 end)
local solo={roster={a},game={served=1,score=550,finished=true},diff=2}
api.settle(solo);api.settle(solo)
assert(calls==2 and api.boards.P12[1].score==550)
for _,ps in ipairs({{a,b},{b,a}}) do
    api.settle({roster=ps,game={served=1,score=600,finished=true},diff=3})
end
assert(#api.boards.P23==1)
api.settle({roster={a,b},shortTeam=true,game={served=2,score=750,finished=true},diff=3})
assert(api.boards.P23[1].score==600)
for i=1,4 do
    local r={roster={a,b},game={finished=true},diff=3,duel=1,id=i,teams={{served=1,score=10},{served=1,score=5}}}
    if i==4 then r.forfeit=1 end
    api.settle(r);api.settle(r)
    assert(api.boards.B1[1].score==math.min(i,3))
    assert(api.boards.B1[1].streak==(i<4 and i or 0))
end
print("PASS ranking: 14 partitions, Top 10, personal best, promotions, roster order, partial team, forfeit, streak, duplicate result")
-- Two independent simulated servers sharing a single persistent store.
local mem,subscribers,timers={},{},{}
local writes,published,reads=0,0,0
local db,bus={},{}
function db:GetDataStore() return self end
function db:GetAsync(k) reads+=1;return mem[k] end
function db:UpdateAsync(k,fn)
    local value=fn(mem[k])
    if value then writes+=1;mem[k]=value end
    return value
end
function bus:SubscribeAsync(_,fn) table.insert(subscribers,fn) end
function bus:PublishAsync(_,data)
    published+=1
    for _,cb in ipairs(subscribers) do cb({Data=data}) end
end
local scheduler={wait=coroutine.yield}
function scheduler.spawn(fn,...)
    local co=coroutine.create(fn)
    assert(coroutine.resume(co,...))
    if coroutine.status(co)=="suspended" then table.insert(timers,co) end
end
local function shard(job)
    local game={JobId=job}
    function game:GetService(key) return key=="MessagingService" and bus or db end
    local notes={}
    return R.open(game,{IsStudio=function() return false end},scheduler,function(_,_,note)
        if note then table.insert(notes,note) end
    end),notes
end
local one=shard("one")
local two,inbox=shard("two")
assert(#timers==2 and #subscribers==2)
local function score(points)
    one.settle({game={finished=true,served=2,score=points},roster={a},diff=3})
end
score(140)
score(110)
assert(writes==1 and published==1 and #inbox==1)
assert(coroutine.resume(timers[2]))
assert(two.boards.P13[1].score==140)
score(210)
assert(published==2 and #inbox==1)
for i=1,20 do assert(coroutine.resume(timers[2])) end
assert(two.boards.P13[1].score==210 and reads<30)
print("PASS ranking: two mock servers, no write for lower record, promotion broadcast, periodic refresh")
