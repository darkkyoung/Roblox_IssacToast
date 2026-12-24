-- Local camera, hit tests and input. A mouse-up never commits a move.
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local UIS=game:GetService("UserInputService")
local Run=game:GetService("RunService")
local StarterGui=game:GetService("StarterGui")
local Lighting=game:GetService("Lighting")
local localPlayer=Players.LocalPlayer
local uid=tostring(localPlayer.UserId)
local remote=RS:WaitForChild("CounterEvent")
local G=require(RS:WaitForChild("Game"))
local Layout=require(RS:WaitForChild("Layout")).setup(G)
local V=require(RS:WaitForChild("Display"))
local UI=require(RS:WaitForChild("Interface"))
while not workspace.CurrentCamera do task.wait() end
local view=V.new()
local neighbors={}
local mobile=UIS.TouchEnabled and not UIS.MouseEnabled
local v3,cf=Vector3.new,CFrame.new
local data,ui,seq=nil,nil,0
local yaw,pitch,zoom=0,0,1
local looking,first,exitSent=false,false,0
local modalZoom=false
local cursor=Vector2.new(0,0)
local focused={}
local function now() return workspace:GetServerTimeNow() end
local function playing() return data and data.phase=="play" end
local function cooking() return playing() and data.state.cooks[uid]==true end
local function mode() return playing() and data.state.mode[uid] or nil end
local function street() return data and data.phase=="home" end
local function allow() return (playing() or street()) and not ui.modal and not ui:isTransition() end
local function root() return localPlayer.Character and localPlayer.Character:FindFirstChild("HumanoidRootPart") end
local function nearest()
    local p=root()
    if not p or not playing() then return "" end
    local s=data.state
    return Layout.nearest(p.Position.X-(s.base or data.offset),p.Position.Z,s.hands[uid],s.players)
end
local function walkTarget(key)
    local s=data.state
    local p=root()
    if not p or s.players==1 then return 1 end
    return Layout.closest(s.players,p.Position.X-(s.base or data.offset),p.Position.Z,key)
end
local function send(op,key,requested)
    if op=="exit" then
        if not cooking() or os.clock()<exitSent then return end
        exitSent=os.clock()+.25
    end
    seq+=1
    if op=="enter" and not key then key=nearest() end
    key=key or ""
    local s=data and data.state
    local num=tonumber(key:match("^Guest_(%d+)"))
    local lane=s
    if requested and s and requested~=(s.seats[uid] or 1) then
        for _,other in ipairs(s.other or {}) do if other.i==requested then lane=other;break end end
    end
    local target=s and (num and s.orders[num] or lane.places[key])
    local held=s and s.hands[uid]
    local version=target and target.id or -1
    if s and Layout.shelves[key] then version=G.Supply.version(s,key) end
    remote:FireServer(op,key,data and data.room or 0,version,seq,held and held.id or -1,s and s.seats[uid] or 1,mode() or "",requested)
end
ui=UI.new(localPlayer,uid,send,mobile)
local function tone(path,pitchValue)
    local snd=Instance.new("Sound")
    snd.SoundId="rbxasset://sounds/"..path
    snd.Volume=.35;snd.PlaybackSpeed=pitchValue;snd.Parent=ui.gui
    return snd
end
local chop=tone("switch.wav",.88)
local ping=tone("electronicpingshort.wav",1.32)
local click=tone("switch.wav",1.65)
local fanfare={tone("electronicpingshort.wav",1),tone("electronicpingshort.wav",1.26),tone("electronicpingshort.wav",1.5),tone("electronicpingshort.wav",2)}
-- A light original bell pattern uses bundled samples; no published audio IDs.
local melody={1,1.26,1.5,0,1.89,1.5,1.26,0,1.12,1.335,1.68,0,1.5,1.26,1.12,0,
    .84,1,1.26,1.5,1.68,0,1.26,0,.89,1.12,1.335,1.68,1.5,0,1,0}
local chime=tone("electronicpingshort.wav",1)
local nextBeat,beat=0,0
local function music(t)
    chime.Volume=.105*ui.settings.music
    ping.Volume=.4*ui.settings.effects
    click.Volume=.28*ui.settings.effects
    if t<nextBeat then return end
    nextBeat=t+.365
    beat=beat%#melody+1
    local note=melody[beat]
    if note>0 and ui.settings.music>0 then
        chime.PlaybackSpeed=note*.79
        chime:Play()
    end
