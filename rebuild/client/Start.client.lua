local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local Storage=game:GetService("ReplicatedStorage")
local player=Players.LocalPlayer
local uid=tostring(player.UserId)
local shared=Storage:WaitForChild("CounterShared")
local C=require(shared:WaitForChild("CounterConfig"))
local catalog=require(shared:WaitForChild("Catalog")).new()
local rules=require(shared:WaitForChild("CookingRules"))
local view=require(script.Parent.FoodView).new(C,rules,catalog)
local touch=UIS.TouchEnabled
local ui=require(script.Parent.Panel).new(player,touch)
local remote=Storage:WaitForChild("CounterActions")
local props=workspace:WaitForChild("FunctionalProps")
local grill=props:WaitForChild("Griddle")
local anchor=grill:WaitForChild("ViewAnchor")
local targets,labels={},{}
local function index(p)
    if not p:IsA("BasePart") or not (C.tip[p.Name] or p.Name:match("^%a+_")) then return end
    targets[p.Name]=p
    if not p.Name:match("^Hot_") then labels[p.Name]=ui:label(p) end
end
for _,p in ipairs(props:GetDescendants()) do index(p) end
local params=RaycastParams.new()
params.FilterType=Enum.RaycastFilterType.Include
local state,gesture,pendingTouch,selection,aim,saved
local hidden={}
local backdrop
local function isolate(on)
    if not on then
        for p,v in pairs(hidden) do if p.Parent then p.LocalTransparencyModifier=v end end
        table.clear(hidden)
        if backdrop then backdrop:Destroy();backdrop=nil end
        return
    end
    local function hide(p)
        if p:IsA("BasePart") then
            if hidden[p]==nil then hidden[p]=p.LocalTransparencyModifier end
            p.LocalTransparencyModifier=1
        end
    end
    local floor=workspace:FindFirstChild("Floor")
    if floor then hide(floor) end
    if not backdrop then
        backdrop=Instance.new("Part");backdrop.Name="LocalCookBackdrop"
        backdrop.Size=Vector3.new(180,.15,180);backdrop.Anchored=true
        backdrop.CanCollide=false;backdrop.CanTouch=false;backdrop.CanQuery=false;backdrop.CastShadow=false
        backdrop.Color=Color3.fromRGB(116,123,122);backdrop.Material=Enum.Material.SmoothPlastic
        backdrop.Parent=workspace
    end
    backdrop.CFrame=anchor.CFrame*CFrame.new(0,-3.65,0)
    for _,m in ipairs(props:GetChildren()) do if m~=grill then for _,p in ipairs(m:GetDescendants()) do hide(p) end end end
    for _,who in ipairs(Players:GetPlayers()) do if who.Character then for _,p in ipairs(who.Character:GetDescendants()) do hide(p) end end end
end
local cooking,leaving,first=false,false,false
local token=0
local yaw,pitch=0,math.rad(43)
local looking=false
local flipUntil,flipKey=0,nil
local lastClick=0
local function send(op,key,n) remote:FireServer(op,key or "",n or 0) end
local function refreshRays()
    local parts={}
    for key,p in pairs(targets) do
        local i=tonumber(key:match("^Hot_(%d+)$"))
        if (not cooking or p:IsDescendantOf(grill)) and (not i or (state and i<=C.capacity[state.level])) then table.insert(parts,p) end
    end
    params.FilterDescendantsInstances=parts
end
props.DescendantAdded:Connect(function(p) index(p);refreshRays() end)
local function pointer()
    if pendingTouch then return pendingTouch.pos end
    if not cooking and first then return workspace.CurrentCamera.ViewportSize/2 end
    return UIS:GetMouseLocation()
end
local function rayAt(pos)
    local cam=workspace.CurrentCamera
    if not cam then return nil,nil end
    local ray=cam:ViewportPointToRay(pos.X,pos.Y)
    local hit=workspace:Raycast(ray.Origin,ray.Direction*130,params)
    return if hit then hit.Instance.Name else nil,if hit then hit.Position else nil
end
local function nearFocus()
    local root=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
    local p=targets.Focus
    if not root or not p then return false end
    local v=p.CFrame:PointToObjectSpace(root.Position)
    local h=p.Size/2
    local q=Vector3.new(math.clamp(v.X,-h.X,h.X),math.clamp(v.Y,-h.Y,h.Y),math.clamp(v.Z,-h.Z,h.Z))
    return (v-q).Magnitude<=7
