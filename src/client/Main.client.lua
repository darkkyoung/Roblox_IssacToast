local storage=game:GetService("ReplicatedStorage")
local players=game:GetService("Players")
local player=players.LocalPlayer
local actor=tostring(player.UserId)
local function child(parent,name)
    local instance=parent:WaitForChild(name,20)
    assert(instance,"[TOAST] Missing "..name.."; server: "..tostring(storage:GetAttribute("ToastBoot")))
    return instance
end
local shared=child(storage,"Toast")
local world=child(workspace,"Blockout")
local net=child(storage,"ToastNet")
for _,name in ipairs({"ActionRequest","ActionResult","StateSnapshot"}) do child(net,name) end
local config=require(child(shared,"Config"))
local cooking=require(child(shared,"CookingRules"))
local catalog=require(child(shared,"Catalog")).new()
local layout=require(child(shared,"Layout"))
local languages=require(child(shared,"Strings"))
local strings=if string.sub(player.LocaleId,1,2)=="ko" then languages.ko else languages.en
local function t(key) return strings[key] or key end
local W=require(child(script.Parent,"Widgets"))
local I=require(child(shared,"Interaction"))
local camera=require(child(script.Parent,"CameraController"))(player)
local view=require(child(script.Parent,"KitchenView"))(world,catalog,cooking,config,I,
    require(child(script.Parent,"FoodModels")),require(child(script.Parent,"CustomerView")),players,actor,t)