end
local function sound(s)
    if ui.settings.effects>0 then s:Play() end
end
local function signs(model)
    local function sign(key,msg)
        local g=model:FindFirstChild(key,true)
        local p=g and g:FindFirstChild(key.."Plate")
        if not p or p:FindFirstChild("Lettering") then return end
        local sg=Instance.new("SurfaceGui")
        sg.Name="Lettering";sg.Face=Enum.NormalId.Back;sg.CanvasSize=Vector2.new(1080,200)
        sg.LightInfluence=.15;sg.Parent=p
        local l=Instance.new("TextLabel")
        l.Size=UDim2.fromScale(.98,.91);l.Position=UDim2.fromScale(.01,.045)
        l.Text=msg;l.TextSize=130;l.BackgroundTransparency=1;l.Font=Enum.Font.GothamBlack
        l.TextColor3=Color3.fromRGB(255,247,212);l.Parent=sg
    end
    sign("FrontSign","TOAST RUSH")
    sign("KitchenSign","MORNING CLUB")
end
local Scenery=require(RS:WaitForChild("Scenery"))
local scene=Scenery.new(Scenery.ready(RS),Layout,require(RS:WaitForChild("Griddles")),
    workspace:WaitForChild("MorningStreet"),workspace,signs)
local savedZoom,zoomRelease=nil,0
local function restoreZoom()
    if not savedZoom then return end
    localPlayer.CameraMinZoomDistance=savedZoom[1]
    localPlayer.CameraMaxZoomDistance=savedZoom[2]
    savedZoom=nil
end
local function forceThird(cam,temporary)
    if not temporary then first=false end
    restoreZoom()
    localPlayer.CameraMode=Enum.CameraMode.Classic
    UIS.MouseBehavior=Enum.MouseBehavior.Default;UIS.MouseIconEnabled=true
    savedZoom={localPlayer.CameraMinZoomDistance,localPlayer.CameraMaxZoomDistance}
    local distance=math.max(8,savedZoom[1])
    localPlayer.CameraMaxZoomDistance=math.max(distance,savedZoom[2])
    localPlayer.CameraMinZoomDistance=distance
    zoomRelease=os.clock()+.45
    local p=root()
    if cam and p then
        local focus=p.Position+v3(0,1.6,0)
        local back=-cam.CFrame.LookVector
        cam.Focus=cf(focus)
        cam.CFrame=CFrame.lookAt(focus+back*distance,focus)
    end
end
local function resetMouse()
    restoreZoom()
    modalZoom=false
    looking=false
    localPlayer.CameraMode=Enum.CameraMode.Classic
    UIS.MouseBehavior=Enum.MouseBehavior.Default
    UIS.MouseIconEnabled=true
end
local function showAll()
    for part,v in pairs(focused) do if part.Parent then part.LocalTransparencyModifier=v end end
    table.clear(focused)
end
local scanAt=0
local localParts={}
local function hideActors(t)
    -- Reapply after Roblox's camera controller, but discover new avatar parts at 4 Hz.
    if t<scanAt and next(focused) then
        for _,part in ipairs(localParts) do
            if part.Parent and part.LocalTransparencyModifier~=1 then part.LocalTransparencyModifier=1 end
        end
        return
    end
    table.clear(localParts)
    do
        scanAt=t+.25
        for _,pl in ipairs(Players:GetPlayers()) do
            local c=pl.Character
            if c then
                for _,part in ipairs(c:GetDescendants()) do
                    if part:IsA("BasePart") then
                        if focused[part]==nil then focused[part]=part.LocalTransparencyModifier end
                        if pl==localPlayer then table.insert(localParts,part) end
                    end
                end
            end
        end
    end
    for part in pairs(focused) do
        if not part.Parent then focused[part]=nil
        elseif part.LocalTransparencyModifier~=1 then part.LocalTransparencyModifier=1 end
    end
end
local function walkCamera()
    local cam=workspace.CurrentCamera
    if not cam then return end
    cam.CameraType=Enum.CameraType.Custom;cam.FieldOfView=69
    local p=root()
    if p then
        local human=localPlayer.Character:FindFirstChildOfClass("Humanoid")
        if human then cam.CameraSubject=human end
        local held=data.state.hands[uid]
        local toward=held and held.kind=="Parcel" and 1 or -1
        local eye=p.Position+v3(0,1.75,0)
        cam.CFrame=CFrame.lookAt(eye+v3(0,2.45,-toward*4.4),eye+v3(0,-.7,toward*3))
    end
    localPlayer.CameraMode=first and Enum.CameraMode.LockFirstPerson or Enum.CameraMode.Classic
    if not first then forceThird(cam) end
