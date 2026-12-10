local run=game:GetService("RunService")
if not run:IsStudio() then warn("[ToastProps] Sandbox is Studio only");return end
local players=game:GetService("Players")
local rs=game:GetService("ReplicatedStorage")
local tags=game:GetService("CollectionService")
local P=require(rs.PropContract)
local D={}
for _,f in ipairs({rs.ToastRules,script.Parent.Core}) do
    for _,m in ipairs(f:GetChildren()) do if m:IsA("ModuleScript") then D[m.Name]=require(m) end end
end
local function now() return workspace:GetServerTimeNow() end
local session
local dir=require(script.Parent.Directory)(P,D.Catalog.new(),function(k) if session then session.retire(k,now()) end end)
local function near(a,k)
    local p=players:GetPlayerByUserId(tonumber(a));local c=p and p.Character
    local r=c and c:FindFirstChild("HumanoidRootPart");local h=c and c:FindFirstChildOfClass("Humanoid")
    if not (r and h and h.Health>0) then return false end
    if k=="SelfHand" then return true end
    local s=dir.get(k);return s and s.part:IsDescendantOf(workspace) and P.within(r.Position,s.part)
end
session=require(script.Parent.Session)(D,dir,game:GetService("HttpService"):GenerateGUID(false),now,near)
local function register(m)
    if not m:IsDescendantOf(workspace) then return end
    local ok,err=pcall(dir.add,m)
    if not ok then m:SetAttribute("RuntimeId",nil);warn("[ToastProps] Invalid prop "..m:GetFullName()..": "..tostring(err)) end
end
for _,m in ipairs(tags:GetTagged(P.tag)) do register(m) end
tags:GetInstanceAddedSignal(P.tag):Connect(register)
tags:GetInstanceRemovedSignal(P.tag):Connect(dir.remove)
workspace.DescendantAdded:Connect(function(m) if m:IsA("Model") and tags:HasTag(m,P.tag) then task.defer(register,m) end end)
workspace.DescendantRemoving:Connect(function(m) if m:IsA("Model") and m:GetAttribute("RuntimeId") then dir.remove(m) end end)
local net=Instance.new("Folder");net.Name="ToastSandboxNet"
local function event(n) local e=Instance.new("RemoteEvent");e.Name=n;e.Parent=net;return e end
local action=event("ActionRequest");local snapshot=event("StateSnapshot");local result=event("ActionResult")
local live={};local spawnCount=0
local function enter(p)
    if live[p] then return end
    local a=tostring(p.UserId)
    if not session.join(a) then p:Kick("This workbench has four cook positions.");return end
    live[p]=true;spawnCount+=1;local index=spawnCount
    local function spawn(c)
        session.reset(a)
        local root=c:WaitForChild("HumanoidRootPart",10)
        if not root or p.Character~=c then return end
        local keys={};for k,s in pairs(dir.all()) do if s.type=="player_spawn" then table.insert(keys,k) end end
        table.sort(keys)
        if #keys>0 then
            local part=dir.get(keys[(index-1)%#keys+1]).part
            local i=math.floor((index-1)/#keys)%4
            c:PivotTo(part.InteractionTarget.WorldCFrame*CFrame.new((i%2-.5)*3.3,3.5,math.floor(i/2)*3.3))
        end
    end
    p.CharacterAdded:Connect(spawn);if p.Character then task.spawn(spawn,p.Character) end
end
players.PlayerAdded:Connect(enter);players.PlayerRemoving:Connect(function(p) session.leave(tostring(p.UserId));live[p]=nil end)
for _,p in ipairs(players:GetPlayers()) do enter(p) end
action.OnServerEvent:Connect(function(p,req)
    if not live[p] then return end
    local ok,msg=session.request(tostring(p.UserId),req)
    result:FireClient(p,ok,msg)
    if ok then session.restore();snapshot:FireAllClients(session.view()) end
end)
local elapsed=0
run.Heartbeat:Connect(function(dt)
    elapsed+=dt;if elapsed>=.25 then elapsed=0;session.restore();snapshot:FireAllClients(session.view()) end
end)
net.Parent=rs
print("[ToastProps] READY | free cook | Studio only")