local send=require(child(script.Parent,"InputController"))(net,actor,I)
local gui=W.make(child(player,"PlayerGui"),"ScreenGui",{Name="ToastRush",ResetOnSpawn=false,
    ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets,DisplayOrder=15,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local root=W.panel(gui)
root.BackgroundTransparency=1
root.Size=UDim2.fromScale(1,1)
local rect,text=W.rect,W.text
local state,selected,feedback,untilAt=nil,nil,"",0
local function now() return workspace:GetServerTimeNow() end
local function note(msg) feedback=t(msg);untilAt=now()+1.65 end
local function action(kind,key,order) send(state,kind,key,order) end
local lobby=W.panel(root)
local title=text(lobby,t("Loading"),nil,nil,20)
local lanes,gatePrompts={},{}
local names=text(lobby,"")
local start=text(lobby,t("Start"),W.orange,function() action("Start",state.room) end)
local leave=text(lobby,t("Leave"),W.paper,function() action("Leave",state.room) end)
for index,id in ipairs(config.rooms) do
    local function join()
        if state and state.phase=="Lobby" and not state.room then action("Join",id) end
    end
    lanes[id]=text(lobby,"",({W.green,W.orange,W.red})[index],join)
    local prompt=W.make(child(child(world,"Lobby"),id),"ProximityPrompt",{
        ActionText=t("Waiting"),ObjectText=t(id),MaxActivationDistance=10,RequiresLineOfSight=false,Enabled=false})
    prompt.Triggered:Connect(join)
    gatePrompts[id]=prompt
end
local function lobbyView(s,w,h,time)
    local width=math.min(560,w-12)
    local height=if s.room then 154 else 116
    rect(lobby,(w-width)/2,math.max(4,(h-height)*.62),width,height)
    rect(title,6,5,width-12,35)
    for i,id in ipairs(config.rooms) do
        local lane=s.rooms[id]
        local btn=lanes[id]
        btn.Visible=not s.room
        btn.Text=t(id).."  "..lane.count.."/4\n"..t(lane.phase)
        btn.BackgroundTransparency=if lane.phase=="Waiting" then 0 else .5
        local step=(width-12)/3
        rect(btn,8+(i-1)*step,44,step-4,64)
        gatePrompts[id].Enabled=not s.room and lane.phase=="Waiting"
    end
    names.Visible=s.room~=nil
    leave.Visible=names.Visible
    start.Visible=names.Visible
    if s.room then
        local lane=s.rooms[s.room]
        local list={}
        for i,id in ipairs(s.players) do
            local p=players:GetPlayerByUserId(tonumber(id))
            table.insert(list,(i==1 and t("Host")..": " or "")..(p and p.DisplayName or id))
        end
        title.Text=t(s.room).."   "..lane.count.."/4   ·   "..t("ham_cheese")
        names.Text=table.concat(list,"   /   ")
        rect(names,8,41,width-16,44)
        local can=s.players[1]==actor and lane.phase=="Waiting"
        start.Text=if lane.depart then t("Countdown").." "..math.max(0,math.ceil(lane.depart-time)).."s" elseif can then t("Start") else t("Wait")
        start.Active=can
        start.Interactable=can
        start.BackgroundColor3=can and W.orange or W.steel
        rect(start,8,94,width*.65-12,52)
        rect(leave,width*.65,94,width*.35-8,52)
    else title.Text=if time<untilAt then feedback else t("Intro") end
end

local gameView=W.panel(root)
gameView.Size=UDim2.fromScale(1,1)
gameView.BackgroundTransparency=1
gameView.Visible=false
local status=text(gameView,"",nil,nil,17)
local orderView=require(child(script.Parent,"OrderView"))(W,gameView,t,function(id) selected=id end)
local aimGui=W.make(child(player,"PlayerGui"),"ScreenGui",{Name="ToastAim",ResetOnSpawn=false,
    ScreenInsets=Enum.ScreenInsets.None,DisplayOrder=14,Enabled=false})
local aim=W.panel(aimGui,W.paper)
aim.Size=UDim2.fromOffset(6,6)
aim.Position=UDim2.new(.5,-3,.5,-3)
aim.BorderSizePixel=1
aim.BorderColor3=W.ink
local hint=text(gameView,"",nil,nil,14)
local hand=text(gameView,"",nil,nil,14)
local targets=I.targets()
local confirm
local function held() return state.objects["hand:"..actor] end
local function context(key,ticket)
    if not state or state.phase~="Playing" then return end
    local d=targets[key]
    local item=state.objects[key]
    local stage
    if d.kind=="grill" and item then
        stage=cooking.evaluate(item,now(),catalog.ingredient(item.definitionId),config.levels[state.round.difficulty])
    end
    local primary,secondary=I.intent(d.kind,held(),item,stage)
    local title=d.ingredient or ({grill="Place",prep="Prep",rest="Rest",serve="Counter",wrap="Wrap",trash="Discard"})[d.kind]
    local caption=t(title)
    if item then
        if item.layers and item.state=="Open" then
            local list={}
            for _,id in ipairs(item.layers) do table.insert(list,t(id)) end
            caption=table.concat(list," · ")
        else caption=t(item.state or item.definitionId)..(stage and " · "..t(stage) or "") end
    end
    local orderId
    if d.kind=="serve" then
        for _,o in ipairs(state.orders) do
            if o.orderId==(ticket or selected) then orderId=o.orderId;caption=caption.." #"..o.number end
        end
    end
    return {key=key,title=caption,primary=primary,secondary=secondary,order=orderId}
end
local function perform(info,secondary)
    if not info.near then note("TooFar");return end
    local op=if secondary then info.secondary else info.primary
    if op=="Clear" then
        local version=I.version(state.objects,state.versions,actor,info.key)
        if not confirm or confirm.key~=info.key or version~=confirm.version or now()>confirm.expires then
            confirm={key=info.key,version=version,expires=now()+2}
            note("Confirm")
            return
        end
    end
    confirm=nil
    if op=="Serve" and not info.order then note("Select");return end
    if op then action(op,info.key,info.order)
    elseif not secondary then
        if held() then note("HandsFull")
        elseif state.objects[info.key] then note("NeedTop")
        else note("NeedIngredient") end
    end
end
local controls=require(child(script.Parent,"WorldInput"))(view,players,I,context,perform,function(index)
    local order=state.orders[index]
    if order then selected=order.orderId end
end)
local aux=text(gameView,"",W.orange,function() controls.use(true) end)
local touch=game:GetService("UserInputService").TouchEnabled
local function kitchen(s,w,h,time,info)
    local l=layout(w,h)
    local left=math.max(0,math.ceil(s.round.finish-time))
    local stats=s.stats
    status.Text=string.format("%d:%02d  ·  %d %s  ·  %s %d/%d",math.floor(left/60),left%60,
        stats.points,t("Team"),t("Target"),stats.served,s.round.target)
    rect(status,4,1,l.stats,l.short and 44 or 26)
    orderView(s,time,selected,l)
    local item=held()
    local content=if time-s.round.start<10 then t("Help") else t("Recipe")
    if item then
        local stage=""
        if item.heat and catalog.ingredient(item.definitionId).seconds then
            local value=cooking.evaluate(item,time,catalog.ingredient(item.definitionId),config.levels[s.round.difficulty])
            stage=" · "..t(value)
        end
        content=t("Held")..": "..t(item.state or item.definitionId)..stage
    end
    hand.Text=content
    local span=math.min(340,w*(touch and .49 or .83))
    rect(hand,(w-span)/2,h-29,span,25)
    local alt=info and info.near and info.secondary
    aux.Visible=touch and alt~=nil and alt~=false
    if aux.Visible then
        aux.Text=t(alt)
        rect(aux,w/2-49,h-78,98,45)
    end
    local msg=""
    if time<untilAt then msg=feedback
    elseif info then
        msg=info.title
        if not info.near then msg=msg.."  ·  "..t("TooFar")
        elseif info.primary then msg=msg.."  |  "..(touch and t("Tap") or "E").."  "..t(info.primary) end
        if alt and not touch then msg=msg.."  |  Q  "..t(alt) end
    elseif time-s.round.start<7 then msg=t("Aim") end
    hint.Visible=msg~=""
    hint.Text=msg
    local width=math.min(l.hintW,math.max(126,26+#msg*7))
    rect(hint,(w-width)/2,math.min(l.hintY,h-108),width,24)
end

local results=W.panel(root)
results.Visible=false
local resultTitle=text(results,t("Summary"),nil,nil,24)
local resultBody=text(results,"",W.paper,nil,18)
local back=text(results,t("Return"),W.orange,function() action("Return","") end)
back.Modal=true
local function resultView(s,w,h,time)
    local width,height=math.min(w-12,460),math.min(h-8,330)
    rect(results,(w-width)/2,(h-height)/2,width,height)
    rect(resultTitle,5,0,width-10,36)
    rect(resultBody,8,38,width-16,height-98)
    rect(back,8,height-54,width-16,46)
    local a=s.stats
    local p=a.personal[actor]
    resultBody.Text=table.concat({
        t(s.round.difficulty).."  ·  "..s.round.partySize..t("Players").."   |   "..a.points.." "..t("Team"),
        t("Target").." "..a.served.."/"..s.round.target.."    "..t("Expired").." "..a.expired.."    "..t("Wrong").." "..a.wrong,
        t("Accuracy").." "..(a.accuracy and a.accuracy.."%" or "—").."    "..t("Best").." "..a.best,
        t("My").."    "..p.cooked.." / "..p.wrapped.." / "..p.served,
        s.leaver and t("Unranked") or ""},"\n")
    back.Text=t("Return").."   "..math.max(0,math.ceil(s.round.finish+config.returnDelay-time)).."s"
end
local function refresh()
    if not state then return end
    local w,h=root.AbsoluteSize.X,root.AbsoluteSize.Y
    if w<100 or h<100 then return end
    local time=now()
    local inLobby=state.phase=="Lobby"
    lobby.Visible=inLobby
    gameView.Visible=state.phase=="Playing"
    results.Visible=state.phase=="Finished"
    camera(gameView.Visible)
    aimGui.Enabled=gameView.Visible
    view.refresh(state,time,selected)
    local info=controls.update(gameView.Visible)
    if inLobby then lobbyView(state,w,h,time)
    elseif gameView.Visible then kitchen(state,w,h,time,info)
    else resultView(state,w,h,time) end
end
net.StateSnapshot.OnClientEvent:Connect(function(snapshot)
    if not state or state.matchId~=snapshot.matchId then
        selected=nil
        confirm=nil
        untilAt=0
        for _,prompt in pairs(gatePrompts) do prompt.Enabled=false end
    end
    state=snapshot
    if selected then
        local found=false
        for _,order in ipairs(snapshot.orders or {}) do if order.orderId==selected then found=true end end
        if not found then selected=nil end
    end
    if not selected and snapshot.orders and snapshot.orders[1] then selected=snapshot.orders[1].orderId end
    refresh()
end)
net.ActionResult.OnClientEvent:Connect(function(_,ok,msg)
    if not ok or msg=="Served" or msg=="Discarded" then note(msg) end
end)
game:GetService("RunService"):BindToRenderStep("ToastRushHands",Enum.RenderPriority.Camera.Value+1,function()
    if gameView.Visible then view.animate(now()) end
end)
local elapsed,resync=0,0
game:GetService("RunService").Heartbeat:Connect(function(dt)
    elapsed+=dt
    resync+=dt
    if resync>10 or (not state and resync>2) then resync=0;action("Sync","") end
    if elapsed>=.08 then elapsed=0;refresh() end
end)
action("Sync","")
print("[TOAST] Client connected")