end
local pendingStreet=false
local function streetCamera(cam)
    local p=root()
    cam.CameraType=Enum.CameraType.Custom
    cam.FieldOfView=68
    if not p or not Layout.inStreet(p.Position) then return end
    local h=localPlayer.Character:FindFirstChildOfClass("Humanoid")
    if h then cam.CameraSubject=h end
    local focus=p.Position+v3(0,1.55,0)
    cam.CFrame=CFrame.lookAt(focus+v3(0,1.75,9.6),focus)
    cam.Focus=cf(focus)
    forceThird(cam)
    pendingStreet=false
end
local function boardAt(pos)
    local ray=workspace.CurrentCamera:ViewportPointToRay(pos.X,pos.Y)
    if math.abs(ray.Direction.Z)<.01 then return nil end
    local back=ray.Direction.Z>0
    local t=(Layout.front+(back and 73.32 or 7.68)-ray.Origin.Z)/ray.Direction.Z
    if t<0 then return nil end
    local p=ray.Origin+ray.Direction*t
    if p.Y<1 or p.Y>17 then return nil end
    if back then return math.abs(p.X+54)<8.5 and 3 or nil end
    if math.abs(math.abs(p.X)-63)<8.5 then return p.X<0 and 1 or 2 end
    return nil
end
local function shopAt(pos)
    local ray=workspace.CurrentCamera:ViewportPointToRay(pos.X,pos.Y)
    if math.abs(ray.Direction.Z)<.01 then return nil end
    local back=ray.Direction.Z>0
    local t=((back and Layout.back or Layout.front)-ray.Origin.Z)/ray.Direction.Z
    if t<0 then return nil end
    local target=ray.Origin+ray.Direction*t
    if back then
        local panel=ray.Origin+ray.Direction*((Layout.front+79.14-ray.Origin.Z)/ray.Direction.Z)
        if math.abs(math.abs(panel.X)-29.75)<6.85 and panel.Y>4.5 and panel.Y<20.75 then
            return panel.X>0 and 7 or 8
        end
    end
    if not back then
        -- The hanging badges and chef reliefs stand proud of the shop wall.
        -- Hit them on their own depth planes to avoid picking the next shop.
        for _,depth in ipairs({3.91,2.02}) do
            local dist=(Layout.front+depth-ray.Origin.Z)/ray.Direction.Z
            if dist>0 then
                local point=ray.Origin+ray.Direction*dist
                for i=1,6 do
                    local shop=Layout.shops[i]
                    local dx=point.X-shop.x
                    if depth>3 then
                        if point.Y>=6.15 and point.Y<=9.48 and math.abs(math.abs(dx)-6.19)<1.15 and (shop.team or dx>0) then
                            return i
                        end
                    elseif point.Y>=9.3 and point.Y<=16.05 and math.abs(dx)<(shop.team and 5.95 or 3.45) then
                        return i
                    end
                end
            end
        end
    end
    if target.Y<-.6 or target.Y>(back and 14 or 14.5) then return nil end
    for i,shop in ipairs(Layout.shops) do
        if (shop.duel~=nil)==back and math.abs(shop.x-target.X)<(back and 9 or 7.44) then return i end
    end
    return nil
