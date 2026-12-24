--!nolint UnknownGlobal
-- Server-only rooms. All decisions and inventories live here, never on the client.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Physics = game:GetService("PhysicsService")
local G = require(RS:WaitForChild("Game"))
local L = require(RS:WaitForChild("Layout")).setup(G)
local remote = RS:WaitForChild("CounterEvent")
local shop = workspace:WaitForChild("Shop")
local venues=game:GetService("ServerStorage"):WaitForChild("Venues")
local rooms, links, limits, ready = {}, {}, {}, {}
local E=G.Economy
local P=require(RS:WaitForChild("Profiles"))
local Griddles=require(RS:WaitForChild("Griddles"))
-- Only an explicit matching universe ID on this server script enables the private QA stores.
local qaId=script and script:GetAttribute("QAUniverseId")
local useQA=type(qaId)=="number" and qaId>0 and qaId==game.GameId
local db,rankDB,bus
if useQA then
    local ok=pcall(function()
        local ds=game:GetService("DataStoreService")
        db=ds:GetDataStore("ToastRush_Profile_080_QA")
        rankDB=ds:GetDataStore("ToastRush_Top_080_QA")
        bus=game:GetService("MessagingService")
    end)
    if not ok then
        local function unavailable() error("private QA storage unavailable") end
        db={GetAsync=unavailable,UpdateAsync=unavailable};rankDB=db;bus=nil
    end
end
local records=useQA and {available=false} or require(RS:WaitForChild("Records")).open(RunService,function() return game:GetService("DataStoreService") end)
local function clock() return workspace:GetServerTimeNow() end
local rank=require(RS:WaitForChild("Ranking")).open(game,RunService,task,function(k,rows,note,meta)
    local packet=table.clone(meta or {})
    packet.rank=true;packet.key=k;packet.rows=rows;packet.note=note
    for p in pairs(ready) do remote:FireClient(p,packet) end
end,{clock=clock,store=rankDB,bus=bus})
local profiles=P.open(db,clock,task,RunService:IsStudio() and not useQA)
local accounts={}
local pending={}
local closing=false
local loaded,trained={},{}
local serial, highs = 0, {}
-- Studio has no JobId; use an instance-scoped prefix for result IDs.
local sessionId=(game.JobId and game.JobId~="" and game.JobId or "studio_"..tostring(math.floor(clock()*1000)))
local function id(p) return tostring(p.UserId) end
local function root(p) return p.Character and p.Character:FindFirstChild("HumanoidRootPart") end
local function memberNames(room)
    local out={}
    if room then for _,p in ipairs(room.people) do table.insert(out,p.DisplayName) end end
    return out
end
local function waiting(d,duel)
    for _,r in pairs(rooms) do
        if not r.game and r.diff==d and r.duel==duel and #r.people<r.limit then return r end
    end
    return nil
end
local function team(r,p)
    return r.teams[r.side[p] or 1]
end
local function base(r,p)
    return r.offset+((r.side[p] or 1)-1)*160
end
local function origin(r,p)
    local s=team(r,p)
    if not s then return base(r,p),0 end
    local station=L.station(s.players,s.seats[id(p)] or 1)
    return base(r,p)+station.x,station.z
