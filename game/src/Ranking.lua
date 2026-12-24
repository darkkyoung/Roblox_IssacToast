-- Isolated season boards. The private QA adapter and memory mode have separate stores.
local O=if script then require(script.Parent:WaitForChild("Operations")) else require("./Operations")
local R={keys={},period=28*86400,epoch=1797811200,retention=86400,maxEvents=1024}
for n=1,4 do for d=1,3 do table.insert(R.keys,"P"..n..d) end end
for i=1,2 do table.insert(R.keys,"B"..i) end
function R.season(now)
    return math.max(1,math.floor((now-R.epoch)/R.period)+1)
end
function R.title(k)
    local n=tonumber(k:sub(2,2))
    if k:sub(1,1)=="B" then return n.." vs "..n.." 배틀" end
    return (n==1 and "싱글" or "협동 "..n.."인").." · "..({"쉬움","보통","어려움"})[tonumber(k:sub(3))]
end
function R.merge(prev,entries)
    local rows,old,map={},{},{}
    for i,row in ipairs(prev or {}) do map[row.id]=row;old[row.id]=i end
    for _,e in ipairs(entries) do
        local v=map[e.id]
        if not v or (e.rev and e.rev>(v.rev or 0)) or (not e.rev and e.score>v.score) then map[e.id]=e end
    end
    for _,row in pairs(map) do table.insert(rows,row) end
    table.sort(rows,function(a,b) return a.score~=b.score and a.score>b.score or a.score==b.score and a.id<b.id end)
    while #rows>10 do table.remove(rows) end
    local notices={}
    for i,row in ipairs(rows) do
        if not old[row.id] or i<old[row.id] then
            for _,e in ipairs(entries) do
                if e.id==row.id then table.insert(notices,row.name.."  ·  "..i.."위 달성!");break end
            end
        end
    end
    return rows,notices