end
local blend,blendAt,blendFov
local previousCamera={}
local function scriptCamera(cam)
    local v=cam.ViewportSize
    local ax=v.X/math.max(1,v.Y)
    local offset=data.offset
    local dz=data.z or 0
    if cam.CameraType~=Enum.CameraType.Scriptable then cam.CameraType=Enum.CameraType.Scriptable end
    local prev=previousCamera
    if cooking() and not blend and prev.state==data.state and prev.cam==cam and prev.w==v.X and prev.h==v.Y
        and prev.pitch==pitch and prev.yaw==yaw and prev.zoom==zoom and prev.look==looking
        and prev.frame==cam.CFrame and prev.fov==cam.FieldOfView and UIS.MouseIconEnabled
        and UIS.MouseBehavior==(looking and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default) then return end
    if mode()=="Fridge" then
        local target=v3(offset+11,4.1,dz-.6)
        cam.FieldOfView=math.clamp(math.deg(2*math.atan(math.max(5.1,3.55/ax)/9.8)),48,108)
        cam.CFrame=CFrame.lookAt(target+v3(0,.22,9.8),target)
        cam.Focus=cf(target)
    elseif mode()=="Prep" then
        local target=v3(offset+6.06,3.76,dz+1.13)
        cam.FieldOfView=math.clamp(math.deg(2*math.atan(math.max(1.68,1.65/ax)/4.52)),40,96)
        cam.CFrame=CFrame.lookAt(target+v3(0,3.75,2.53),target)
        cam.Focus=cf(target)
    elseif cooking() then
        local wide=data.state.level==3
        local target=v3(offset,3.4,dz+(wide and .33 or -.48))
        local away=math.clamp(.97/math.max(.35,ax),1,1.43)
        local eye=target+v3(0,7.37,7.16)*away*(wide and 1.13 or 1)
        cam.FieldOfView=math.clamp(math.deg(2*math.atan(.93/math.max(.5,ax*away)))*zoom,math.min(45,47*zoom),112)
        cam.CFrame=CFrame.lookAt(eye,target)*CFrame.Angles(pitch,yaw,0)
        cam.Focus=cf(target)
    else
        local base=data.state and (data.state.base or data.offset) or 0
        local center=base+(data.state and Layout.plans[data.state.players].step/2 or 0)
        local front=data.phase=="queue" and Layout.front or 21
        local target=v3(center-2,7.2,front)
        cam.FieldOfView=53
        cam.CFrame=CFrame.lookAt(v3(center+6+math.sin(os.clock()*.23)*1.5,7.45,front+19),target)
        cam.Focus=cf(target)
    end
    if blend then
        local t=math.clamp((now()-blendAt)/.27,0,1)
        t=t*t*(3-2*t)
        cam.CFrame=blend:Lerp(cam.CFrame,t)
        cam.FieldOfView=blendFov+(cam.FieldOfView-blendFov)*t
        if t>=1 then blend=nil end
    end
    prev.cam=cam;prev.state=data.state;prev.w=v.X;prev.h=v.Y
    prev.pitch=pitch;prev.yaw=yaw;prev.zoom=zoom;prev.look=looking
    prev.frame=cam.CFrame;prev.fov=cam.FieldOfView
    UIS.MouseIconEnabled=true
    UIS.MouseBehavior=looking and Enum.MouseBehavior.LockCurrentPosition or Enum.MouseBehavior.Default
end
UIS.WindowFocusReleased:Connect(function()
    if looking then looking=false;UIS.MouseBehavior=Enum.MouseBehavior.Default end
end)
local function point()
    if not cooking() and first then return workspace.CurrentCamera.ViewportSize*.5 end
    if mobile and not UIS.MouseEnabled then return cursor end
    return UIS:GetMouseLocation()
