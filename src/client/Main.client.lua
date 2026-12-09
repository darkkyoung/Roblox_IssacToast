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
    require(child(script.Parent,"FoodModels")),require(child(script.Parent,"CustomerView")),players,actor,t,require(child(script.Parent,"WorkMotion")))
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
local input=game:GetService("UserInputService")
local touch=input.TouchEnabled
local reading,ignoreUntil=false,0
local confirm,book,controls
local function setBook(open)
    if not state or state.phase~="Playing" or reading==open then return end
    reading=open
    confirm=nil
    -- A close tap can arrive as TouchTap after Activated. Swallow that gesture.
    ignoreUntil=now()+.18
    local w,h=root.AbsoluteSize.X,root.AbsoluteSize.Y
    book.update(open,layout(w,h),w,h)
    camera(true,open)
    aimGui.Enabled=touch and not open
    controls.update(true)
end
local function toggleBook() setBook(not reading) end
book=require(child(script.Parent,"RecipeBook"))(W,gameView,t,catalog,require(child(shared,"RecipeGuide")),touch,toggleBook)
local orderView=require(child(script.Parent,"OrderView"))(W,gameView,t,function(id)
    if not id then return end
    selected=id
    if reading then setBook(false) end
    ignoreUntil=now()+.18
end)
local function held() return state.objects["hand:"..actor] end
local function context(key,ticket)
    if not state or state.phase~="Playing" then return end
    local d=targets[key]
    local item,carry=state.objects[key],held()
    local level=config.levels[state.round.difficulty]
    local def=carry and catalog.ingredient(carry.definitionId)
    local stage=def and cooking.evaluate(carry,now(),def,level)
    local orderId,number
    if d.kind=="serve" then
        for _,o in ipairs(state.orders) do
            if o.orderId==(ticket or selected) and now()<o.deadline then
                orderId=o.orderId
                number=o.number
            end
        end
    end
    local targetDef=item and catalog.ingredient(item.definitionId)
    local targetStage=targetDef and cooking.evaluate(item,now(),targetDef,level)
    local set=item and item.moldId and cooking.heat(item,now())>=targetDef.seconds*targetDef.setAt
    local move,operate=I.intent(d.kind,carry,item,def,stage,orderId,{supply=d.ingredient,ready=targetStage=="Ready",
        set=set,edge=catalog.assembly.edge,coated=state.coated and state.coated[key]})
    local title,reason="",nil
    if d.ingredient then title=t(d.ingredient)
    elseif number then title="#"..number
    elseif targetDef and targetDef.seconds and d.kind=="grill" then
        title=t(item.definitionId).." · "..t(cooking.evaluate(item,now(),catalog.ingredient(item.definitionId),level))
    elseif item and item.layers and item.state=="Open" then
        local layers={}
        for _,id in ipairs(item.layers) do table.insert(layers,t(id)) end
        title=table.concat(layers," · ")
    elseif item then title=t(item.state or item.definitionId) end
    if not move and not operate then
        if d.kind=="serve" then reason=if orderId then "NeedWrap" else "Select"
        elseif d.kind=="grill" and item and item.moldId then reason=if set then "NeedUnmold" else "WaitSet"
        elseif d.kind=="grill" and not item and carry and def and def.process=="coat" and not carry.buttered then reason="NeedGrease"
        elseif d.kind=="grill" and carry and def and def.dose then reason="NeedMold"
        elseif d.kind=="grill" then reason=if carry then "NoGrill" else "NeedIngredient"
        elseif d.kind=="prep" and carry and def and stage~="Ready" then reason="NotReady"
        elseif d.kind=="prep" and not item then reason="HintOpen"
        elseif d.kind=="wrap" and not item then reason="NeedClosed"
        elseif d.kind=="bin" and carry then reason="HandsFull"
        elseif carry and item then reason="Busy" end
    end
    return {key=key,title=title,move=move,operate=operate,reason=reason,order=orderId}
