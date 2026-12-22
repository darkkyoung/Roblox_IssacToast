-- Pure, shared operating rules. No Roblox service is needed to simulate a shift.
local O={}
O.rules="076a"
O.doubling={480,300,180}
O.battleDoubling=60
O.maxPressure=8
O.minGap=2
O.minPatience=12
O.extraPatience=8
O.teamFactor=.55
O.stages={"일반 영업","손님 증가","러시아워","최대 혼잡"}
function O.phase(s,now)
    if s.difficulty==0 then return 1,1,0,0 end
    local T=s.battle and O.battleDoubling or O.doubling[s.difficulty]
    local x=math.clamp((math.min(now,s.closed or s.ends or now)-s.started)/T,0,3)
    local stage=math.floor(x)+1
    return 2^x,stage,stage==4 and 1 or x%1,stage==4 and 0 or (stage-x)*T
end
function O.newMetrics(started)
    return {completed=0,foods=0,wrong=0,missed=0,issued=0,foodSeconds=0,orderSeconds=0,
        orderBins=table.create(25,0),lastQueueAt=started,queueSeconds=0,fullSeconds=0,maxQueue=0,prepStarts=0,refills=0,transfers=0,actions=0}
end
function O.observe(s,now)
    local m=s.metrics
    local dt=math.max(0,now-m.lastQueueAt)
    if dt==0 then return end
    m.lastQueueAt=now
    m.queueSeconds+=dt*#s.orders
    if #s.orders>=s.capacity then m.fullSeconds+=dt end
end
function O.delivered(m,order,now)
    m.foods+=1;m.foodSeconds+=math.max(0,now-order.created)
    if order.left==0 then
        local t=math.max(0,now-order.created)
        m.completed+=1;m.orderSeconds+=t
        local i=math.min(25,math.floor(t/5)+1);m.orderBins[i]+=1
    end
end
function O.summary(s)
    local m=s.metrics
    local _,stage=O.phase(s,s.closed or s.started)
    local p90=0
    if m.completed>0 then
        local total=0
        for i,n in ipairs(m.orderBins) do
            total+=n
            if total>=math.ceil(m.completed*.9) then p90=i*5;break end
        end
    end
    local elapsed=math.max(0,(s.closed or s.started)-s.started)
    return table.freeze({score=s.score,peak=s.peak,served=s.served,completed=m.completed,wrong=s.wrong,missed=s.missed,
        issued=s.issued,bestCombo=s.bestCombo,grade=s.grade,stage=stage,elapsed=elapsed,started=s.started,closed=s.closed or s.started,
        reputation=s.reputation,reason=s.endReason or "manual",maxQueue=m.maxQueue,prepStarts=m.prepStarts,refills=m.refills,
        transfers=m.transfers,actions=m.actions,meanOrder=m.completed>0 and m.orderSeconds/m.completed or 0,
        meanFood=m.foods>0 and m.foodSeconds/m.foods or 0,p90=p90==125 and 120 or p90,p90Overflow=p90==125,
        foodsPerMinute=elapsed>0 and s.served*60/elapsed or 0,
        issuedPerMinute=elapsed>0 and s.issued*60/elapsed or 0,missedPerMinute=elapsed>0 and s.missed*60/elapsed or 0,
        fullRatio=elapsed>0 and math.clamp(m.fullSeconds/elapsed,0,1) or 0,meanQueue=elapsed>0 and m.queueSeconds/elapsed or 0})
end
-- Freeze outcome once, before any asynchronous recording. Roster contains only data, no Player references.
function O.result(room,matchId,season)
    if room.result then return room.result end
    if not room.game or not room.game.finished then return nil end
    local teams={}
    for i,s in ipairs(room.teams) do
        if not s.finished then return nil end
        teams[i]=O.summary(s)
    end
    local roster={}
    for _,p in ipairs(room.roster) do table.insert(roster,table.freeze({id=p.id,name=p.name,side=p.side})) end
    local winner=0
    if room.duel then
        local a,b=teams[1],teams[2]
        winner=room.forfeit and 3-room.forfeit or a.score==b.score and 0 or a.score>b.score and 1 or 2
    end
    local reason=room.diff==0 and "tutorial" or room.duel and (room.forfeit and "forfeit" or "battle") or teams[1].reason
    local eligible=room.diff~=0 and (room.duel and winner>0 and teams[1].served+teams[2].served>0
        or not room.duel and not room.shortTeam and teams[1].served>0 and teams[1].score>0)
    room.result=table.freeze({id=matchId,season=season,rules=O.rules,difficulty=room.diff,duel=room.duel or 0,
        players=room.game.players,roster=table.freeze(roster),teams=table.freeze(teams),winner=winner,forfeit=room.forfeit or 0,
        reason=reason,eligible=eligible==true,closed=teams[1].closed})
    room.winner=winner
    return room.result
end
return O
