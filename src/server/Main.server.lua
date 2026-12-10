local storage=game:GetService("ReplicatedStorage")
local players=game:GetService("Players")
local http=game:GetService("HttpService")
local clock=function() return workspace:GetServerTimeNow() end
local stage="modules"
local function boot()
    local D={}
    for _,folder in ipairs({assert(storage:FindFirstChild("Toast")),script.Parent}) do
        for _,module in ipairs(folder:GetChildren()) do
            if module:IsA("ModuleScript") then
                assert(not D[module.Name],"Duplicate module "..module.Name)
                D[module.Name]=require(module)
            end
        end
    end
    stage="geometry & rooms"
    local world=assert(workspace:FindFirstChild("Blockout"),"Missing Blockout")
    local peers,last,ready={},{},{}
    local pendingWrites=0
    local studio=game:GetService("RunService"):IsStudio()
    local memory=studio and not D.Config.studioProfilePersistence
    local adapter=if memory then D.PlayerProfile.memory() else D.PlayerProfile.data(function()
        return game:GetService("DataStoreService"):GetDataStore(if studio then "ToastRush_StudioQA_v1" else "ToastRush_Profile_v1")
    end)
    local profile=D.PlayerProfile.new(adapter,task.wait,warn)
    players.CharacterAutoLoads=false
    local transport=D.LocalTransport(world,peers,D.Interaction,D.KitchenInstances(world))
    local rooms,net,count=D.Bootstrap(D,world,storage,Instance.new,transport,
        function() return http:GenerateGUID(false) end,warn)
    stage="handlers"
    local function send(id,force)
        local player=peers[id]
        if not player or not ready[id] then return end
        local stamp=rooms.stamp(id)
        if force or last[id]~=stamp then
            net.StateSnapshot:FireClient(player,rooms.view(id))
            last[id]=stamp
        end
    end
    rooms.onComplete(function(id)
        local owner=peers[id]
        pendingWrites+=1
        task.spawn(function()
            local ok=profile.complete(id)
            pendingWrites-=1
            if peers[id]==owner and owner then
                rooms.profileStatus(id,if not ok then "SaveFailed" elseif memory then "SessionOnly" else "Saved")
                send(id,true)
            end
        end)
    end)
    game:BindToClose(function()
        local untilAt=os.clock()+18
        while pendingWrites>0 and os.clock()<untilAt do task.wait(.1) end
        if pendingWrites>0 then warn("[TOAST] shutdown with unfinished tutorial save") end
    end)
    local function connect(player)
        local id=tostring(player.UserId)
        if peers[id] then return end
        peers[id]=player

        local function load()
            if peers[id]~=player then return end
            player:LoadCharacterAsync()
            local char=player.Character
            if char and peers[id]==player then transport.apply(id,char) end
        end
        local function spawned(char)
            if char:WaitForChild("HumanoidRootPart",10) and peers[id]==player and player.Character==char then
                local human=char:FindFirstChildOfClass("Humanoid")
                if human then human.Died:Connect(function()
                    task.delay(players.RespawnTime,function()
                        if peers[id]==player and player.Character==char then load() end
                    end)
                end) end
                transport.apply(id,char)
                send(id,true)
            end
        end
        player.CharacterRemoving:Connect(function() rooms.reset(id,clock()) end)
        player.CharacterAdded:Connect(spawned)
        task.spawn(function()
            local ok,done=profile.load(id)
            if peers[id]~=player then return end
            rooms.join(id,clock(),not done,if not ok then "LoadFailed" elseif memory then "SessionOnly" else nil)
            ready[id]=true;send(id,true)
            if player.Character then spawned(player.Character) else load() end
        end)
    end
    players.PlayerAdded:Connect(connect)
    players.PlayerRemoving:Connect(function(player)
        local id=tostring(player.UserId)
        rooms.remove(id,clock())
        peers[id]=nil
        last[id]=nil;ready[id]=nil
    end)
    net.ActionRequest.OnServerEvent:Connect(function(player,req)
        local id=tostring(player.UserId)
        if peers[id]~=player or not ready[id] then return end
        local ok,reason=rooms.request(id,req,clock())
        if reason=="Rate" then return end
        local requestId=if type(req)=="table" and type(req.id)=="number" then req.id else 0
        net.ActionResult:FireClient(player,requestId,ok,reason)
        send(id,true)
    end)
    for _,player in ipairs(players:GetPlayers()) do connect(player) end
    local elapsed=0
    game:GetService("RunService").Heartbeat:Connect(function(dt)
        elapsed+=dt
        if elapsed<.1 then return end
        elapsed=0
        rooms.tick(clock())
        for id in pairs(peers) do send(id,false) end
    end)
    storage:SetAttribute("ToastBoot","READY")
    print("[TOAST] READY | LocalTransport | "..count.." baked parts | classic")
end
local ok,err=xpcall(boot,debug.traceback)
if not ok then
    storage:SetAttribute("ToastBoot","FAIL: "..stage)
    error("[TOAST] FAIL "..stage.." | "..tostring(err),0)
end