end
local function snapshot(r,p,s)
    local state=table.clone(s)
    local lane=G.counter(s,s.seats[id(p)] or 1)
    state.bins,state.places,state.locks,state.supply=lane.bins,lane.places,lane.locks,lane.supply
    local function opened(i)
        for who,m in pairs(s.mode) do if m=="Fridge" and s.seats[who]==i then return true end end
        return false
    end
    state.opened=opened(s.seats[id(p)] or 1)
    state.lanes,state.seed,state.metrics,state.economy=nil,nil,nil,nil
    state.base=base(r,p)
    local current=L.station(s.players,s.seats[id(p)] or 1)
    state.fridge,state.prep=current.fridge,current.prep
    if not current.fridge then state.supply=nil end
    state.pageCount=math.max(1,math.ceil(#s.orders/3))
    state.page=math.clamp(r.page[p] or 1,1,state.pageCount)
    r.page[p]=state.page
    state.total=#s.orders
    state.orders={}
    for i=(state.page-1)*3+1,math.min(#s.orders,state.page*3) do table.insert(state.orders,s.orders[i]) end
    state.other={}
    for i=1,s.players do
        if i~=(s.seats[id(p)] or 1) then
            local t=G.counter(s,i)
            local a=L.station(s.players,i)
            table.insert(state.other,{i=i,visualVersion=t.visualVersion,dx=state.base+a.x,dz=a.z,bins=t.bins,places=t.places,
                prep=a.prep,fridge=a.fridge,level=s.level,binCap=s.binCap,
                supply=a.fridge and t.supply or nil,opened=a.fridge and opened(i) or false})
        end
    end
    return state
end
local function send(p,note,fx)
    if not ready[p] then return end
    local r=links[p]
    local packet={phase="home",room=0,offset=0,best=highs[p] or 0}
    local account=accounts[p]
    if account and (not r or r.result) then
        packet.profile=P.view(account.profile,account.status,profiles)
        packet.shopMessage=account.message
        packet.purchasePending=account.buying
    end
    if r then
        local s=team(r,p)
        packet.phase=not s and "queue" or s.finished and "end" or "play"
        packet.room=r.id;packet.offset,packet.z=origin(r,p);packet.diff=r.diff
        packet.names=memberNames(r);packet.host=r.people[1]==p
        packet.season=r.season
        packet.countdown=r.deadline;packet.duel=r.duel;packet.limit=r.limit
        packet.minimum=r.minimum;packet.introUntil=r.introUntil;packet.tutorialReturn=r.tutorialReturn
        if s then
            packet.state=snapshot(r,p,s)
            if r.result then
                packet.result=r.result
                packet.payout=r.payouts and r.payouts[id(p)]
                packet.payoutStatus=r.payment and r.payment[id(p)]
                packet.recordStatus=r.recordStatus or "pending"
                packet.temporary=rank.temporary
                packet.newBest=r.newBest and r.newBest[id(p)] or false
            end
            if r.duel then
                packet.side=r.side[p]
                packet.rival=r.teams[3-r.side[p]].score
                packet.forfeit=r.forfeit
                if r.winner and r.winner>0 then
                    packet.winners={}
                    for _,chef in ipairs(r.roster) do
                        if chef.side==r.winner then table.insert(packet.winners,{name=chef.name,id=chef.id}) end
                    end
                end
            end
            if fx and (fx.side~=r.side[p] or fx.lane~=s.seats[id(p)]) then fx=nil end
        end
    else
        packet.q={}
        for d=1,3 do local w=waiting(d); packet.q[d]=w and #w.people or 0 end
    end
    remote:FireClient(p,packet,note,fx)
end
local function remember(a,value)
    if value and (not a.profile or a.profile.revision<=value.revision) then
        a.profile=value;a.status="ready"
    end
end
local firstSync
local function loadAccount(p)
    local a=accounts[p]
    if not a or a.loading then return end
    a.loading=true;a.status="loading"
    task.spawn(function()
        local value,status=profiles.load(id(p))
        if accounts[p]~=a then return end
        a.loading=false
        if value then
            remember(a,value)
            highs[p]=math.max(highs[p] or 0,value.best)
            if value.trained then trained[p]=true end
        elseif not a.profile then a.status=status end
        if a.wantSync then a.wantSync=nil;firstSync(p) else send(p) end
    end)
end
local function processPayment(job)
    if job.running then return end
    job.running=true
    task.spawn(function()
        local value,status=profiles.commit(job.uid,job.tx)
        local paid=status=="committed" or status=="repeat"
        job.running=false
        job.attempts+=1
        if paid or status~="failed" or job.attempts>=6 then
            pending[job.tx.id]=nil
        else
            job.retryAt=clock()+math.min(60,2^job.attempts)
        end
        local r=job.room
        r.payment[job.uid]=paid and "paid" or pending[job.tx.id] and "retry" or "failed"
        for p,a in pairs(accounts) do
            if id(p)==job.uid then
                remember(a,value)
                if not r.settling or links[p]~=r then send(p) end
            end
        end
    end)
end
local function pay(room,result)
    room.payment={}
    room.payouts=E.plan(result,room.teams,room.departed or {})
    for _,chef in ipairs(result.roster) do
        local uid=chef.id
        local reward=room.payouts[uid]
        if result.difficulty==0 or reward and reward.active and reward.amount>0 then
            local tx={id=result.id.."/"..uid,at=result.closed,kind=result.difficulty==0 and "tutorial" or "reward",reward=reward}
            local job={room=room,tx=tx,uid=uid,attempts=0,retryAt=clock()}
            room.payment[uid]="pending";pending[tx.id]=job
            processPayment(job)
        else room.payment[uid]="none" end
    end
end
local function buy(p,key,sequence,practice)
    local a=accounts[p]
    if not a or not a.profile or a.status~="ready" or a.buying or closing then return end
    local product,number=key:match("^(%a+):([23])$")
    local tier=tonumber(number)
    if practice then
        if not profiles.practice or a.profile.practice then return end
    elseif not product or not E.catalog[product] or a.profile.equipment[product]+1~=tier then return
    elseif a.profile.coins<E.catalog[product].prices[tier-1] then
        a.message="코인이 부족해요";send(p);return
    end
    a.buying=true;a.message="처리 중…";send(p)
    local tx={id=sessionId.."/buy/"..id(p).."/"..a.serial.."/"..sequence,at=clock(),
        kind=practice and "practice" or "buy",key=product,level=tier}
    task.spawn(function()
        local value,status=profiles.commit(id(p),tx)
        if accounts[p]~=a then return end
        a.buying=false;remember(a,value)
        if status=="committed" or status=="repeat" then
            a.message=practice and "연습 코인을 받았어요" or E.catalog[product].name.." Lv."..tier.." 장착 완료"
        elseif status=="failed" or status=="schema" then
            a.status="failed";a.message="저장 확인 실패 · 다시 불러오세요"
        else
            a.message=status=="poor" and "코인이 부족해요" or "변경된 잔액과 장비를 확인하세요"
        end
        send(p)
    end)
end
local function settle(room)
    if room.result or not room.game or not room.game.finished then return end
    local result=G.Operations.result(room,sessionId.."_"..room.id,room.season)
    if not result then return end
    room.newBest={}
    if not room.duel and room.diff>0 then
        for _,p in ipairs(room.people) do
            local last=highs[p] or 0
            if room.game.score>last then room.newBest[id(p)]=true end
        end
    end
    room.recordStatus="pending"
    pay(room,result)
    if RunService:IsStudio() and result.difficulty>0 then
        for side,r in ipairs(result.teams) do
            print(string.format("[Toast Rush QA] %s S%d mode=%d diff=%d chefs=%d side=%d duration=%.1fs stage=%d score=%d served=%d orders=%d issued=%d wrong=%d missed=%d food/min=%.2f issued/min=%.2f missed/min=%.2f mean=%.1fs p90%s%ds queueMax=%d queueFull=%.1f%% prep=%d refills=%d packPick=%d",
                result.id,result.season,result.duel,result.difficulty,result.players,side,r.elapsed,r.stage,r.score,r.served,r.completed,r.issued,r.wrong,r.missed,r.foodsPerMinute,r.issuedPerMinute,r.missedPerMinute,r.meanOrder,r.p90Overflow and ">=" or "<=",r.p90,r.maxQueue,100*r.fullRatio,r.prepStarts,r.refills,r.transfers))
        end
    end
    rank.settle(result,function(status)
        room.recordStatus=status
        -- A synchronous memory settlement is included in the following announce packet.
        if not room.settling and status~="pending" then
            for _,p in ipairs(room.people) do if links[p]==room then send(p) end end
        end
    end,function(user,streak)
        for _,p in ipairs(room.people) do
            if id(p)==user and p.SetAttribute and links[p]==room then p:SetAttribute("RushStreak",streak) end
        end
    end)
end
local function mount(room)
    for side,s in ipairs(room.teams) do
        if room.surface[side]~=s.level then
            local model=room.venue[side]
            for i=1,s.players do
                Griddles.mount(model,L,s.players,i,room.offset+(side-1)*160,s.level)
            end
            room.surface[side]=s.level
        end
    end
end
local function announce(room,actor,note,fx)
    if room.game then mount(room) end
    room.settling=true;settle(room);room.settling=false
    for _,p in ipairs(room.people) do
        local s=team(room,p)
        if s and s.finished and not room.duel then
            local last=highs[p] or 0
            local completed=trained[p]
            if room.diff==0 then trained[p]=true else highs[p]=math.max(last,s.score) end
            if records.available and (trained[p]~=completed or (highs[p] or 0)>last) then
                task.spawn(records.save,id(p),trained[p]==true,highs[p] or 0)
            end
        end
        send(p,if p==actor then note else nil,fx)
    end
end
local function lobbyUpdate()
    for p in pairs(ready) do if not links[p] then send(p) end end
end
local function relocate(p)
    local r=links[p]
    local part=root(p)
    if not part then return end
    local playing=r and team(r,p)
    part.Anchored=r~=nil and (not playing or playing.finished or playing.cooks[id(p)]==true)
    part.AssemblyLinearVelocity=Vector3.zero
    part.AssemblyAngularVelocity=Vector3.zero
    if playing then
        local x,z=origin(r,p)
        part.CFrame=CFrame.new(x,3.25,z+4.9)
    else
        part.CFrame=CFrame.new(((p.UserId%5)-2)*2.2,3.25,L.spawnZ+(r and 5 or 0))
    end
end
local function afterChange(r)
    if r.game then
        local finished=r.game.finished
        for _,p in ipairs(r.people) do
            local hrp=root(p)
            if hrp then hrp.Anchored=finished or team(r,p).cooks[id(p)]==true end
        end
    end
end
local function tickRoom(r,now)
    local changed=false
    for _,s in ipairs(r.teams) do if G.tick(s,now) then changed=true end end
    return changed
end
local function leave(p)
    local r=links[p]
    if not r then return end
    links[p]=nil
    if r.game then
        local s=team(r,p)
        local now=clock()
        tickRoom(r,now)
        if not s.finished then r.shortTeam=true;r.departed[id(p)]=true end
        G.leave(s,id(p),now)
        s.seats[id(p)]=nil
        if r.duel and not r.game.finished then
            r.forfeit=r.side[p]
            for _,t in ipairs(r.teams) do G.finish(t,now,"forfeit") end
        end
    end
    r.settling=true;settle(r);r.settling=false
    table.remove(r.people,table.find(r.people,p))
    r.side[p],r.page[p]=nil,nil
    if #r.people==0 then
        rooms[r.slot]=nil
        for _,m in ipairs(r.models) do m:Destroy() end
    else
        r.deadline=nil
        afterChange(r)
        announce(r)
    end
end
-- Static solo at origin. Each other team receives just one prebuilt venue.
local function buildRoom(r,x,n)
    if x==0 then return shop end
    local model=n==1 and shop or venues:FindFirstChild("Team"..n)
    local clone=assert(model):Clone()
    clone.Name="Shop"..r.id.."_"..#r.models
    clone:PivotTo(CFrame.new(x,0,0)*clone:GetPivot())
    clone.Parent=workspace
    table.insert(r.models,clone)
    return clone
end
local function equipmentFor(player)
    local a=accounts[player]
    return a and a.profile and a.profile.equipment or {}
end
local function start(r)
    if r.game or #r.people<r.minimum or (r.duel and #r.people~=r.limit) then return end
    local now=clock()
    if r.diff~=0 then r.introUntil=now+3 end
    local startAt=r.introUntil or now
    rank.rotate(now);r.season=rank.season
    local n=r.duel or #r.people
    if n>1 or r.duel then r.offset+=130 end
    for side=1,(r.duel and 2 or 1) do
        local profiles={}
        for i,p in ipairs(r.people) do
            if not r.duel or (i-1)%2+1==side then table.insert(profiles,equipmentFor(p)) end
        end
        r.teams[side]=G.new(r.diff,startAt,n,r.duel~=nil,r.id*101,profiles)
        r.venue[side]=buildRoom(r,r.offset+(side-1)*160,n)
    end
    r.roster={}
    r.game=r.teams[1]
    r.deadline=nil
    for i,p in ipairs(r.people) do
        r.side[p]=r.duel and (i-1)%2+1 or 1
        table.insert(r.roster,{id=id(p),name=p.Name or p.DisplayName,side=r.side[p],player=p})
        local s=team(r,p)
        G.seat(s,id(p),r.duel and math.ceil(i/2) or i)
        G.act(s,id(p),"enter","",now)
        relocate(p)
    end
    announce(r)
    lobbyUpdate()
end
local function join(p,diff,solo,duel)
    leave(p)
    local r=not solo and waiting(diff,duel)
    if not r then
        local slot=1
        while rooms[slot] do slot+=1 end
        serial+=1
        r={slot=slot,id=serial,offset=(slot-1)*L.stride,diff=diff,people={},teams={},side={},page={},
            models={},venue={},surface={},departed={},duel=duel,limit=duel and duel*2 or (solo and 1 or 4),
            minimum=duel and duel*2 or (solo and 1 or 2)}
        rooms[slot]=r
    end
    links[p]=r
    table.insert(r.people,p)
    if solo then start(r) else
        if #r.people==r.limit then r.deadline=clock()+4 end
        relocate(p)
        announce(r);lobbyUpdate()
    end
end
local function visit(p,i)
    local dest=L.shops[i]
    local hrp=root(p)
    if dest and hrp and not links[p] and L.inStreet(hrp.Position) then
        if dest.duel then
            -- Pull back from the automatic door once so closing the menu works.
            if L.near(hrp.Position,true)==i then hrp.CFrame=CFrame.new(dest.x,3.25,L.back-4.5)*CFrame.Angles(0,math.pi,0) end
            send(p,nil,{choose=dest.duel})
        else join(p,dest.diff,not dest.team) end
    end
end
firstSync=function(p)
    if not ready[p] then
        ready[p]=true
        local packet=rank.snapshot();packet.rank=true;remote:FireClient(p,packet)
        if trained[p] then relocate(p);send(p) else join(p,0,true) end
    else local packet=rank.snapshot();packet.rank=true;remote:FireClient(p,packet);send(p) end
end
local lastSeasonTest=-math.huge
local allowed={click=true,flip=true,enter=true,exit=true,discard=true,cancel=true}
remote.OnServerEvent:Connect(function(p,op,key,roomId,expected,sequence,handId,seatId,context,requested)
    if type(op)~="string" or #op>16 or type(key)~="string" or #key>40 then return end
    local now=clock()
    local b=limits[p] or {last=now,n=30,seq=0}
    limits[p]=b
    b.n=math.min(30,b.n+(now-b.last)*18)
    b.last=now
    if b.n<1 then return end
    b.n-=1
    if op=="sync" then
        local a=accounts[p]
        if a and a.loading and not ready[p] then a.wantSync=true;return end
        if a then firstSync(p) end
        return
    end
    local r=links[p]
    if not ready[p] or (r and r.id or 0)~=roomId then return end
    if type(sequence)~="number" or sequence~=math.floor(sequence) or sequence<=b.seq or sequence>1e10 then return end
    b.seq=sequence
    if r and r.tutorialReturn then return end
    if op=="purchase" or op=="practice" or op=="reloadProfile" then
        if r or not accounts[p] then return end
        if op=="reloadProfile" then
            if accounts[p].status~="ready" and now-(b.lastLoad or -10)>4 then
                b.lastLoad=now;accounts[p].message=nil;loadAccount(p)
            end
        else buy(p,key,sequence,op=="practice") end
        return
    end
    if accounts[p] and (accounts[p].buying or accounts[p].loading) and not r then return end
    if op=="seasonTest" and not r and RunService:IsStudio() and not useQA and now-lastSeasonTest>=3 then
        for _,room in pairs(rooms) do
            if room.game and not room.game.finished then send(p,"다른 플레이어가 영업 중이에요");return end
        end
        lastSeasonTest=now;rank.advance()
    elseif op=="visit" and key:match("^[1-8]$") then
        visit(p,tonumber(key))
    elseif op=="battle" and key:match("^[12][123]$") and (not r or r.game and r.game.finished) then
        join(p,tonumber(key:sub(2,2)),false,tonumber(key:sub(1,1)))
    elseif op=="finish" and r and r.game and not r.duel and r.people[1]==p then
        if (not r.introUntil or now>=r.introUntil) and G.finish(r.game,now) then afterChange(r);announce(r) end
    elseif op=="page" and r and r.game then
        local pages=math.max(1,math.ceil(#team(r,p).orders/3))
        r.page[p]=(r.page[p] or 1)%pages+1
        send(p)
    elseif op=="home" and r then
        leave(p);relocate(p);lobbyUpdate()
    elseif op=="solo" or op=="team" then
        if r and not (r.game and r.game.finished) then return end
        if not key:match("^[0123]$") or (op=="team" and key=="0") then return end
        join(p,tonumber(key),op=="solo")
    elseif op=="start" and r and not r.duel and not r.game and r.people[1]==p then
        if #r.people>=r.minimum then start(r) else send(p,"협동은 2명 이상 모여야 시작할 수 있어요") end
    elseif r and r.game and not r.game.finished and allowed[op] then
        local s=team(r,p)
        if r.introUntil and now<r.introUntil then return end
        local hrp=root(p)
        local human=p.Character and p.Character:FindFirstChild("Humanoid")
        if not hrp or not human or human.Health<=0 then return end
        -- Reject inputs still targeting the previous counter or a replaced item.
        if seatId~=(s.seats[id(p)] or 1) then send(p,"조리대가 바뀌었어요");return end
        local held=s.hands[id(p)]
        if context~=(s.mode[id(p)] or "") then send(p,"현재 화면에서 다시 선택하세요");return end
        if (G.Supply.hand(held) or key=="Prep" or key:match("^Cold_") or key:match("^Bin_"))
            and handId~=(held and held.id or -1) then send(p,"손에 든 재료를 확인하세요");return end
        if (op=="cancel" or op=="discard" or (op=="click" and key=="Waste"))
            and (not held or handId~=held.id) then
            send(p,"버리거나 돌려놓을 재료를 다시 확인하세요");return
        end
        local v=hrp.Position
        local index=tonumber(key:match("^Guest_(%d+)$") or "")
        if index and (index<1 or index>3 or key~="Guest_"..index) then return end
        local dx=v.X-base(r,p)
        local prior=s.seats[id(p)] or 1
        local seat=prior
        local walking=not s.cooks[id(p)]
        if requested~=nil and (type(requested)~="number" or requested%1~=0 or requested<1 or requested>s.players) then return end
        if op=="enter" and walking then
            if key~="" and key~="Prep" and key~="Fridge" then return end
            if held and (not G.Supply.hand(held) or key=="Fridge" or (key=="Prep" and held.kind~="RawBundle")) then
                send(p,"손에 든 물건을 먼저 전달하거나 보관하세요");return
            end
            seat=requested or L.closest(s.players,dx,v.Z,key)
        elseif walking and not held and op=="click" and key:match("^Pass_[12]$") then
            seat=requested or prior
        elseif requested and requested~=prior then return end
        if not L.allowed(s.players,seat,dx,v.Y,v.Z,op,key,not walking) then
            send(p,"해당 시설 앞으로 조금 더 가까이 와 주세요");return
        end
        if op=="click" or op=="flip" or op=="clear" then
            if type(expected)~="number" or expected~=math.floor(expected) or math.abs(expected)>1e9 then return end
        end
        local changed=tickRoom(r,now)
        if s.finished then afterChange(r);announce(r);return end
        local prev=s.served
        local who=s.hands[id(p)]
        local target=index and "Guest_"..(index+3*((r.page[p] or 1)-1)) or key
        if prior~=seat and not G.seat(s,id(p),seat) then return end
        local ok,note=G.act(s,id(p),op,target,now,expected)
        if ok then
            afterChange(r)
            local fx={side=r.side[p],lane=s.seats[id(p)],op=op,key=key,user=id(p),held=who and who.kind,served=s.served>prev}
            if s.finished and r.diff==0 then
                trained[p]=true
                if records.available then task.spawn(records.save,id(p),true,highs[p] or 0) end
                r.tutorialReturn=now+3.4
                afterChange(r);announce(r,p,"첫 주문 성공!",fx)
            else
                announce(r,p,note,fx)
            end
        else
            if prior~=seat then s.seats[id(p)]=prior end
            if changed then announce(r) end
            send(p,note or "다시 선택해 주세요")
        end
    end
end)
Physics:RegisterCollisionGroup("CounterChefs")
Physics:CollisionGroupSetCollidable("CounterChefs","CounterChefs",false)
local function char(p,c)
    local function setGroup(a)
        if a:IsA("BasePart") then a.CollisionGroup="CounterChefs" end
    end
    c.DescendantAdded:Connect(setGroup)
    for _,a in ipairs(c:GetDescendants()) do setGroup(a) end
    local h=c:WaitForChild("Humanoid",10)
    local part=c:WaitForChild("HumanoidRootPart",10)
    if not (part and h) or p.Character~=c then return end
    h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None
    h.WalkSpeed=13
    relocate(p)
    h.Died:Connect(function()
        if p.Character~=c then return end
        local r=links[p]
        if r and r.game and not r.game.finished then
            G.leave(team(r,p),id(p),clock());announce(r)
        end
    end)
    send(p)
end
local joinSerial=0
local function added(p)
    joinSerial+=1
    accounts[p]={serial=joinSerial}
    loadAccount(p)
    if p.SetAttribute then
        task.spawn(function()
            local streak=rank.getStreak(id(p))
            if accounts[p] then p:SetAttribute("RushStreak",streak) end
        end)
    end
    if records.available then
        local token={}
        loaded[p]=token
        task.spawn(function()
            local done,score=records.load(id(p))
            if loaded[p]~=token then return end
            loaded[p]=nil
            highs[p]=math.max(highs[p] or 0,score)
            if done and not trained[p] then
                trained[p]=true
                local r=links[p]
                if r and r.diff==0 and r.game and r.game.revision==1 and not r.game.finished then
                    leave(p);relocate(p);send(p)
                end
            end
        end)
    end
    p.CharacterAdded:Connect(function(c) char(p,c) end)
    if p.Character then task.spawn(char,p,p.Character) end
end
rank.onSeason(function()
    for p in pairs(ready) do if p.SetAttribute then p:SetAttribute("RushStreak",0) end end
end)
Players.PlayerAdded:Connect(added)
for _,p in ipairs(Players:GetPlayers()) do added(p) end
Players.PlayerRemoving:Connect(function(p)
    ready[p]=nil;loaded[p]=nil;trained[p]=nil;accounts[p]=nil;leave(p);limits[p]=nil;highs[p]=nil;lobbyUpdate()
end)
local nextTick=0
RunService.Heartbeat:Connect(function()
    local now=clock()
    if now<nextTick then return end
    nextTick=now+.12
    rank.poll(now)
    for _,job in pairs(pending) do
        if not job.running and now>=job.retryAt then processPayment(job) end
    end
    for p in pairs(ready) do
        if not links[p] and accounts[p] and not accounts[p].buying and not accounts[p].loading then
            local part=root(p)
            if part then
                local pos=part.Position
                if pos.Y< -6 or math.abs(pos.X)>78 or pos.Z>L.back+5 or pos.Z<L.front-8 then
                    relocate(p)
                else
                    local door=L.near(pos,true)
                    if door then visit(p,door) end
                end
            end
        end
    end
    for _,r in pairs(rooms) do
        local s=r.game
        if not s and r.deadline and r.deadline<=now then start(r)
        elseif s and r.tutorialReturn and now>=r.tutorialReturn then
            local p=r.people[1]
            if p then leave(p);relocate(p);send(p,"첫 주문 성공!  가게를 선택하세요");lobbyUpdate() end
        elseif s and not s.finished and (not r.introUntil or now>=r.introUntil) then
            for _,p in ipairs(r.people) do
                local hrp=root(p)
                if hrp then
                    local v=hrp.Position
                    if not L.inside(team(r,p).players,v.X-base(r,p),v.Y,v.Z) then relocate(p) end
                end
            end
            if tickRoom(r,now) then afterChange(r);announce(r) end
        end
    end
end)
if useQA then
    game:BindToClose(function()
        closing=true
        local untilAt=clock()+22
        repeat
            local running=false
            for _,a in pairs(accounts) do if a.buying then running=true end end
            for _,job in pairs(pending) do
                if not job.running then processPayment(job) end
            end
            if not next(pending) and not running then break end
            task.wait(.35)
        until clock()>=untilAt
    end)
end
print("[Toast Rush] Counter open",useQA and "PRIVATE QA" or "TEMPORARY", "v0.8.0")