end
local function exit()
    if not cooking or leaving then return end
    leaving=true;gesture=nil;pendingTouch=nil;selection=nil;send("exit")
end
local function cameraMode(on)
    if cooking==on then return end
    cooking=on;leaving=false
    isolate(on)
    local cam=workspace.CurrentCamera
    if on then
        yaw,pitch=0,math.rad(43);looking=false
        saved={cf=cam.CFrame,fov=cam.FieldOfView,mode=player.CameraMode,mouse=UIS.MouseBehavior,icon=UIS.MouseIconEnabled}
        player.CameraMode=Enum.CameraMode.Classic
        cam.CameraType=Enum.CameraType.Scriptable
        UIS.MouseBehavior=Enum.MouseBehavior.Default;UIS.MouseIconEnabled=true
    elseif saved then
        cam.CameraType=Enum.CameraType.Custom;cam.FieldOfView=saved.fov;cam.CFrame=saved.cf
        player.CameraMode=saved.mode;UIS.MouseBehavior=saved.mouse;UIS.MouseIconEnabled=saved.icon
        saved=nil;gesture=nil;pendingTouch=nil;selection=nil;looking=false
    end
end
local function setView()
    if cooking then return end
    first=not first
    player.CameraMode=if first then Enum.CameraMode.LockFirstPerson else Enum.CameraMode.Classic
    if not first then
        local prior=player.CameraMinZoomDistance
        player.CameraMinZoomDistance=8
        task.defer(function() player.CameraMinZoomDistance=prior end)
    end
end
local function action(key)
    if ui.recipe.Visible then return end
    if cooking then
        local item=key and state.places[key]
        if item and item.since and not gesture then
            flipKey=key;flipUntil=os.clock()+.32
            send("flip",key,item.flipToken or 0)
        end
    elseif nearFocus() then send("enter","Focus")
    else ui:hint("불판 앞 초록 손잡이로 다가가세요") end
end
local function discard()
    if cooking then
        if gesture then send("discard","",gesture.token);gesture=nil;pendingTouch=nil end
    else send("discardCargo") end
end
local function begin(key)
    if not state or not key or ui.recipe.Visible or leaving then return end
    if os.clock()-lastClick<.075 then return end
    lastClick=os.clock()
    if cooking and gesture then
        send("drop",key,gesture.token);gesture=nil;return
    end
    if not cooking then
        if key=="Upgrade" then send("upgrade",key);return end
        if key~="Focus" then token+=1;send("interact",key,token) end
        return
    end
    if key=="Focus" or key=="Guest" or key=="Waste" then return end
    token+=1;gesture={token=token,source=key}
    send("take",key,token)
end
local function drop(key)
    if not cooking or not gesture then return end
    send("drop",key,gesture.token);gesture=nil
end
local function cancel()
    pendingTouch=nil
    if gesture then send("cancel","",gesture.token);gesture=nil end
end
ui.book.Activated:Connect(cancel)
if touch then
    ui.buttons.action.Activated:Connect(function() action(selection) end)
    ui.buttons.exit.Activated:Connect(exit)
    ui.buttons.discard.Activated:Connect(discard)
    ui.buttons.view.Activated:Connect(setView)
end
local keys={[Enum.KeyCode.One]=1,[Enum.KeyCode.Two]=2,[Enum.KeyCode.Three]=3,[Enum.KeyCode.Four]=4}
for i,button in ipairs(ui.carry) do button.Activated:Connect(function() if not cooking then send("select","",i) end end) end
local walk={[Enum.KeyCode.W]=true,[Enum.KeyCode.A]=true,[Enum.KeyCode.S]=true,[Enum.KeyCode.D]=true,
    [Enum.KeyCode.Up]=true,[Enum.KeyCode.Down]=true,[Enum.KeyCode.Left]=true,[Enum.KeyCode.Right]=true}