end
local function perform(info,functionKey)
    if not info.near then note("TooFar");return end
    local op=if functionKey then info.operate else info.move
    if not op then
        if info.reason then note(info.reason) end
        return
    end
    if op=="Clear" then
        local version=I.version(state.objects,state.versions,actor,info.key)
        if not confirm or confirm.key~=info.key or version~=confirm.version or now()>confirm.expires then
            confirm={key=info.key,version=version,expires=now()+2}
            note("Confirm")
            return
        end
    end
    confirm=nil
    action(op,info.key,info.order)
end
local function blocked(point)
    if reading or now()<ignoreUntil then return true end
    if point then
        for _,obj in ipairs(player.PlayerGui:GetGuiObjectsAtPosition(point.X,point.Y)) do
            if obj:IsA("GuiButton") or obj:IsA("ScrollingFrame") then return true end
        end
    end
    return false
end
controls=require(child(script.Parent,"WorldInput"))(view,players,I,context,perform,{
    blocked=blocked})
local aux=text(gameView,"",W.orange,function() controls.use(true) end)
local function kitchen(s,w,h,time,info)
    local l=layout(w,h)
    local left=math.max(0,math.ceil(s.round.finish-time))
    local stats=s.stats
    status.Text=string.format("%d:%02d  ·  %d %s  ·  %s %d/%d",math.floor(left/60),left%60,
        stats.points,t("Team"),t("Target"),stats.served,s.round.target)
    rect(status,4,1,l.stats,l.short and 44 or 26)
    orderView(s,time,info and info.order or selected,l)
    book.update(reading,l,w,h,not info)
    hand.Visible=not reading and held()~=nil
    aux.Visible=false
    hint.Visible=false
    if reading then return end
    local item=held()
    if item then
        local stage=""
        if item.heat and catalog.ingredient(item.definitionId).seconds then
            local value=cooking.evaluate(item,time,catalog.ingredient(item.definitionId),config.levels[s.round.difficulty])
            stage=" · "..t(value)
        end
        hand.Text=t("Held")..": "..t(item.state or item.definitionId)..stage
        local span=math.min(258,w*(touch and .49 or .83))
        rect(hand,(w-span)/2,h-29,span,25)
    end
    if touch and info and info.near and info.operate then
        aux.Visible=true
        aux.Text=t(info.operate)
        rect(aux,w/2-57,h-78,114,45)
    end
    local msg=""
    local muted=false
    if time<untilAt then msg=feedback
    elseif info then
        local actions={}
        if not info.near then muted=true;msg=t("TooFar")
        elseif info.reason then muted=true;msg=t(info.reason)
        else
            if info.move then table.insert(actions,"["..t(touch and "Tap" or "Left").."] "..t(info.move)) end
            if info.operate then table.insert(actions,"["..(touch and t("RecoverKey") or "E").."] "..t(info.operate)) end
            if #actions>0 then
                msg=(info.title~="" and info.title.."  ·  " or "")..table.concat(actions,"  /  ")
            end
        end
    end
    hint.Visible=msg~=""
    hint.TextColor3=muted and W.steel or W.paper
    hint.Text=msg
    local width=math.min(l.hintW,math.max(126,26+#msg*7))
    local y=math.min(l.hintY,h-108)
    rect(hint,(w-width)/2,y,width,24)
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
    if not gameView.Visible then
        reading=false
        book.update(false,layout(w,h),w,h)
    end
    camera(gameView.Visible,reading)
    aimGui.Enabled=touch and gameView.Visible and not reading
    view.refresh(state,time,selected)
    local info=controls.update(gameView.Visible)
    if inLobby then lobbyView(state,w,h,time)
    elseif gameView.Visible then kitchen(state,w,h,time,info)
    else resultView(state,w,h,time) end
end
net.StateSnapshot.OnClientEvent:Connect(function(snapshot)
    if not state or state.matchId~=snapshot.matchId then
        selected=nil
        reading=false
        ignoreUntil=0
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