end
-- Bounded acceptance window. Retain all accepted IDs for the entire retry window.
-- Fold older events in chronological order; reject old replays and overflow instead of evicting live IDs.
function R.stat(prev,match,won,closed,now)
    local old=prev or {wins=0,streak=0,rev=0,baseWins=0,baseStreak=0,events={}}
    for _,e in ipairs(old.events) do if e.id==match then return old end end
    if closed<now-R.retention or closed>now+5 then return nil end
    local events=table.clone(old.events)
    local bw,bs=old.baseWins,old.baseStreak
    table.sort(events,function(a,b) return a.at==b.at and a.id<b.id or a.at<b.at end)
    while events[1] and events[1].at<now-R.retention do
        local e=table.remove(events,1);bw+=e.won and 1 or 0;bs=e.won and bs+1 or 0
    end
    if #events>=R.maxEvents then return nil end
    table.insert(events,{id=match,at=closed,won=won})
    table.sort(events,function(a,b) return a.at==b.at and a.id<b.id or a.at<b.at end)
    local wins,streak=bw,bs
    for _,e in ipairs(events) do wins+=e.won and 1 or 0;streak=e.won and streak+1 or 0 end
    return {events=events,baseWins=bw,baseStreak=bs,wins=wins,streak=streak,rev=old.rev+1,
        last=events[#events].id,lastAt=events[#events].at}
end
local function same(a,b)
    if not a or #a~=#b then return false end
    for i,v in ipairs(a) do
        local w=b[i]
        if v.id~=w.id or v.score~=w.score or v.rev~=w.rev or v.name~=w.name or v.streak~=w.streak then return false end
    end
    return true
end
function R.open(game,run,task,emit,options)
    options=options or {}
    local clock=options.clock or os.time
    local studio=run:IsStudio() and not options.store
    local db,bus=options.store,options.bus -- no production DataStore or MessagingService access by default
    local memory,cache,versions,dirty,seen,seenOrder,busy,published={},{},{},{},{},{},{},{}
    local offset=0
    local pubOrder={}
    local noticeVersions={}
    local api={studio=studio,temporary=not db,season=R.season(clock()),boards={},previous={},previousSeason=0,status=db and "loading" or "practice"}
    local function prefix(season) return "S"..season.."_"..O.rules.."_" end
    local function board(season)
        if not cache[season] then cache[season]={} end
        return cache[season]
    end
    local function meta()
        return {season=api.season,previousSeason=api.previousSeason,temporary=api.temporary,studio=studio,status=api.status,
            seasonEnd=R.epoch+api.season*R.period}
    end
    function api.snapshot()
        local m=meta();m.all=api.boards;m.previous=api.previous;return m
    end
    local function emitAll() emit(nil,nil,nil,api.snapshot()) end
    local onSeason
    function api.rotate(now)
        local current=R.season(now or clock())+offset
        if current==api.season then return false end
        api.season=current
        api.previousSeason=current-1
        api.boards=board(current);api.previous=board(current-1)
        if db then api.status="loading" end
        emitAll()
        if onSeason then onSeason() end
        return true
    end
    api.previousSeason=api.season-1
    api.boards=board(api.season);api.previous=board(api.previousSeason)
    function api.onSeason(fn) onSeason=fn end
    function api.advance()
        if not studio then return false end
        offset+=1
        return api.rotate()
    end
    local function retry(fn)
        for i=1,3 do
            local ok,v=pcall(fn)
            if ok then return true,v end
            if i<3 and task.wait then task.wait(i) end
        end
        return false,nil
    end
    local function change(k,fn)
        if not db then
            local v=fn(memory[k]);if v then memory[k]=v end
            return true,v
        end
        return retry(function() return db:UpdateAsync(k,fn) end)
    end
    local function read(k)
        if not db then return true,memory[k] end
        return retry(function() return db:GetAsync(k) end)
    end
    local function accept(season,key,value)
        if not value then value={version=0,rows={}} end
        local k=prefix(season)..key
        if value.version<=(versions[k] or -1) then return end
        versions[k]=value.version;board(season)[key]=value.rows
        if season==api.season or season==api.previousSeason then
            local m=meta();m.boardSeason=season;emit(key,value.rows,nil,m)
        end
    end
    local function note(id,msg,season,key,version,at)
        if not msg or season~=api.season or seen[id] or type(version)~="number" or type(at)~="number" then return end
        if at<clock()-R.retention or at>clock()+5 then return end
        local nk=prefix(season)..key
        if version<=(noticeVersions[nk] or 0) then return end
        noticeVersions[nk]=version
        seen[id]=true;table.insert(seenOrder,id)
        if #seenOrder>512 then seen[table.remove(seenOrder,1)]=nil end
        local m=meta();m.eventId=id;emit(nil,nil,msg,m)
    end
    if bus then
        pcall(function() bus:SubscribeAsync("TR080_QA_Season",function(m)
            local p=m.Data
            if type(p)~="table" or p.job==game.JobId or type(p.season)~="number" or not table.find(R.keys,p.key) then return end
            if p.season~=api.season and p.season~=api.previousSeason then return end
            dirty[prefix(p.season)..p.key]={season=p.season,key=p.key}
            if type(p.eventId)=="string" and type(p.note)=="string" then note(p.eventId,p.note,p.season,p.key,p.version,p.at) end
        end) end)
    end
    local index,cursor,nextRead,reading=0,0,0,false
    function api.poll(now)
        api.rotate(now)
        if not db or reading or now<nextRead then return end
        reading=true;nextRead=now+4
        index=index+1
        local s,key
        local dk,item=next(dirty)
        if item and index%2==0 then dirty[dk]=nil;s,key=item.season,item.key
        else
            local i=cursor;cursor+=1
            -- Alternate current and previous; even with dirty traffic each category is refreshed.
            s=i%2==0 and api.season or api.previousSeason
            key=R.keys[math.floor(i/2)%#R.keys+1]
        end
        if s<1 then s=api.season end
        task.spawn(function()
            local ok,v=read(prefix(s)..key)
            api.status=ok and "ready" or "stale"
            if ok then accept(s,key,v) end
            local m=meta();emit(nil,nil,nil,m)
            reading=false
        end)
    end
    local function post(result,key,entries,extra)
        if #entries==0 then return true end
        local season=result.season
        local storeKey=prefix(season)..key
        local eventId=result.id..":"..key
        local unchanged
        local ok,v=change(storeKey,function(old)
            unchanged=nil
            local rows,events=R.merge(old and old.rows,entries)
            -- Never emit from this callback; it may execute more than once.
            local ledger={}
            local cutoff=clock()-R.retention
            for _,event in ipairs(old and old.events or {}) do
                if event.at>=cutoff then
                    if event.id==eventId then unchanged=old;return nil end
                    table.insert(ledger,event)
                end
            end
            for _,msg in ipairs(extra or {}) do table.insert(events,msg) end
            if old and same(old.rows,rows) and #events==0 then unchanged=old;return nil end
            if #ledger>=R.maxEvents then return nil end
            local message=#events>0 and R.title(key).."   /   "..table.concat(events,"   ·   ") or nil
            table.insert(ledger,{id=eventId,at=result.closed})
            return {version=(old and old.version or 0)+1,rows=rows,eventId=eventId,note=message,events=ledger}
        end)
        if not ok then return false end
        v=v or unchanged
        if not v then return false end
        accept(season,key,v)
        if v.eventId==eventId then
            note(eventId,v.note,season,key,v.version,result.closed)
            if bus and not published[eventId] then published[eventId]=true;table.insert(pubOrder,eventId);if #pubOrder>512 then published[table.remove(pubOrder,1)]=nil end;pcall(function() bus:PublishAsync("TR080_QA_Season",{job=game.JobId,season=season,key=key,eventId=eventId,note=v.note,version=v.version,at=result.closed}) end) end
        end
        return true
    end
    function api.getStreak(id)
        local best,last,lastId=0,-math.huge,""
        for i=1,2 do
            local ok,v=read(prefix(api.season).."B"..i.."_"..id)
            if ok and v and (v.lastAt>last or v.lastAt==last and v.last>lastId) then
                best,last,lastId=v.streak,v.lastAt,v.last
            end
        end
        return best
    end
    -- Retrying a failed projection reuses the same result ID and absolute stats.
    -- A successful per-user stat is never incremented on replay.
    function api.settle(result,done,streakChanged)
        if not result.eligible then done("not_ranked");return end
        if busy[result.id] then return end
        busy[result.id]=true
        done("pending")
        task.spawn(function()
            local status="failed"
            local key
            for attempt=1,3 do
                if clock()-result.closed>R.retention or result.closed>clock()+5 then break end
                local entries,extra={},{}
                local valid=true
                if result.duel==0 then
                    local ids,names={},{}
                    for _,p in ipairs(result.roster) do table.insert(ids,p.id);table.insert(names,p.name) end
                    table.sort(ids);table.sort(names)
                    key="P"..#ids..result.difficulty
                    entries[1]={id=table.concat(ids,"_"),name=table.concat(names," + "),score=result.teams[1].score}
                else
                    key="B"..result.duel
                    for _,p in ipairs(result.roster) do
                        local ok,v=change(prefix(result.season)..key.."_"..p.id,function(old)
                            return R.stat(old,result.id,p.side==result.winner,result.closed,clock())
                        end)
                        local accepted=false
                        if ok and v then for _,e in ipairs(v.events) do if e.id==result.id then accepted=true;break end end end
                        if not accepted then valid=false;break end
                        if streakChanged and result.season==api.season then streakChanged(p.id,api.getStreak(p.id)) end
                        if v.wins>0 then table.insert(entries,{id=p.id,name=p.name,score=v.wins,streak=v.streak,rev=v.rev}) end
                        if v.last==result.id and p.side==result.winner and table.find({3,5,10,20,30},v.streak) then
                            table.insert(extra,"🔥 "..p.name.." "..v.streak.."연승")
                        end
                    end
                end
                if valid and post(result,key,entries,extra) then status="recorded";break end
                if attempt<3 and task.wait then task.wait(attempt*2) end
            end
            busy[result.id]=nil;done(status)
        end)
    end
    return api
end
return R
