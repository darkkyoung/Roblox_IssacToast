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
    local peers,last={},{}
    local transport=D.LocalTransport(world,peers,D.Interaction)
    local rooms,net,count=D.Bootstrap(D,world,storage,Instance.new,transport,
        function() return http:GenerateGUID(false) end,warn)
    stage="handlers"
    local function send(id,force)
        local player=peers[id]
        if not player then return end
        local stamp=rooms.stamp(id)
        if force or last[id]~=stamp then
            net.StateSnapshot:FireClient(player,rooms.view(id))
            last[id]=stamp
        end
    end
    local function connect(player)
        local id=tostring(player.UserId)
        if peers[id] then return end
        peers[id]=player
        rooms.join(id,clock())
        local function spawned(char)
            if char:WaitForChild("HumanoidRootPart",10) and peers[id]==player and player.Character==char then
                transport.apply(id,char)
                send(id,true)
            end
        end
        player.CharacterRemoving:Connect(function() rooms.reset(id,clock()) end)
        player.CharacterAdded:Connect(spawned)
        if player.Character then task.spawn(spawned,player.Character) end
        send(id,true)
    end
    players.PlayerAdded:Connect(connect)
    players.PlayerRemoving:Connect(function(player)
        local id=tostring(player.UserId)
        rooms.remove(id,clock())
        peers[id]=nil
        last[id]=nil
    end)
    net.ActionRequest.OnServerEvent:Connect(function(player,req)
        local id=tostring(player.UserId)
        if peers[id]~=player then return end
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