end
-- Surface targets use local coordinates. A raised slice, glove or other chef
-- cannot consume a click. Higher layers count toward the target silhouette.
local function hit(pos)
    local cam=workspace.CurrentCamera
    local ray=cam:ViewportPointToRay(pos.X,pos.Y)
    local o,d=ray.Origin,ray.Direction
    local isCook=cooking()
    local s=data.state
    local dx,dz=data.offset,data.z or 0
    local nearView=view
    local selectedLane
    if not isCook and s.players>1 then
        selectedLane=walkTarget("")
        local a=Layout.station(s.players,selectedLane)
        dx,dz=s.base+a.x,a.z
        for j,other in ipairs(s.other) do if other.i==selectedLane then nearView=neighbors[j] end end
    end
    local key,dist=nil,math.huge
    local aim=v3(dx,3.4,dz+.3)
    if mode()=="Fridge" then
        if d.Z<-.01 then
            local p=o+d*((dz-.45-o.Z)/d.Z)
            for k,slot in pairs(Layout.shelves) do
                if math.abs(p.X-dx-slot.x)<.732 and math.abs(p.Y-slot.y-.59)<.85 then return k,aim end
            end
        end
        return nil,aim
    end
    if mode()=="Prep" then
        if d.Y<-.01 then
            local p=o+d*((3.73-o.Y)/d.Y)
            if math.abs(p.X-dx-6.06)<1.42 and math.abs(p.Z-dz-1.13)<1.28 then return "Prep",aim end
        end
        return nil,aim
    end
    if not isCook and d.Z<-.01 then
        local index=walkTarget("Fridge")
        local f=Layout.station(s.players,index)
        local p=o+d*((f.z+.23-o.Z)/d.Z)
        if p.Z<o.Z and math.abs(p.X-(s.base or dx)-f.x-11)<1.77 and p.Y>.4 and p.Y<8.34 then return "Fridge",aim,index end
    end
    if d.Y<-.01 then
        local flat=o+d*((3.41-o.Y)/d.Y)
        aim=v3(math.clamp(flat.X-dx,-7.39,7.39)+dx,3.41,math.clamp(flat.Z-dz,-3.14,s.level==3 and 3.63 or 2.1)+dz)
        for k,t in pairs(Layout.targets) do
            if k:match("^Hot_") and not G.active(s,k) then continue end
            local pass=k:match("^Pass")
            if k=="Prep" and not Layout.station(s.players,selectedLane or s.seats[uid] or 1).prep then continue end
            if t.y>0 and (isCook or pass or k=="Prep") then
                local ht=nearView:height(k)
                local targetY=t.y+ht*.52
                local distance=(targetY-o.Y)/d.Y
                local rx=math.abs(o.X+d.X*distance-dx-t.x)/(t.w*.51)
                if rx>1 then continue end
                local rz=math.abs(o.Z+d.Z*distance-dz-t.z)/(t.d*.51+ht*.37)
                local cost=rx*rx+rz*rz
                if rx<=1 and rz<=1 and cost<dist and targetY<o.Y then key,dist=k,cost end
            end
        end
        if not isCook and not key and math.abs(flat.X-dx)<7.5 and flat.Z-dz>=-3.55 and flat.Z-dz<2.7 then key="Enter" end
    end
    if not isCook then
        for i in ipairs(data.state.orders) do
            local k="Guest_"..i
            local center=view:at(k).Position+v3(0,4,0)
            local along=(center-o):Dot(d)
            local p=o+d*along
            if along>0 and math.abs(p.X-center.X)<2.15 and math.abs(p.Z-center.Z)<2.5 and p.Y>=2.1 and p.Y<=6.7 then key=k;selectedLane=nil end
        end
    end
    return key,aim,selectedLane
end
local function selected(pos)
    local pin=ui:pinTarget(pos)
    if pin then return pin,nil,ui.pinLanes and ui.pinLanes[pin] end
    return hit(pos)
end
local function doClick(pos)
    if not allow() or looking then return end
    if street() then
        local cat=boardAt(pos)
        if cat then ui:openRank(cat);return end
        local i=shopAt(pos)
        if i then send("visit",tostring(i)) end
        return
    end
    local key,_,lane=selected(pos)
    if key=="Enter" then send("enter","",lane)
    elseif key=="Fridge" or (key=="Prep" and not cooking()) then send("enter",key,lane)
    elseif key then send("click",key,lane)
    elseif not cooking() then ui:notice("조리대를 클릭하거나 주문 손님을 선택하세요") end
end
local function rotate(dx,dy)
    local gain=.0034*ui.settings.sensitivity
    yaw=math.clamp(yaw-dx*gain,-.89,.89)
    pitch=math.clamp(pitch-dy*gain,-.54,.49)
