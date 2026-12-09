-- One waiting lane per difficulty. A reserved lane owns its kitchen until the last return.
return function(D,transport,uid,report)
    local config=D.Config
    local rooms,member,clients={},{},{}
    for _,id in ipairs(config.rooms) do rooms[id]={id=id,phase="Waiting",players={},revision=0} end
    local function changed(room) room.revision+=1 end
    local function start(room,now)
        room.phase="Starting"
        room.depart=nil
        local id=uid()
        local match=D.MatchContext(D,id,room.id,table.clone(room.players),now,report)
        room.match=match
        room.matchId=id
        room.phase="InGame"
        for seat,actor in ipairs(room.players) do transport.enter(actor,room.id,seat) end
        changed(room)
    end
    local function leave(actor,now,disconnect)
        local room=member[actor]
        if not room then return end
        member[actor]=nil
        table.remove(room.players,table.find(room.players,actor))
        if room.match then
            room.match.leave(actor,now)
            if not disconnect then transport.back(actor) end
        end
        if not room.match or #room.players==0 then
            room.phase="Waiting"
            room.depart=nil
            room.match=nil
            room.matchId=nil
        end
        changed(room)
    end
    local function tick(now)
        for _,room in pairs(rooms) do
            if room.depart and now>=room.depart then start(room,now) end
            if room.match then
                room.match.tick(now)
                if room.match.finished() and room.phase~="Results" then room.phase="Results";changed(room) end
                if now>=room.match.returnAt then
                    for _,actor in ipairs(table.clone(room.players)) do leave(actor,now,false) end
                end
            end
        end
    end
    local function request(actor,req,now)
        local client=clients[actor]
        if not client then return false,"Invalid" end
        client.tokens=math.min(14,client.tokens+math.max(0,now-client.at)*9)
        client.at=now
        if client.tokens<1 then return false,"Rate" end
        client.tokens-=1
        if not D.ActionRouter.valid(req) or req.id<=client.last then return false,"Invalid" end
        client.last=req.id
        tick(now)
        local room=member[actor]
        if req.action=="Sync" then return true,"" end
        if req.action=="Join" then
            local target=rooms[req.target]
            if room or not target or target.phase~="Waiting" or #target.players>=4 then return false,"Busy" end
            member[actor]=target
            table.insert(target.players,actor)
            if #target.players==4 then target.phase="Countdown";target.depart=now+config.countdown end
            changed(target)
            return true,""
        end
        if not room then return false,"Invalid" end
        if room.match then
            if req.match~=room.matchId then return false,"Invalid" end
            if req.action=="Return" and room.match.finished() then leave(actor,now,false);return true,"" end
            if not transport.active(actor,room.id,req.target) then return false,"TooFar" end
            return room.match.run(actor,req,now)
        end
        if req.target~=room.id then return false,"Invalid" end
        if req.action=="Leave" then leave(actor,now,false);return true,"" end
        if req.action=="Start" and room.players[1]==actor and room.phase=="Waiting" and req.version==tostring(room.revision) then
            start(room,now)
            return true,""
        end
        return false,"Invalid"
    end
    local function view(actor)
        local room=member[actor]
        if room and room.match then return room.match.snapshot() end
        local lanes={}
        for id,r in pairs(rooms) do
            lanes[id]={count=#r.players,phase=r.phase,revision=r.revision,depart=r.depart}
        end
        return {phase="Lobby",rooms=lanes,room=room and room.id,players=room and table.clone(room.players)}
    end
    local function stamp(actor)
        local room=member[actor]
        if room and room.match then return room.matchId..":"..room.match.revision() end
        local key="L"
        for _,id in ipairs(config.rooms) do key..=":"..rooms[id].revision end
        return key
    end
    local function join(actor,now)
        clients[actor]=clients[actor] or {tokens=14,last=0,at=now}
    end
    local function remove(actor,now)
        leave(actor,now,true)
        clients[actor]=nil
        transport.remove(actor)
    end
    return {reset=function(actor,now)
        local room=member[actor];if room and room.match then room.match.reset(actor,now) end
    end,join=join,remove=remove,request=request,tick=tick,view=view,stamp=stamp}
end