UIS.InputBegan:Connect(function(input,processed)
    if processed or not state then return end
    if cooking and walk[input.KeyCode] then exit();return end
    if keys[input.KeyCode] and not cooking and not ui.recipe.Visible then send("select","",keys[input.KeyCode]);return end
    if input.KeyCode==Enum.KeyCode.V then setView();return end
    if input.KeyCode==Enum.KeyCode.Q and not ui.recipe.Visible then discard();return end
    if input.KeyCode==Enum.KeyCode.E then action(rayAt(pointer()));return end
    if ui.recipe.Visible then return end
    if input.UserInputType==Enum.UserInputType.MouseButton2 and cooking then
        looking=true;UIS.MouseBehavior=Enum.MouseBehavior.LockCurrentPosition;return
    end
    if input.UserInputType==Enum.UserInputType.MouseButton1 and not looking then begin(rayAt(pointer()))
    elseif input.UserInputType==Enum.UserInputType.Touch and not pendingTouch then
        local pos=Vector2.new(input.Position.X,input.Position.Y)
        local key=rayAt(pos)
        selection=key
        pendingTouch={input=input,pos=pos,start=pos,source=key,at=os.clock(),roam=not cooking}

    end
end)
UIS.InputChanged:Connect(function(input)
    if cooking and looking and input.UserInputType==Enum.UserInputType.MouseMovement then
        yaw=math.clamp(yaw-input.Delta.X*.004,-math.rad(72),math.rad(72))
        pitch=math.clamp(pitch+input.Delta.Y*.003,math.rad(20),math.rad(73))
    end
    if pendingTouch and input==pendingTouch.input then
        local pos=Vector2.new(input.Position.X,input.Position.Y)
        local d=pos-pendingTouch.pos;pendingTouch.pos=pos
        if cooking and not pendingTouch.roam and (pos-pendingTouch.start).Magnitude>12 then
            pendingTouch.pan=true
            yaw=math.clamp(yaw-d.X*.005,-math.rad(72),math.rad(72))
            pitch=math.clamp(pitch+d.Y*.004,math.rad(20),math.rad(73))
        end
    end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton2 then
        looking=false
        if cooking then UIS.MouseBehavior=Enum.MouseBehavior.Default end
    elseif pendingTouch and pendingTouch.input==input then
        local t=pendingTouch
        pendingTouch=nil
        if not t.pan and (t.pos-t.start).Magnitude<12 then
            selection=t.source
            begin(t.source)
        end
    end
end)
UIS.WindowFocusReleased:Connect(function() looking=false;cancel();exit() end)
player.CharacterRemoving:Connect(function() cancel();cameraMode(false);refreshRays() end)
remote.OnClientEvent:Connect(function(kind,value)
    if kind=="hint" then ui:hint(value);return end
    if kind=="refused" then if gesture and gesture.token==value then gesture=nil end;return end
    if kind~="state" then return end
    state=value;cameraMode(state.modes[uid]==true);refreshRays()
    ui.order.Text=string.format("햄치즈 토스트   ·   전달 %d개   |   불판 Lv.%d  ·  %d칸",state.served,state.level,C.capacity[state.level])
    local layers={}
    for _,k in ipairs(state.layers) do table.insert(layers,C.label[k]) end
    ui.recipe.Text="햄치즈 토스트\n\n"..table.concat(layers," → ").."\n\n식빵·햄 한 면 3초, 계란 한 면 5초. 아래 빵에 계란을 얹으면 가열이 멈춰요.\n작업대에서 조립·보관 → 포장대 → 손님"
    for key,label in pairs(labels) do
        local bin=key:match("^Bin_(%w+)$")
        local raw=key:match("^Raw_(%w+)$")
        if bin then label.Text=C.label[bin].."  "..state.bins[bin].."/"..C.binCap
        elseif raw then label.Text=C.label[raw]
        else label.Text=C.title(key) end
        if key=="Focus" then label.Text="E  조리" end
        label.Parent.Enabled=not cooking or bin~=nil or key:match("^Rack_")~=nil or key=="Waste"
    end
end)
local function holdingModel(id,hand,cam,hit)
    if id==uid and cooking then
        if hit then return CFrame.new(hit+Vector3.new(0,.65,0))*anchor.CFrame.Rotation end
        local point=pointer()
        local ray=cam:ViewportPointToRay(point.X,point.Y)
        if math.abs(ray.Direction.Y)>.01 then
            local t=(anchor.Position.Y+1-ray.Origin.Y)/ray.Direction.Y
            if t>0 then return CFrame.new(ray.Origin+ray.Direction*t)*anchor.CFrame.Rotation end
        end
    end
    if id==uid and first then return cam.CFrame*CFrame.new(.84,-.64,-2.55) end
    local who=Players:GetPlayerByUserId(tonumber(id))
    local ch=who and who.Character
    local arm=ch and (ch:FindFirstChild("RightHand") or ch:FindFirstChild("Right Arm") or ch:FindFirstChild("HumanoidRootPart"))
    if arm then return CFrame.new(arm.Position)*ch:GetPivot().Rotation*CFrame.new(.22,.03,-.65) end
    return nil