end
UIS.InputBegan:Connect(function(input,processed)
    if processed or not data or ui:isTransition() or UIS:GetFocusedTextBox() then return end
    local key=input.KeyCode
    local t=input.UserInputType
    -- Shortcuts are checked before the modal guard so the same key closes a panel.
    if key==Enum.KeyCode.R and (playing() or street()) then ui:toggle("book");return end
    if key==Enum.KeyCode.K and (playing() or street()) then ui:toggle("settings");return end
    if not allow() then return end
    if looking and key~=Enum.KeyCode.S and key~=Enum.KeyCode.Backspace then return end
    if t==Enum.UserInputType.MouseButton1 and not mobile then doClick(point())
    elseif street() then
        if key==Enum.KeyCode.E then
            local p=root()
            local index=p and Layout.near(p.Position,false)
            if index then send("visit",tostring(index)) end
        end
    elseif t==Enum.UserInputType.MouseButton2 and cooking() and not mode() then looking=true;UIS.MouseBehavior=Enum.MouseBehavior.LockCurrentPosition
    elseif key==Enum.KeyCode.E then
        if mode() then return end
        if cooking() then
            local k=selected(point())
            if k and k:match("^Hot") then send("flip",k) else ui:notice("뒤집을 재료를 가리키고 E를 누르세요") end
        else send("enter") end
    elseif key==Enum.KeyCode.Q then
        if data.state.hands[uid] then send("discard") else ui:notice("버릴 재료를 먼저 집으세요") end
    elseif key==Enum.KeyCode.V and not cooking() then
        if first then forceThird(workspace.CurrentCamera)
        else
            restoreZoom();first=true;localPlayer.CameraMode=Enum.CameraMode.LockFirstPerson
        end
    elseif (key==Enum.KeyCode.S or key==Enum.KeyCode.Backspace) and cooking() then send("exit") end
end)
UIS.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton2 and looking then
        looking=false;UIS.MouseBehavior=Enum.MouseBehavior.Default
    end
end)
UIS.InputChanged:Connect(function(input,processed)
    if not allow() or not cooking() or mode() then return end
    local t=input.UserInputType
    if t==Enum.UserInputType.MouseMovement and looking then rotate(input.Delta.X,input.Delta.Y)
    elseif t==Enum.UserInputType.MouseWheel and not processed then zoom=math.clamp(zoom-input.Position.Z*.075,.68,1.2) end
end)
UIS.TouchTapInWorld:Connect(function(pos,processed)
    if processed or not allow() then return end
    cursor=pos
    doClick(pos)
end)
UIS.TouchMoved:Connect(function(input,processed)
    if processed or not allow() or not cooking() or mode() then return end
    cursor=Vector2.new(input.Position.X,input.Position.Y)
    rotate(input.Delta.X,input.Delta.Y)
end)
local victory
local function endShow()
    if not victory then return end
    victory.folder:Destroy()
    ui.podium=nil;victory=nil
