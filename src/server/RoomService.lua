-- Each storefront owns a waiting lane. A reserved lane owns its kitchen until the last return.
return function(D,transport,uid,report)
    local config=D.Config
    local rooms,member,clients={},{},{}
    for _,def in ipairs(D.Stores.list) do
        rooms[def.id]={id=def.id,difficulty=def.difficulty,template=def.template,business=def.business,capacity=def.capacity,phase="Waiting",players={},revision=0}
    end
    local onComplete
    local function changed(room) room.revision+=1 end
    local function start(room,now)
        room.phase="Starting"
        room.depart=nil
        local id=uid()
        if transport.open then transport.open(room.id,room.template) end
        local match=D.MatchContext(D,id,room.difficulty,table.clone(room.players),now,report,room.practice)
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
        if clients[actor] then clients[actor].reading=false end
        table.remove(room.players,table.find(room.players,actor))
        if room.match then
            room.match.leave(actor,now)
            if not disconnect then transport.back(actor) end
        end
        if not room.match or #room.players==0 then
            if room.match and transport.close then transport.close(room.id) end
            if room.practice then rooms[room.id]=nil end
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
                if not room.practice and now>=room.match.returnAt then
                    for _,actor in ipairs(table.clone(room.players)) do leave(actor,now,false) end
                end
            end
        end
    end
    local function tutorial(actor,now)
        if member[actor] then return false,"Busy" end
        local id="Class_"..actor
        local r={id=id,difficulty="easy",template="easy",business="toast",capacity=1,practice=true,players={actor},phase="Waiting",revision=0}
        rooms[id]=r;member[actor]=r;start(r,now);return true,""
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
        if req.action=="RetrySave" and not room and req.target=="" and req.order=="" and client.profile=="SaveFailed" and onComplete then
            client.profile="Saving";onComplete(actor);return true,""
        end
        if req.action=="ReplayTutorial" and req.target=="" and not room then return tutorial(actor,now) end
        if req.action=="Join" then
            local target=rooms[req.target]
            if room or not target or target.practice or target.phase~="Waiting" or #target.players>=target.capacity then return false,"Busy" end
            if transport.nearStore and not transport.nearStore(actor,target.id) then return false,"TooFar" end
            member[actor]=target
            table.insert(target.players,actor)
            if target.capacity==1 then start(target,now)
            elseif #target.players==target.capacity then target.phase="Countdown";target.depart=now+config.countdown end
            changed(target)
            return true,""
        end
        if not room then return false,"Invalid" end
        if room.match then
            if req.match~=room.matchId then return false,"Invalid" end
            if req.action=="BookOpen" or req.action=="BookClose" then
                if req.target~="" or req.order~="" or room.match.finished() then return false,"Invalid" end
                client.reading=req.action=="BookOpen";return true,""
            end
            if client.reading and not room.match.finished() then return false,"BookBusy" end
            if req.action=="Return" and room.match.finished() then leave(actor,now,false);return true,"" end
            if not transport.active(actor,room.id,req.target) then return false,"TooFar" end
            local ok,msg=room.match.run(actor,req,now)
            if room.practice and ok and req.action=="Serve" and msg=="Served" then
                leave(actor,now,false)
                clients[actor].profile="Saving"
                if onComplete then onComplete(actor) end
            end
            return ok,msg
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
        if room and room.match then
            local s=room.match.snapshot();s.kitchen=room.id;s.storeId=if room.practice then nil else room.id;s.profile=clients[actor].profile;s.reading=clients[actor].reading==true;return s
        end
        local lanes={}
        for id,r in pairs(rooms) do
            if r.practice then continue end
            lanes[id]={storeId=id,business=r.business,difficulty=r.difficulty,capacity=r.capacity,count=#r.players,phase=r.phase,revision=r.revision,depart=r.depart}
        end
        return {phase="Lobby",profile=clients[actor] and clients[actor].profile,rooms=lanes,room=room and room.id,players=room and table.clone(room.players)}
    end
    local function stamp(actor)
        local room=member[actor]
        if room and room.match then return room.matchId..":"..room.match.revision() end
        local key="L"
        for _,def in ipairs(D.Stores.list) do key..=":"..rooms[def.id].revision end
        key..=tostring(clients[actor] and clients[actor].profile)
        return key
    end
    local function join(actor,now,newPlayer,status)
        if clients[actor] then return end
        clients[actor]={tokens=14,last=0,at=now,profile=status}
        if newPlayer then tutorial(actor,now) end
    end
    local function remove(actor,now)
        leave(actor,now,true)
        clients[actor]=nil
        transport.remove(actor)
    end
    return {onComplete=function(fn) onComplete=fn end,
        profileStatus=function(actor,status) if clients[actor] then clients[actor].profile=status end end,
        reset=function(actor,now)
        local room=member[actor];if room and room.match then room.match.reset(actor,now) end
    end,join=join,remove=remove,request=request,tick=tick,view=view,stamp=stamp}
end
