local R=require("../src/Ranking")
local O=require("../src/Operations")
local time=R.epoch+120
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
local stat=R.stat(nil,"match",true,time,time)
assert(R.stat(stat,"match",true,time,time).wins==1 and R.stat(stat,"loss",false,time+1,time+1).streak==0)
-- More than the old 32-ID replay window and late results.
for i=1,70 do stat=R.stat(stat,"later"..i,true,time+i,time+i) end
assert(stat.wins==71 and R.stat(stat,"match",true,time,time+70).wins==71)
local rev=R.stat(nil,"later",true,time+10,time+10)
rev=R.stat(rev,"earlier",false,time,time+10)
assert(rev.streak==1 and rev.wins==1)
assert(not R.stat(rev,"expired",true,time-100000,time+10))
local expired=R.stat(stat,"fresh",false,time+R.retention+100,time+R.retention+100)
assert(expired.wins==71 and #expired.events==1 and expired.streak==0)
assert(not R.stat(expired,"match",true,time,time+R.retention+100))
print("PASS ranking: 14 categories, Top10, monotone best, ordered streak, >32 duplicate IDs, expired replay")
local function player(i) return {id=tostring(i),side=(i-1)%2+1,name="p"..i} end
local a,b=player(1),player(2)
local count=0
local function result(roster,mode,score,winner,season,eligible)
    count+=1;time+=1
    return {id="result"..count,season=season or R.season(time),difficulty=3,duel=mode,eligible=eligible~=false,
        roster=roster,closed=time,teams={{score=score}},winner=winner}
end
local notices={}
local task={spawn=function(fn,...) fn(...) end,wait=function() end}
local api=R.open({}, {IsStudio=function()return true end},task,function(_,_,note) if note then table.insert(notices,note) end end,{clock=function()return time end})
local function settle(api,r,expected)
    local status
    api.settle(r,function(s) status=s end)
    assert(status==(expected or "recorded"),"unexpected settlement "..tostring(status))
end
local solo=result({a},0,550)
settle(api,solo);settle(api,solo)
assert(#notices==1 and api.boards.P13[1].score==550)
settle(api,result({a,b},0,600));settle(api,result({b,a},0,600))
assert(#api.boards.P23==1)
settle(api,result({a,b},0,750,nil,nil,false),"not_ranked")
assert(api.boards.P23[1].score==600)
for i=1,4 do
    local r=result({a,b},1,10,i<4 and 1 or 2)
    settle(api,r);settle(api,r)
    assert(api.boards.B1[1].score==math.min(i,3))
    assert(api.boards.B1[1].streak==(i<4 and i or 0))
end
assert(api.getStreak(a.id)==0)
local old=api.season
assert(api.advance() and api.season==old+1 and not api.boards.P13 and api.previous.P13[1].score==550)
local late=result({a},0,999,nil,old)
settle(api,late);assert(api.previous.P13[1].score==999 and not api.boards.P13)
settle(api,result({a},0,120,nil,api.season))
assert(api.boards.P13[1].score==120 and api.previous.P13[1].score==999)
assert(api.getStreak(a.id)==0)
print("PASS ranking: isolated seasons, archive, started-season late settlement, team roster and idempotent combat")
-- Shared storage with callback replay, partial stat and projection failure, duplicate/lost bus messages.
local mem,subscribers={},{}
local writes,reads,pubs=0,0,0
local failureKey,failCount,lose,duplicate=nil,0,false,false
local db,bus={},{}
function db:GetAsync(k) reads+=1;return mem[k] end
function db:UpdateAsync(k,fn)
    if k==failureKey and failCount>0 then failCount-=1;error("simulated unavailable") end
    fn(mem[k]) -- simulated retry of transform without committing
    local v=fn(mem[k])
    if v and v~=mem[k] then writes+=1;mem[k]=v end
    return v
end
function bus:SubscribeAsync(_,fn) table.insert(subscribers,fn) end
function bus:PublishAsync(_,msg)
    pubs+=1
    if not lose then for _,f in ipairs(subscribers) do f({Data=msg});if duplicate then f({Data=msg}) end end end
end
local function shard(job)
    local inbox={}
    local service=R.open({JobId=job},{IsStudio=function()return false end},task,function(_,_,n) if n then table.insert(inbox,n) end end,
        {clock=function()return time end,store=db,bus=bus})
    return service,inbox
end
local one,inbox1=shard("one")
local two,inbox2=shard("two")
assert(not one.advance() and #subscribers==2)
local r=result({a},0,140)
duplicate=true
settle(one,r);settle(one,r)
assert(#inbox1==1 and #inbox2==1)
for i=1,4 do time+=4;two.poll(time) end
assert(two.boards.P13[1].score==140)
local oldWrites=writes
settle(one,result({a},0,110))
assert(writes==oldWrites)
lose=true
settle(one,result({a},0,210))
for i=1,60 do time+=4;two.poll(time) end
assert(two.boards.P13[1].score==210 and #inbox2==1)
local battle=result({a,b},1,99,1)
failureKey="S"..battle.season.."_"..O.rules.."_B1_"..b.id
failCount=9
settle(one,battle,"failed")
assert(mem["S"..battle.season.."_"..O.rules.."_B1_"..a.id].wins==1)
failureKey="S"..battle.season.."_"..O.rules.."_B1"
failCount=9
settle(one,battle,"failed")
assert(mem["S"..battle.season.."_"..O.rules.."_B1_"..a.id].wins==1)
failCount=0
settle(two,battle);settle(one,battle)
assert(one.boards.B1[1].score==1 and two.boards.B1[1].score==1)
assert(mem["S"..battle.season.."_"..O.rules.."_B1_"..a.id].wins==1)
print("PASS ranking: two injected servers, duplicate callback and message, lost invalidation recovery, no lower write, partial failure and replay",writes,reads,pubs)
