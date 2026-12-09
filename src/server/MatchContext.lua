-- Composition root is injected, so the same code runs in Studio and Luau CLI tests.
return function(D,matchId,difficulty,roster,start,report,practice)
    local config=D.Config
    local round=D.RoundService(config,difficulty,#roster,start,practice)
    local catalog=D.Catalog.new()
    local stations=D.StationRegistry(catalog)
    local router=D.ActionRouter.new(stations)
    local incidents=D.IncidentRegistry()
    local events=D.DomainEvents(matchId,report)
    local serial,revision,phase,leaver,locked=0,0,"Playing",false,false
    local members,queued,gestures={},{},{}
    for _,actor in ipairs(roster) do members[actor]=true end
    local function newId(prefix)
        serial+=1
        return matchId.."/"..prefix..serial
    end
    local function record(kind,data)
        table.insert(queued,{kind,data})
    end
    local score=D.ScoreService(roster)
    local items=D.ItemService(router,catalog,D.CookingRules,D.AssemblyRules,config.levels[difficulty],score,newId,record,D.Interaction.version)
    local customers=D.CustomerService(matchId,newId)
    local orders=D.OrderService(round,catalog,customers,score,items,newId,record)
    router.register("Serve",function(req) return req.order~="" end,orders.serve)
    -- Server composition only. No remote can supply registrations.
    if D.install then D.install(catalog,stations,router,incidents) end
    router.validateLinks()
    assert(#round.menuPool>0)
    for _,recipe in ipairs(round.menuPool) do assert(catalog.recipe(recipe),"missing recipe") end
    incidents.attach(round.enabledIncidentIds,events.subscribe)
    local function commit(now)
        if #queued==0 then return end
        revision+=1
        locked=true
        for _,event in ipairs(queued) do events.emit(event[1],revision,now,event[2]) end
        table.clear(queued)
        locked=false
    end
    local function tick(now)
        if locked or phase~="Playing" then return end
        orders.tick(now)
        if not practice and now>=round.finish then
            phase="Finished"
            items.clear();table.clear(gestures)
            record("RoundEnded",{})
        end
        commit(now)
        if phase=="Finished" then events.close() end
    end
    local function run(actor,req,now)
        if locked or not members[actor] or req.match~=matchId then return false,"Invalid" end
        tick(now)
        if phase~="Playing" then return false,"Ended" end
        if items.version(actor,req.target)~=req.version then return false,"Stale" end
        local ok,msg
        if req.action=="DropHeld" then
            if req.target~="SelfHand" or req.order~="" then return false,"Invalid" end
            ok,msg=items.drop(actor)
        else ok,msg=router.run(actor,req,now) end
        if ok then gestures[actor]={action=req.action,target=req.target,at=now,seq=req.id} end
        commit(now)
        return ok,msg
    end
    local function snapshot()
        local objects,versions,coated=items.view()
        return {matchId=matchId,phase=phase,round=round,revision=revision,orders=orders.view(),servedAt=orders.receipts(),
            objects=objects,versions=versions,coated=coated,gestures=table.clone(gestures),stats=score.view(),leaver=leaver}
    end
    local function leave(actor,now)
        if locked or not members[actor] then return end
        members[actor]=nil
        gestures[actor]=nil
        if phase=="Playing" then
            leaver=true
            items.leave(actor)
            record("PlayerLeft",{actor=actor})
            commit(now)
        end
        if not next(members) then
            phase="Closed"
            events.close()
            orders.clear()
            items.clear()
        end
    end
    record("RoundStarted",{})
    tick(start)
    return {reset=function(actor,now)
        if members[actor] and phase=="Playing" then items.leave(actor);gestures[actor]=nil;record("WorkReset",{actor=actor});commit(now) end
    end,run=run,tick=tick,leave=leave,snapshot=snapshot,version=items.version,
        revision=function() return revision end,finished=function() return phase=="Finished" end,
        returnAt=round.finish+config.returnDelay,empty=events.empty}
end