end
local function guidance(key,hand,now)
    if not cooking then
        local bag=(state.cargo or {})[uid] or {}
        local chosen=bag[(state.selected or {})[uid] or 0]
        if key=="Prep" and state.places.Prep and state.places.Prep.prepAt then
            return "손질 중 · "..math.clamp(math.floor((1-(state.places.Prep.prepAt-now)/C.prepSeconds)*100),0,100).."%"
        end
        if chosen and key and key:match("^Rack_") and not state.places[key] then return C.label[chosen.kind].." · 클릭하여 내려놓기" end
        if chosen and key and key:match("^Bin_") and chosen.form=="batch" then return C.label[chosen.kind].." · 같은 바스켓 클릭하여 보충" end
    end
    if hand then return "들고 있음  ·  "..C.label[hand.item.kind].."   |   놓을 곳을 클릭   ·   "..(if touch then "버리기 버튼" else "Q 폐기") end
    local item=key and state.places[key]
    if item and item.since then
        local code,a,b=rules.evaluate(item,now,catalog.ingredient(item.kind),C.heat)
        local desc=if code=="Burnt" then "탐 · 폐기" elseif code=="Ready" then "양면 완성" else "굽는 중"
        return string.format("%s   ·   A %d%%   B %d%%   ·   %s   |   %s",C.label[item.kind],math.floor(a*100),math.floor(b*100),desc,if touch then "선택 후 뒤집기" else "E 뒤집기")
    end
    if item and item.layers and item.layers<#state.layers then return "다음 재료  ·  "..C.label[state.layers[item.layers+1]] end
    if key=="Prep" and item and item.form=="unprepped" then return C.prep[item.kind]..(if item.prepAt then " · 손질 중" else " · 클릭하여 손질 시작") end
    if key=="Prep" then return if item then C.label[item.kind].." "..(item.count or 1).."개 · 클릭하여 들기" else "원재료를 들고 도마를 클릭하세요" end
    if key=="Upgrade" then return if C.upgradeAt[state.level] then "누적 "..C.upgradeAt[state.level].."개 전달 후 눌러서 불판 확장" else "최대 크기의 불판" end
    if key=="Wrap" then return "완성 토스트를 여기에 놓아 포장하세요" end
    if key=="Guest" then return "포장한 토스트를 손님 앞에 놓으세요" end
    if cooking then return if touch then "탭: 집기/놓기 · 화면 밀기: 시점 · 뒤집기 버튼" else "클릭: 집기/놓기 · 우클릭/가장자리: 시점 · E 뒤집기 · WASD 나가기" end
    if nearFocus() then return if touch then "조리 버튼으로 불판 보기" else "E  불판 보기   ·   V  시점 전환" end
    return "클릭: 집기/놓기 · 1~4: 운반 물품 선택 · Q: 폐기 · E: 조리"
