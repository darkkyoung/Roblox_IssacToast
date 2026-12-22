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
local rooms, links, limits, ready = {}, {}, {}, {}
local records=require(RS:WaitForChild("Records")).open(RunService,function() return game:GetService("DataStoreService") end)
local rank=require(RS:WaitForChild("Ranking")).open(game,RunService,task,function(k,rows,note)
    for p in pairs(ready) do remote:FireClient(p,{rank=true,key=k,rows=rows,note=note}) end
end)
local loaded,trained={},{}
local serial, highs = 0, {}
local function clock() return workspace:GetServerTimeNow() end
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
    return base(r,p)+((s and s.seats[id(p)] or 1)-1)*L.pitch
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
    state.lanes,state.seed=nil,nil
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
            table.insert(state.other,{dx=base(r,p)+(i-1)*L.pitch,bins=t.bins,places=t.places,level=s.level,
                supply=t.supply,opened=opened(i),hands={},cooks={},orders={},mode={},reserve=s.reserve})
        end
    end
    return state
end
local function send(p,note,fx)
    if not ready[p] then return end
    local r=links[p]
    local packet={phase="home",room=0,offset=0,best=highs[p] or 0}
    if r then
        local s=team(r,p)
        packet.phase=not s and "queue" or s.finished and "end" or "play"
        packet.room=r.id;packet.offset=origin(r,p);packet.diff=r.diff
        packet.names=memberNames(r);packet.host=r.people[1]==p
        packet.countdown=r.deadline;packet.duel=r.duel;packet.limit=r.limit
        packet.minimum=r.minimum;packet.introUntil=r.introUntil;packet.tutorialReturn=r.tutorialReturn
        if s then
            packet.state=snapshot(r,p,s)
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
local function announce(room,actor,note,fx)
    rank.settle(room)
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
        part.CFrame=CFrame.new(origin(r,p),3.25,4.9)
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
        if not s.finished then r.shortTeam=true end
        G.leave(s,id(p),now)
        s.seats[id(p)]=nil
        if r.duel and not r.game.finished then
            r.forfeit=r.side[p]
            for _,t in ipairs(r.teams) do G.finish(t,now) end
        end
    end
    rank.settle(r)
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
-- Join cafe bays along X. Only exterior side walls survive. Trim the far
-- neighborhood backdrop so adjacent cloned storefronts cannot overlap.
local function bay(r,x,i,n)
    if x==0 then return end
    local clone=shop:Clone()
    clone.Name="Shop"..r.id.."_"..#r.models
    if n>1 then
        for _,group in ipairs(clone:GetChildren()) do
            local walls=group.Name=="Walls"
            local outside=group.Name=="Neighbors" or group.Name=="Street" or group.Name=="Sidewalk"
            if walls or outside then
                for _,part in ipairs(group:GetChildren()) do
                    if part:IsA("BasePart") then
                        local dx=part.Position.X
                        if (i>1 and dx<0 or i<n and dx>0) and
                            (walls and math.abs(dx)>11 or outside and math.abs(dx)>L.pitch/2) then part:Destroy()
                        elseif outside and part.Size.X>L.pitch then
                            part.Size=Vector3.new(L.pitch,part.Size.Y,part.Size.Z)
                        end
                    end
                end
            end
        end
    end
    clone:PivotTo(CFrame.new(x,0,0)*clone:GetPivot())
    clone.Parent=workspace
    table.insert(r.models,clone)
end
local function start(r)
    if r.game or #r.people<r.minimum or (r.duel and #r.people~=r.limit) then return end
    local now=clock()
    if r.diff~=0 then r.introUntil=now+3 end
    local startAt=r.introUntil or now
    local n=r.duel or #r.people
    if n>1 or r.duel then r.offset+=130 end
    for side=1,(r.duel and 2 or 1) do
        r.teams[side]=G.new(r.diff,startAt,n,r.duel~=nil,r.id*101)
        for i=1,n do bay(r,r.offset+(side-1)*160+(i-1)*L.pitch,i,n) end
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
            models={},duel=duel,limit=duel and duel*2 or (solo and 1 or 4),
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
local allowed={click=true,flip=true,enter=true,exit=true,discard=true,cancel=true}
remote.OnServerEvent:Connect(function(p,op,key,roomId,expected,sequence,handId,seatId,context)
    if type(op)~="string" or #op>16 or type(key)~="string" or #key>40 then return end
    local now=clock()
    local b=limits[p] or {last=now,n=30,seq=0}
    limits[p]=b
    b.n=math.min(30,b.n+(now-b.last)*18)
    b.last=now
    if b.n<1 then return end
    b.n-=1
    if op=="sync" then
        if not ready[p] then
            ready[p]=true
            remote:FireClient(p,{rank=true,all=rank.boards,studio=rank.studio})
            if trained[p] then relocate(p);send(p) else join(p,0,true) end
        else send(p) end
        return
    end
    local r=links[p]
    if not ready[p] or (r and r.id or 0)~=roomId then return end
    if type(sequence)~="number" or sequence~=math.floor(sequence) or sequence<=b.seq or sequence>1e10 then return end
    b.seq=sequence
    if r and r.tutorialReturn then return end
    if op=="visit" and key:match("^[1-8]$") then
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
        local dx=v.X-origin(r,p)
        if op=="enter" and (not held or G.Supply.hand(held)) and not s.cooks[id(p)] then
            if key~="" and key~="Prep" and key~="Fridge" then return end
            if held and (key=="Fridge" or (key=="Prep" and held.kind~="RawBundle")) then
                send(p,"들고 있는 묶음을 먼저 사용하거나 보관하세요");return
            end
            local seat=math.clamp(math.floor((v.X-base(r,p))/L.pitch+.5)+1,1,s.players)
            dx=v.X-base(r,p)-(seat-1)*L.pitch
            if L.canReach(dx,v.Y,v.Z,op,key,false) then G.seat(s,id(p),seat) end
        end
        if not L.canReach(dx,v.Y,v.Z,op,key,s.cooks[id(p)]) then
            send(p,"카운터에 조금 더 가까이 와 주세요");return
        end
        if op=="click" or op=="flip" or op=="clear" then
            if type(expected)~="number" or expected~=math.floor(expected) or math.abs(expected)>1e9 then return end
        end
        local changed=tickRoom(r,now)
        if s.finished then afterChange(r);announce(r);return end
        local prev=s.served
        local who=s.hands[id(p)]
        local target=index and "Guest_"..(index+3*((r.page[p] or 1)-1)) or key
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
local function added(p)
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
Players.PlayerAdded:Connect(added)
for _,p in ipairs(Players:GetPlayers()) do added(p) end
Players.PlayerRemoving:Connect(function(p)
    ready[p]=nil;loaded[p]=nil;trained[p]=nil;leave(p);limits[p]=nil;highs[p]=nil;lobbyUpdate()
end)
local nextTick=0
RunService.Heartbeat:Connect(function()
    local now=clock()
    if now<nextTick then return end
    nextTick=now+.12
    for p in pairs(ready) do
        if not links[p] then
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
                    if v.Y< -8 or math.abs(v.X-base(r,p)-(team(r,p).players-1)*L.pitch/2)>team(r,p).players*L.pitch/2+1 or v.Z>22 or v.Z< -5 then relocate(p) end
                end
            end
            if tickRoom(r,now) then afterChange(r);announce(r) end
        end
    end
end)
print("[Toast Rush] Counter open")