end
ui.skipAward=function() endShow();ui:draw() end
local function champions(packet)
    local set=Instance.new("Folder");set.Name="AwardShow";set.Parent=workspace
    victory={folder=set,started=now(),figures={}}
    local names={}
    for i,chef in ipairs(packet.winners) do
        table.insert(names,chef.name)
        local p=Players:GetPlayerByUserId(tonumber(chef.id))
        local avatar=p and p.Character
        if not avatar then continue end
        local saved=avatar.Archivable;avatar.Archivable=true
        local ok,copy=pcall(function() return avatar:Clone() end)
        avatar.Archivable=saved
        if not ok or not copy then continue end
        for _,part in ipairs(copy:GetDescendants()) do
            if part:IsA("LuaSourceContainer") or part:IsA("BillboardGui") or part:IsA("Sound") then part:Destroy()
            elseif part:IsA("BasePart") then
                part.Anchored=true;part.CanCollide=false;part.CanTouch=false;part.CanQuery=false;part.LocalTransparencyModifier=0
            end
        end
        local h=copy:FindFirstChildOfClass("Humanoid")
        if h then h.DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None end
        copy.Parent=set
        local x=(i-(#packet.winners+1)*.5)*5.25
        table.insert(victory.figures,{actor=copy,x=x})
    end
    ui.podium=table.concat(names," + ")
    for i=1,48 do
        local p=Instance.new("Part")
        p.Name="Confetti";p.Anchored=true;p.CanCollide=false;p.CanQuery=false
        p.Color=Color3.fromHSV((i*.237)%1,.8,1)
        p.Size=v3(.16,.36,.045);p.Parent=set
        victory[i]=p
    end
end
local function awardCamera(cam,t)
    local dt=t-victory.started
    if dt>5 then endShow();ui:draw();return end
    local z=Layout.front+161
    local target=v3(0,6.3,z)
    cam.CameraType=Enum.CameraType.Scriptable;cam.FieldOfView=47
    local distance=math.max(18,20*cam.ViewportSize.Y/cam.ViewportSize.X)
    cam.CFrame=CFrame.lookAt(target+v3(2*math.sin(dt*1.2),.83,-distance-3+dt*.6),target)
    cam.Focus=cf(target)
    for _,v in ipairs(victory.figures) do
        local hop=math.max(0,math.sin(dt*7.3+v.x*.3))
        v.actor:PivotTo(cf(v.x,5.47+hop*1.28,z)*CFrame.Angles(0,.17*math.sin(dt*4),hop*.13))
    end
    for i,p in ipairs(victory) do
        p.CFrame=cf(i*3.77%23-11.5+math.sin(dt*3+i),15-(dt*5+i*2.7)%16,z-2-i%6)*CFrame.Angles(i,dt*3,i+dt*5)
    end
end
remote.OnClientEvent:Connect(function(packet,note,fx)
    if packet.rank then ui:rankPacket(packet);return end
    local old=data
    local wasCook=cooking()
    local oldMode=mode()
    data=packet
    local change=not old or old.room~=data.room or old.phase~=data.phase or old.offset~=data.offset or old.z~=data.z
    if change then
        table.clear(previousCamera)
        view:reset(data.offset,data.z)
        for _,other in pairs(neighbors) do other:reset(0);other.folder:Destroy() end
        neighbors={}
        pendingStreet=street()
        if pendingStreet then first=false end
    end
    scene(data)
    if street() and change then ui.lastBoard=nil end
    if change or wasCook~=cooking() or oldMode~=mode() then
        blend=nil
        if not change and cooking() and (mode() or oldMode) then
            local cam=workspace.CurrentCamera
            blend,blendAt,blendFov=cam.CFrame,now(),cam.FieldOfView
        end
        resetMouse();showAll();yaw=0;pitch=0;zoom=1;exitSent=0
        if playing() and not cooking() then walkCamera() end
        cursor=workspace.CurrentCamera.ViewportSize*.5
    end
    if playing() then
        local t=now()
        view:update(data.state,t,uid)
        view:effect(fx,uid,t)
        for i,other in ipairs(data.state.other or {}) do
            if not neighbors[i] then
                neighbors[i]=V.new()
                neighbors[i]:reset(other.dx,other.dz)
            end
            other.reserve=data.state.reserve
            -- Reliable full packets remain self contained. Rebuild only changed worktops.
            local previous=not change and old.state.other and old.state.other[i]
            if not previous or previous.visualVersion~=other.visualVersion or other.opened
                or previous.opened or previous.level~=other.level or previous.i~=other.i then
                neighbors[i]:update(other,t,uid)
            end
        end
    end
    if change then
        endShow()
        if data.phase=="end" and data.winners and #data.winners>0 then champions(data) end
    end
    ui:update(data,note)
    if ui:isTransition() then looking=false;UIS.MouseBehavior=Enum.MouseBehavior.Default end
    if fx and fx.choose and street() then ui:chooseBattle(fx.choose) end
    local firstResult=change and data.phase=="end"
    if (fx and fx.served and data.tutorialReturn) or firstResult and (victory or data.newBest) then
        local room=data.room
        for i,snd in ipairs(fanfare) do
            task.delay((i-1)*.12,function() if data and data.room==room then snd.Volume=.35*ui.settings.effects;sound(snd) end end)
        end
    elseif firstResult then
        click.Volume=.28*ui.settings.effects;sound(click)
    elseif fx and (fx.served or fx.user==uid) then sound(fx.served and ping or click) end
end)
localPlayer.CharacterAdded:Connect(function(character)
    resetMouse()
    showAll()
    first=false
    local human=character:WaitForChild("Humanoid",10)
    if not human or localPlayer.Character~=character or not workspace.CurrentCamera then return end
    if playing() and not cooking() then walkCamera()
    elseif street() then pendingStreet=true end
end)
local lastBeat
local stepAt=0
-- This cache only handles visual hover. Clicks, taps and flips still hit-test on the input event.
local lastPick={}
local function hoverAt(cam,pos)
    local c=lastPick
    local size=cam.ViewportSize
    if c.state~=data.state or c.cam~=cam or c.frame~=cam.CFrame or c.fov~=cam.FieldOfView
        or c.width~=size.X or c.height~=size.Y or c.x~=pos.X or c.y~=pos.Y or c.stamp~=view.stamp then
        c.state=data.state;c.cam=cam;c.frame=cam.CFrame;c.fov=cam.FieldOfView
        c.width=size.X;c.height=size.Y;c.x=pos.X;c.y=pos.Y;c.stamp=view.stamp
        c.key,c.aim=hit(pos)
    end
    return c.key,c.aim
end
local streakAt=0
local function badges(t)
    if t<streakAt then return end
    streakAt=t+1
    for _,p in ipairs(Players:GetPlayers()) do
        local head=p.Character and p.Character:FindFirstChild("Head")
        if not head then continue end
        local count=p:GetAttribute("RushStreak") or 0
        local badge=head:FindFirstChild("HotChef")
        if count>=2 and not badge then
            badge=Instance.new("BillboardGui")
            badge.Name="HotChef";badge.Size=UDim2.fromOffset(215,30);badge.StudsOffset=v3(0,1.8,0)
            badge.MaxDistance=48;badge.Parent=head
            local line=Instance.new("TextLabel");line.Name="Caption";line.Size=UDim2.fromScale(1,1)
            line.BackgroundTransparency=.23;line.BackgroundColor3=Color3.fromRGB(47,28,38)
            line.TextColor3=Color3.fromRGB(255,209,86);line.TextScaled=true;line.Font=Enum.Font.GothamBold
            line.Parent=badge
        end
        if badge then
            badge.Enabled=count>=2 and not cooking()
            badge.Caption.Text="🔥 "..p.DisplayName.."  ·  "..count.."연승"
        end
    end
end
Run:BindToRenderStep("DinerView",Enum.RenderPriority.Camera.Value+2,function(dt)
    local cam=workspace.CurrentCamera
    if not data or not cam or cam.ViewportSize.X<20 or cam.ViewportSize.Y<20 then return end
    local t=now()
    if savedZoom and not modalZoom and os.clock()>=zoomRelease then restoreZoom() end
    badges(t)
    ui:transitionStep(t)
    ui.news.Visible=ui.newsUntil~=nil and os.clock()<ui.newsUntil and not ui.modal and not ui:isTransition()
    if street() then ui:paintRanks(false) end
    if playing() and not cooking() and ui.modal and first then
        if not modalZoom then forceThird(cam,true);modalZoom=true end
        UIS.MouseBehavior=Enum.MouseBehavior.Default
        UIS.MouseIconEnabled=true
    elseif modalZoom then
        restoreZoom()
        modalZoom=false
    end
    if victory then awardCamera(cam,t)
    elseif street() then
        if pendingStreet then streetCamera(cam) end
    elseif cooking() or not playing() then
        if ui.modal then looking=false end
        scriptCamera(cam)
        if cooking() then hideActors(t) end
    elseif ui.modal or not first then
        localPlayer.CameraMode=Enum.CameraMode.Classic
    else
        localPlayer.CameraMode=Enum.CameraMode.LockFirstPerson
    end
    local key,aim
    if playing() then
        if cooking() then key,aim=hoverAt(cam,point())
        elseif t>=stepAt then key,aim=hit(point()) end
        local job=data.state.places.Prep
        if mode()=="Prep" and job and job.kind=="PrepJob" then
            local beat=job.id*10+math.floor(5*math.clamp((t-job.started)/(job.readyAt-job.started),0,1))
            if beat~=lastBeat then chop.Volume=.33*ui.settings.effects;sound(chop);lastBeat=beat end
        end
        view:render(data.state,uid,cam,dt,t,aim,not ui.modal and not ui:isTransition() and key or nil)
    end
    if t>=stepAt then
        stepAt=t+(playing() and .049 or .08)
        music(t)
        if playing() then
            if not cooking() then
                ui.near=nearest()
                local pins=ui.pinLanes or {}
                pins.Fridge,pins.Prep,pins.Enter=walkTarget("Fridge"),walkTarget("Prep"),walkTarget("")
                ui.pinLanes=pins
            else ui.pinLanes=nil end
            for i,other in ipairs(data.state.other or {}) do
                local n=neighbors[i]
                if other.places.Prep or n.blade or other.opened or n.angle>0 then
                    n:pantry(other,t,math.min(.2,t-(n.lastPantry or t-.05)))
                end
                n.lastPantry=t
                if t>=n.refreshAt then n:update(other,t,uid) end
            end
        end
        ui:resize(cam.ViewportSize)
        if not street() then ui:step(t,key,point(),view) end
        if Lighting.ExposureCompensation~=ui.settings.light then Lighting.ExposureCompensation=ui.settings.light end
    end
end)
task.spawn(function()
    pcall(function()
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,false)
        StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack,false)
    end)
end)
send("sync")
task.spawn(function()
    while not data do task.wait(2);if not data then send("sync") end end
end)