end
refreshRays()
send("sync")
Run:BindToRenderStep("ToastCounterView",Enum.RenderPriority.Camera.Value+1,function(dt)
    local cam=workspace.CurrentCamera
    if not state or not cam then return end
    if cooking then
        local loc=anchor.CFrame
        isolate(true)
        -- Fixed operator position, variable gaze. Cursor remains available for clicking.
        local m=UIS:GetMouseLocation()
        if not looking and not ui.recipe.Visible and UIS:GetLastInputType()~=Enum.UserInputType.Touch then
            local nx=(m.X/math.max(1,cam.ViewportSize.X)-.5)*2
            local ny=(m.Y/math.max(1,cam.ViewportSize.Y)-.5)*2
            local edge=function(v) return math.sign(v)*math.max(0,(math.abs(v)-.72)/.28) end
            yaw=math.clamp(yaw+edge(nx)*math.rad(48)*dt,-math.rad(72),math.rad(72))
            pitch=math.clamp(pitch+edge(ny)*math.rad(35)*dt,math.rad(20),math.rad(73))
        end
        local eye=loc:PointToWorldSpace(Vector3.new(0,5.6,5.1))
        local direction=loc:VectorToWorldSpace(Vector3.new(math.sin(yaw)*math.cos(pitch),-math.sin(pitch),-math.cos(yaw)*math.cos(pitch)))
        cam.CameraType=Enum.CameraType.Scriptable;cam.FieldOfView=74
        cam.CFrame=CFrame.lookAt(eye,eye+direction,loc.UpVector)
        UIS.MouseBehavior=if looking then Enum.MouseBehavior.LockCurrentPosition else Enum.MouseBehavior.Default
        local h=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
        if h and h.MoveDirection.Magnitude>.17 then exit() end
    end
    local key,hit=rayAt(pointer())
    aim=if touch and not pendingTouch and UIS:GetLastInputType()==Enum.UserInputType.Touch then selection else key
    local now=workspace:GetServerTimeNow()
    local seen={}
    for location,item in pairs(state.places) do
        local p=targets[location]
        if p and (not cooking or p:IsDescendantOf(grill)) then view:draw(location,item,p.CFrame*CFrame.new(0,p.Size.Y/2+.02,0),now,state.layers,seen) end
    end
    for id,hand in pairs(state.hands) do
        local cf=holdingModel(id,hand,cam,hit)
        if cf and (not cooking or id==uid) then view:draw("hand/"..id,hand.item,cf,now,state.layers,seen) end
    end
    if not cooking then
        for id,bag in pairs(state.cargo or {}) do
            for i,item in ipairs(bag) do
                local cf=holdingModel(id,{item=item},cam,nil)
                if cf then view:draw("cargo/"..id.."/"..i,item,cf*CFrame.new((i-1)*.38,(i-1)*.38,0),now,state.layers,seen) end
            end
        end
    end
    local bag=(state.cargo or {})[uid] or {}
    for i,button in ipairs(ui.carry) do
        local item=bag[i]
        button.Visible=not cooking
        button.Text=tostring(i).."  "..(if item then C.label[item.kind]..(if item.count then " ×"..item.count else "") else "—")
        button.BackgroundColor3=if (state.selected or {})[uid]==i then Color3.fromRGB(88,135,109) else Color3.fromRGB(43,79,65)
    end
    -- Stock levels are visible in the trays as well as on their labels.
    for _,k in ipairs(C.ingredients) do
        for _,prefix in ipairs({"Bin_","Raw_"}) do
            local name=prefix..k;local p=targets[name]
            if p and (not cooking or prefix=="Bin_") and (prefix=="Raw_" or state.bins[k]>0) then
                local item={id=0,kind=k,form=if prefix=="Raw_" then "raw" else "piece",heat={0,0},side=1}
                view:draw("stock/"..name,item,p.CFrame*CFrame.new(0,p.Size.Y/2+.01,0),now,state.layers,seen)
            end
        end
    end
    if cooking then
        local h=state.hands[uid]
        local flip=if os.clock()<flipUntil and flipKey then targets[flipKey] else nil
        local cf=if h then holdingModel(uid,h,cam,hit) else nil
        view:arms(cam,cf and cf.Position or (flip and flip.Position+Vector3.new(0,.28,0)),flip~=nil)
    else view:hideArms() end
    view:prune(seen)
    ui.cross.Visible=first and not cooking and not ui.recipe.Visible
    ui.help.Text=guidance(aim,state.hands[uid],now)
    ui.note.Visible=os.clock()<ui.untilTime
    if touch then
        ui.buttons.action.Visible=cooking or nearFocus();ui.buttons.action.Text=if cooking then "뒤집기" else "조리"
        ui.buttons.exit.Visible=cooking;ui.buttons.exit.Text="나가기"
        ui.buttons.discard.Visible=state.hands[uid]~=nil or (not cooking and #bag>0);ui.buttons.discard.Text="버리기"
        ui.buttons.view.Visible=not cooking;ui.buttons.view.Text="시점"
    end
end)
