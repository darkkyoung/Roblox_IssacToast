local Players=game:GetService("Players")
local Storage=game:GetService("ReplicatedStorage")
local shared=Storage:WaitForChild("CounterShared")
local C=require(shared.CounterConfig)
local rules=require(shared.CookingRules)
local events=require(script.Parent.DomainEvents)("counter",warn)
local state=require(script.Parent.Counter).new(C,require(shared.Catalog).new(),rules,events)
local props=workspace:WaitForChild("FunctionalProps")
local targets={}
for _,p in ipairs(props:GetDescendants()) do
    if p:IsA("BasePart") and (C.tip[p.Name] or p.Name:match("^%a+_")) then
        assert(not targets[p.Name],"Duplicate work point "..p.Name)
        targets[p.Name]=p
    end
end
local grill=props:WaitForChild("Griddle")
local anchor=grill:WaitForChild("ViewAnchor")
local trayRims=Instance.new("Folder");trayRims.Name="TrayVisuals";trayRims.Parent=grill
local function updateSurface()
    local columns=C.capacity[state.level]/2
    local hotWidth=columns*3.15
    local width=hotWidth+6.5
    local left=-width/2
    local base=anchor.CFrame
    local function layout(p,x,y,z,w,h,d)
        p.Size=Vector3.new(w,h,d)
        p.CFrame=base*CFrame.new(x,y,z)
    end
    layout(grill.Worktop,0,-.47,0,width,.4,7.1)
    grill.Worktop.Color=Color3.fromRGB(181,187,189)
    grill.Worktop.Material=Enum.Material.Metal
    trayRims:ClearAllChildren()
    layout(grill.HotSurface,left+hotWidth/2+.25,-.09,-.1,hotWidth,.28,4.65)
    for i=0,3 do
        local dx=if i<2 then -1 else 1
        local dz=if i%2==0 then -1 else 1
        layout(grill["Leg"..i],dx*(width/2-.44),-2.25,dz*3.1,.42,3.14,.42)
    end
    for i,k in ipairs(C.ingredients) do
        local bin=targets["Bin_"..k]
        layout(bin,left+(i-.5)*width/5,-.03,-2.94,width/5-.12,.31,1.1)
        bin.Color=Color3.fromRGB(153,159,161);bin.Material=Enum.Material.Metal
        local w,d=bin.Size.X,bin.Size.Z
        for n,v in ipairs({{0,-d/2,w,.08},{0,d/2,w,.08},{-w/2,0,.08,d},{w/2,0,.08,d}}) do
            local rim=Instance.new("Part");rim.Name="Rim"..i..n
            rim.Anchored=true;rim.CanCollide=false;rim.CanQuery=false;rim.CanTouch=false
            rim.Material=Enum.Material.Metal;rim.Color=Color3.fromRGB(205,209,210)
            rim.Size=Vector3.new(v[3],.27,v[4]);rim.CFrame=bin.CFrame*CFrame.new(v[1],.23,v[2]);rim.Parent=trayRims
        end
    end
    for i=1,C.capacity[#C.capacity] do
        local p=targets["Hot_"..i]
        local active=i<=C.capacity[state.level]
        layout(p,left+.25+(math.floor((i-1)/2)+.5)*3.15,.06,-1.24+((i-1)%2)*2.28,3.13,.04,2.26)
        p.Transparency=1;p.CanCollide=false;p.CanQuery=active
    end
    for i=1,C.traySize do
        local x=left+hotWidth+.62+(math.floor((i-1)/2)+.5)*2.75
        layout(targets["Rack_"..i],x,-.03,-1.24+((i-1)%2)*2.28,2.62,.31,2.15)
    end
    layout(targets.Focus,-.65,-.03,2.97,width-3,.31,.55)
    layout(targets.Waste,width/2-1.4,-.03,2.97,2.6,.31,.55)
end
updateSurface()
local remote=Instance.new("RemoteEvent")
remote.Name="CounterActions"
local limits={}
local arrivals={}
local function near(player,key)
    local p=targets[key]
    local char=player.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    local hum=char and char:FindFirstChildOfClass("Humanoid")
    if not (root and hum and hum.Health>0 and p) then return false end
    local at=p.CFrame:PointToObjectSpace(root.Position)
    local half=p.Size/2
    local closest=Vector3.new(math.clamp(at.X,-half.X,half.X),math.clamp(at.Y,-half.Y,half.Y),math.clamp(at.Z,-half.Z,half.Z))
    return (at-closest).Magnitude<=(if key=="Focus" then 7 else C.reach)
end
local function broadcast()
    remote:FireAllClients("state",state:snapshot())
end
local function cleanup(player)
    local id=tostring(player.UserId)
    if state.hands[id] or state.modes[id] or state.cargo[id] then
        state:dispatch(id,"reset","",0,workspace:GetServerTimeNow())
        broadcast()
    end
end
local function attach(p)
    table.insert(arrivals,p)
    p.CharacterRemoving:Connect(function() cleanup(p) end)
end
Players.PlayerAdded:Connect(attach)
for _,p in ipairs(Players:GetPlayers()) do attach(p) end
Players.PlayerRemoving:Connect(function(p)
    local i=table.find(arrivals,p)
    if i then table.remove(arrivals,i) end
    cleanup(p);limits[p]=nil
    if i and i<=4 and arrivals[4] then remote:FireClient(arrivals[4],"hint","이제 주방을 사용할 수 있어요") end
end)
local ops={take=true,drop=true,cancel=true,flip=true,enter=true,exit=true,upgrade=true,discard=true,interact=true,select=true,discardCargo=true}
remote.OnServerEvent:Connect(function(p,op,key,token)
    local now=workspace:GetServerTimeNow()
    local tick=limits[p] or {balance=48,at=now,lastToken=0,lastFlip={}}
    limits[p]=tick
    tick.balance=math.min(48,tick.balance+math.max(0,now-tick.at)*24);tick.at=now
    if type(op)~="string" or type(key)~="string" or #key>40 or type(token)~="number" or token%1~=0 or math.abs(token)>2^50 then return end
    -- Even after a burst, release/cancel must not strand the item.
    local id=tostring(p.UserId)
    local h=state.hands[id]
    local finishing=(h and token==h.token and (op=="drop" or op=="discard" or op=="cancel")) or (op=="exit" and state.modes[id])
    if tick.balance<1 and not finishing then
        if op=="take" then remote:FireClient(p,"refused",token) end
        return
    end
    tick.balance=math.max(0,tick.balance-1)
    if op=="sync" then remote:FireClient(p,"state",state:snapshot());return end
    if not ops[op] then return end
    if (table.find(arrivals,p) or 5)>4 then
        remote:FireClient(p,"hint","조리 중인 4명 중 자리가 나면 참여할 수 있어요");if op=="take" then remote:FireClient(p,"refused",token) end;return
    end
    if op=="select" or op=="discardCargo" then
        local hum=p.Character and p.Character:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health<=0 then return end
    end
    if op=="take" or op=="interact" then
        if token<=tick.lastToken then return end
        tick.lastToken=token
    end
    if op=="enter" then key="Focus" elseif op=="upgrade" then key="Upgrade" end
    local inView=state.modes[id]
    local valid=near(p,key)
    if inView and (op=="take" or op=="drop" or op=="flip") then
        valid=targets[key]~=nil and near(p,"Focus") and state:canTouch(id,key)
    end
    if op~="exit" and op~="cancel" and op~="discard" and op~="select" and op~="discardCargo" and not valid then
        if op=="drop" then key="" else remote:FireClient(p,"hint","작업대 가까이 다가가세요");if op=="take" then remote:FireClient(p,"refused",token) end;return end
    end
    if op=="flip" then
        if not inView or not targets[key] then return end
        local last=tick.lastFlip[key] or 0
        if now-last<.18 then return end
        tick.lastFlip[key]=now
    end
    local before=state.revision
    local oldLevel=state.level
    local ok,msg=state:dispatch(id,op,key,token,now)
    if state.level~=oldLevel then updateSurface() end
    if state.revision~=before then broadcast() end
    if msg then remote:FireClient(p,"hint",msg) end
    if not ok and op=="take" then remote:FireClient(p,"refused",token) end
end)
remote.Parent=Storage
-- Recover from an external teleport or a character removed outside the usual path.
task.spawn(function()
    while remote.Parent do
        task.wait(.12)
        local dirty=state:finishPrep(workspace:GetServerTimeNow())
        for _,p in ipairs(Players:GetPlayers()) do
            local id=tostring(p.UserId)
            if state.modes[id] and not near(p,"Focus") then state:dispatch(id,"exit","",0,workspace:GetServerTimeNow());dirty=true end
        end
        if dirty then broadcast() end
    end
end)

-- Load only approved free-model candidates, off the gameplay path.
-- Roblox may deny third-party dependencies; fallback visuals remain available.
local AssetService=game:GetService("AssetService")
local visualAssets=Instance.new("Folder")
visualAssets.Name="ToastVisualAssets";visualAssets.Parent=Storage
local sources={Bread=629942549,Spatula=230504041}
local function cleanVisual(raw,name)
    local model=Instance.new("Model");model.Name=name
    local count=0
    for _,v in ipairs(raw:GetDescendants()) do
        if v:IsA("Part") or v:IsA("MeshPart") or v:IsA("WedgePart") or v:IsA("CornerWedgePart") or v:IsA("UnionOperation") then
            count+=1
            if count>80 then model:Destroy();return nil end
            local part=v:Clone()
            -- Keep geometry and appearance only; remove all executable and interactive descendants.
            for _,d in ipairs(part:GetDescendants()) do
                if not (d:IsA("DataModelMesh") or d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance")) then d:Destroy() end
            end
            part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false
            part.CastShadow=false;part.Parent=model
        end
    end
    if count==0 then model:Destroy();return nil end
    local cf,size=model:GetBoundingBox()
    if math.max(size.X,size.Y,size.Z)>300 then model:Destroy();return nil end
    model.WorldPivot=cf
    model:PivotTo(CFrame.new())
    return model
end
for name,id in pairs(sources) do
    task.spawn(function()
        local ok,raw=pcall(function() return AssetService:LoadAssetAsync(id) end)
        if not ok or not raw then warn("Toast asset unavailable: "..name.." ("..id..")");return end
        local good,model=pcall(cleanVisual,raw,name)
        raw:Destroy()
        if good and model then model.Parent=visualAssets
        else warn("Toast asset visual rejected: "..name) end
    end)
end
