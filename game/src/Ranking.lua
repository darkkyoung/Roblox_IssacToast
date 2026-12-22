-- The server owns every category. No RemoteEvent accepts scores or user-supplied names.
local R={keys={}}
for n=1,4 do
    for d=1,3 do table.insert(R.keys,"P"..n..d) end
end
for i=1,2 do table.insert(R.keys,"B"..i) end
function R.title(k)
    local n=tonumber(k:sub(2,2))
    if k:sub(1,1)=="B" then return n.." vs "..n.." 배틀" end
    return (n==1 and "싱글" or "협동 "..n.."인").." · "..({"쉬움","보통","어려움"})[tonumber(k:sub(3))]
end
function R.merge(prev,entries)
    local rows,old={},{}
    for i,row in ipairs(prev or {}) do rows[i]=row;old[row.id]=i end
    for _,e in ipairs(entries) do
        local i=old[e.id]
        if not i then table.insert(rows,e)
        elseif e.score>rows[i].score or (e.rev or 0)>(rows[i].rev or 0) then rows[i]=e end
    end
    table.sort(rows,function(a,b)
        if a.score~=b.score then return a.score>b.score end
        return a.id<b.id
    end)
    while #rows>10 do table.remove(rows) end
    local notices={}
    for i,row in ipairs(rows) do
        if not old[row.id] or i<old[row.id] then
            for _,e in ipairs(entries) do
                if e.id==row.id then table.insert(notices,row.name.."  ·  "..i.."위 달성!") end
            end
        end
    end
    return rows,notices
end
function R.stat(prev,match,won)
    local old=prev or {wins=0,streak=0,rev=0,ids={}}
    if table.find(old.ids,match) then return old end
    local ids=table.clone(old.ids)
    table.insert(ids,match)
    if #ids>32 then table.remove(ids,1) end
    return {ids=ids,rev=old.rev+1,wins=old.wins+(won and 1 or 0),streak=won and old.streak+1 or 0}
end
function R.open(game,run,task,emit)
    local studio=run:IsStudio()
    local api={boards={},studio=studio}
    local topic="TR07_Boards"
    local db,bus
    local memory,versions,dirty={},{},{}
    local function retry(fn)
        for i=1,3 do
            local ok,v=pcall(fn)
            if ok then return v end
            if i<3 then task.wait(i*1.5) end
        end
        emit(nil,nil,"순위 서버 연결 지연 · 기록이 반영되지 않을 수 있어요")
        return nil
    end
    local function change(k,fn)
        if studio then
            local result=fn(memory[k])
            if result then memory[k]=result end
            return result
        end
        return retry(function() return db:UpdateAsync(k,fn) end)
    end
    local function accept(key,v)
        if not v or v.version<=(versions[key] or -1) then return end
        versions[key]=v.version;api.boards[key]=v.rows
        emit(key,v.rows)
    end
    if not studio then
        db=game:GetService("DataStoreService"):GetDataStore("ToastRush_Top_v07")
        bus=game:GetService("MessagingService")
        task.spawn(function()
            pcall(function()
                bus:SubscribeAsync(topic,function(m)
                    local p=m.Data
                    if type(p)~="table" or p.job==game.JobId or not table.find(R.keys,p.key) then return end
                    dirty[p.key]=true
                    if p.note then emit(nil,nil,p.note) end
                end)
            end)
        end)
        task.spawn(function()
            local i=1
            while true do
                local k=next(dirty)
                if k then dirty[k]=nil else k=R.keys[i];i=i%#R.keys+1 end
                local ok,v=pcall(function() return db:GetAsync(k) end)
                if ok then accept(k,v or {version=0,rows={}}) end
                task.wait(i==1 and 2 or (versions[R.keys[#R.keys]] and 5 or .55))
                -- Refresh even when busy with cross-server invalidations.
                if next(dirty) then
                    local key=R.keys[i];i=i%#R.keys+1
                    local good,value=pcall(function() return db:GetAsync(key) end)
                    if good then accept(key,value or {version=0,rows={}}) end
                end
            end
        end)
    end
    local function same(a,b)
        if not a or #a~=#b then return false end
        for i,row in ipairs(a) do
            local q=b[i]
            if row.id~=q.id or row.score~=q.score or row.rev~=q.rev or row.name~=q.name then return false end
        end
        return true
    end
    local function post(k,entries,extra)
        if #entries==0 then return end
        -- Solo and group personal bests never decrease. A full cached board can
        -- rule out a low score without touching a shared key.
        if k:sub(1,1)=="P" and api.boards[k] and same(api.boards[k],R.merge(api.boards[k],entries)) then return end
        local events
        local v=change(k,function(old)
            local rows
            rows,events=R.merge(old and old.rows,entries)
            if old and same(old.rows,rows) then return nil end
            return {version=(old and old.version or 0)+1,rows=rows}
        end)
        if not v and (not extra or #extra==0) then return end
        if v then accept(k,v) end
        events=events or {}
        for _,m in ipairs(extra or {}) do table.insert(events,m) end
        local note=#events>0 and R.title(k).."   /   "..table.concat(events,"   ·   ") or nil
        if note then emit(nil,nil,note) end
        if bus then pcall(function() bus:PublishAsync(topic,{job=game.JobId,key=k,note=note}) end) end
    end
    function api.settle(r)
        if r.ranked or not r.game or not r.game.finished or r.diff==0 then return end
        r.ranked=true
        if not r.duel then
            if r.game.served<1 or r.game.score<=0 or r.shortTeam then return end
            local ids,names={},{}
            for _,p in ipairs(r.roster) do table.insert(ids,p.id);table.insert(names,p.name) end
            table.sort(ids);table.sort(names)
            task.spawn(post,"P"..#ids..r.diff,{{id=table.concat(ids,"_"),name=table.concat(names," + "),score=r.game.score}})
            return
        end
        local a,b=r.teams[1],r.teams[2]
        local winner=r.forfeit and 3-r.forfeit or a.score==b.score and 0 or a.score>b.score and 1 or 2
        r.winner=winner
        if winner==0 or a.served+b.served==0 then return end
        local key="B"..r.duel
        local match=(game.JobId or "test").."_"..r.id
        task.spawn(function()
            local entries,extra={},{}
            for _,p in ipairs(r.roster) do
                local stat=change(key.."_"..p.id,function(old) return R.stat(old,match,p.side==winner) end)
                if stat then
                    if p.player.SetAttribute then p.player:SetAttribute("RushStreak",stat.streak) end
                    if stat.wins>0 then
                        table.insert(entries,{id=p.id,name=p.name,score=stat.wins,streak=stat.streak,rev=stat.rev})
                    end
                    if table.find({3,5,10,20,30},stat.streak) then table.insert(extra,"🔥 "..p.name.." "..stat.streak.."연승") end
                end
            end
            post(key,entries,extra)
        end)
    end
    return api
end
return R
