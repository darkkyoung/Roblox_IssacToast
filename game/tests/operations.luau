local G=require("../src/Game")
local O=G.Operations
local count=0
-- Fixture supplies a finished parcel, then uses the real submission rule. This
-- isolates demand, not human ability, movement, supplies or cooking speed.
local function parcel(s,uid,order,now)
    local q={}
    for i,k in ipairs(G.recipes[order.recipe].layers) do q[i]=G.times[k] and "ready" or "fresh" end
    s.hands[uid]={kind="Parcel",id=100000+s.served,layers=G.recipes[order.recipe].layers,qualities=q}
    s.sources[uid]="Pass_1";s.locks.Pass_1=uid
    assert(G.act(s,uid,"click","Guest_1",now,order.id))
end
print("SIMULATION demand envelope: one synthetic parcel/sec, no cooking or supply; not human throughput")
for d,T in ipairs(O.doubling) do
    for n=1,4 do
        local s=G.new(d,0,n,false,432)
        assert(s.stage==1 and G.pressure(s,0)==1)
        for t=0,T*3+120 do
            G.tick(s,t)
            assert(not s.finished and #s.orders<=s.capacity)
            while s.orders[1] do
                -- One ticket at a time; nonphysical pre-made parcels, explicit fixture.
                parcel(s,"A",s.orders[1],t)
                -- Ordinary mode immediately issues a new order if queue empties.
                -- Limit to one food each second so this loop cannot farm unlimited.
                break
            end
            if t==T or t==2*T or t==3*T then
                assert(s.stage==t/T+1 and G.pressure(s,t)==2^(t/T))
            end
        end
        G.finish(s,T*3+121)
        local r=O.summary(s)
        assert(r.stage==4 and r.completed<=r.served and r.issued>=r.completed and r.fullRatio>=0 and r.fullRatio<=1)
        assert(r.elapsed==T*3+121 and r.reason=="manual" and r.meanOrder>=0 and r.foodsPerMinute>0)
        print(string.format("PASS demand d=%d n=%d stage=%d issued=%d delivered=%d completed=%d missed=%d maxQueue=%d cap=%d",
            d,n,r.stage,r.issued,r.served,r.completed,r.missed,r.maxQueue,s.capacity))
        local humanProxy=G.new(d,0,n,false,432)
        local interval=math.max(1,math.floor(12/n))
        for t=0,T*3+120 do
            G.tick(humanProxy,t)
            if humanProxy.finished then break end
            if t%interval==0 and humanProxy.orders[1] then parcel(humanProxy,"A",humanProxy.orders[1],t) end
        end
        if not humanProxy.finished then G.finish(humanProxy,T*3+121) end
        local h=O.summary(humanProxy)
        assert(h.maxQueue<=humanProxy.capacity and h.fullRatio<=1)
        print(string.format("SIM 12s/chef proxy d=%d n=%d stage=%d elapsed=%.0f food/min=%.2f misses=%d full%%=%.1f p90bin=%d",
            d,n,h.stage,h.elapsed,h.foodsPerMinute,h.missed,h.fullRatio*100,h.p90))
        count+=1
    end
end
local s=G.new(1,0,1,false,7)
G.tick(s,3000)
assert(s.finished and s.endReason=="reputation" and s.missed==20)
local result=O.result({game=s,teams={s},roster={{id="1",name="A",side=1}},diff=1},"ID",1)
assert(result.reason=="reputation" and not result.eligible and table.isfrozen(result) and table.isfrozen(result.teams[1]))
local room={game=s,teams={s},roster={{id="1",name="A",side=1}},diff=1}
local r=O.result(room,"match1",1);assert(O.result(room,"match2",2)==r)
assert(not G.finish(s,3001))
for d=1,3 do for n=1,2 do
    local a,b=G.new(d,0,n,true,12),G.new(d,0,n,true,12)
    for t=0,180 do
        G.tick(a,t);G.tick(b,t)
        assert(a.issued==b.issued and a.seed==b.seed and a.arrival==b.arrival)
        if not a.finished and a.orders[1] then parcel(a,"A",a.orders[1],t) end
    end
    assert(a.finished and b.finished and a.closed==180 and b.closed==180 and a.endReason=="battle" and a.stage==4)
    local cr=O.result({game=a,teams={a,b},roster={{id="1",name="A",side=1},{id="2",name="B",side=2}},diff=d,duel=n},"B"..d..n,1)
    assert(cr.winner==1 and cr.eligible and cr.teams[1].score>cr.teams[2].score)
    count+=1
end end
print("PASS operations:",count,"demand/battle combinations; immutable result, closure reason and stage cap")
