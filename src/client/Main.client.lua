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
local camera=require(child(script.Parent,"CameraController"))(player,world)
local draw=require(child(script.Parent,"KitchenView"))(world,catalog,cooking,config)
local send=require(child(script.Parent,"InputController"))(net,actor)
local gui=W.make(child(player,"PlayerGui"),"ScreenGui",{Name="ToastRush",ResetOnSpawn=false,
    ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets,DisplayOrder=15,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local root=W.panel(gui)
root.BackgroundTransparency=1
root.Size=UDim2.fromScale(1,1)
local rect,text=W.rect,W.text
local state,selected,feedback,untilAt=nil,nil,"",0
local mode="Flip"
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
local status=text(gameView,"",nil,nil,19)
local orderView=require(child(script.Parent,"OrderView"))(W,gameView,t,function(id) selected=id end)
local dock=W.panel(gameView)
local hint=text(dock,"",nil,nil,14)
local hand=text(dock,"",nil,nil,15)
local supplies,slots={},{}
local function held() return state.objects["hand:"..actor] end
for i,id in ipairs({"Bread","CornEgg","Ham","Cheddar","SweetSauce"}) do
    local target=(id=="SweetSauce" and "SauceBin_" or "IngredientBin_")..id
    supplies[i]=text(dock,t(id),Color3.fromRGB(unpack(catalog.ingredient(id).rgb)),function() action("Take",target) end)
end
local function grillTap(key)
    if state.objects[key] then action(mode,key)
    elseif held() then action("Place",key)
    else note("NeedIngredient") end
end
for g,grill in ipairs({"GrillA","GrillB"}) do
    for i=1,6 do
        local key=grill..string.format("/Slot%02d",i)
        local btn=text(dock,"",W.steel,function() grillTap(key) end,14)
        local bars={}
        for side=1,2 do
            local track=W.panel(btn)
            track.Position=UDim2.new(0,3,1,-13+(side-1)*6)
            track.Size=UDim2.new(1,-6,0,5)
            bars[side]=W.panel(track,W.green)
        end
        local label=text(btn,"",W.steel,nil,14)
        label.BackgroundTransparency=1
        label.Size=UDim2.new(1,0,1,-14)
        slots[key]={btn=btn,label=label,bars=bars,id=(g==1 and "A" or "B")..i,col=(g-1)*3+(i-1)%3,row=math.floor((i-1)/3)}
    end
end
local function control(label,fn,color)
    local button=text(dock,label,color or W.paper,fn,14)
    return button
end
local flip=control("",function() mode=if mode=="Flip" then "Pick" else "Flip" end)
local prep={}
local clear=false
for i,key in ipairs({"PrepA","PrepB"}) do
    prep[i]=control("",function()
        if clear then clear=false;action("Clear",key)
        else action(if held() then "Stack" else "Pick",key) end
    end)
end
local wrap=control("",function() action(if held() then "Wrap" else "Pick","WrapStation") end)
local trash=control("",function()
    if held() then action("Discard","Trash") else clear=not clear end
end,W.red)
local submit=control(t("Serve"),function()
    if selected then action("Serve","ServeStation",selected) else note("Select") end
end,W.orange)
local function itemName(item)
    if not item then return "—" end
    return t(item.state or item.definitionId)
end
local function tip(heldItem,ready,heating,level,time)
    if time<untilAt then return feedback end
    if clear then return t("Reset").."  ·  A / B" end
    if heldItem then
        if heldItem.state then return t(heldItem.state=="Wrapped" and "OrderTip" or "WrapTip") end
        local def=catalog.ingredient(heldItem.definitionId)
        local stateName=cooking.evaluate(heldItem,time,def,level)
        if stateName=="Burnt" then return t("Burnt").." → "..t("Discard") end
        return t(stateName=="Ready" and "ReadyTip" or "GrillTip")
    end
    if ready then return t(mode=="Flip" and "PickTip" or "Again") end
    if heating then return t(mode=="Pick" and "Help" or "TurnTip") end
    return t("Help")
end
local function kitchen(s,w,h,time)
    local l=layout(w,h)
    local width,row=l.width,l.row
    local round=s.round
    local level=config.levels[round.difficulty]
    local stats=s.stats
    local left=math.max(0,math.ceil(round.finish-time))
    status.Text=string.format("%s  ·  %d:%02d   |   %d %s   |   %s %d/%d",t(round.difficulty),math.floor(left/60),left%60,stats.points,t("Team"),t("Target"),stats.served,round.target)
    if l.side then
        rect(status,2,0,l.rail-5,44)
        orderView(s,time,selected,3,48,l.rail-4,h-50,true)
    else
        rect(status,4,0,w-8,30)
        orderView(s,time,selected,5,32,w-10,49,false)
    end
    rect(dock,l.x,l.y,width,l.height)
    local cell=width/6
    local function cellAt(b,col,y)
        rect(b,col*cell+2,y+2,cell-4,row-4)
    end
    rect(hand,4,0,width-8,20)
    local heldItem=held()
    local summary={}
    for i,key in ipairs({"PrepA","PrepB"}) do
        local stack=s.objects[key]
        local layers={}
        if stack then for _,layer in ipairs(stack.layers) do table.insert(layers,t(layer)) end end
        local letter=i==1 and "A" or "B"
        if stack then table.insert(summary,letter..": "..table.concat(layers,"·")) end
        prep[i].Text=(if clear then t("Clear") else t("Prep")).." "..letter.."\n"..(stack and (stack.state=="Closed" and t("Pick") or tostring(#layers)) or "+")
        prep[i].BackgroundColor3=if clear then W.red elseif stack and stack.state=="Closed" then W.green else W.paper
        cellAt(prep[i],i,20+3*row)
    end
    hand.Text=t("Held")..": "..itemName(heldItem).."   "..(#summary>0 and table.concat(summary,"   ") or t("Recipe"))
    for i,b in ipairs(supplies) do cellAt(b,i-1,20) end
    cellAt(flip,5,20)
    flip.Text=t("Mode").."\n"..t(mode)
    flip.BackgroundColor3=mode=="Flip" and W.orange or W.green
    local ready,heating=false,false
    for key,slot in pairs(slots) do
        cellAt(slot.btn,slot.col,20+row*(1+slot.row))
        local item=s.objects[key]
        slot.label.Visible=item~=nil
        slot.btn.Text=item and "" or slot.id.." +"
        slot.btn.BackgroundColor3=if slot.col<3 then W.steel else W.paper
        for _,bar in ipairs(slot.bars) do bar.Parent.Visible=item~=nil end
        if item then
            local stage,a,b=cooking.evaluate(item,time,catalog.ingredient(item.definitionId),level)
            ready=ready or stage=="Ready" or stage=="Burnt"
            heating=true
            slot.label.Text=t(item.definitionId).." "..item.side.."\n"..t(stage)
            if stage=="Burnt" then slot.btn.BackgroundColor3=W.red
            elseif stage=="Ready" then slot.btn.BackgroundColor3=W.green end
            for side,value in ipairs({a,b}) do
                local bar=slot.bars[side]
                bar.Size=UDim2.fromScale(math.clamp(value/level.high,0,1),1)
                bar.BackgroundColor3=if value>level.high then W.red elseif value>=level.low then W.green else W.orange
            end
        end
    end
    wrap.Text=if s.objects.WrapStation then t("Wrap").."\n"..t("Pick") else t("Wrap")
    wrap.BackgroundColor3=if s.objects.WrapStation then W.green else W.paper
    trash.Text=if heldItem then t("Discard") elseif clear then t("Cancel") else t("Reset")
    cellAt(trash,0,20+3*row)
    cellAt(wrap,3,20+3*row)
    rect(submit,4*cell+2,22+3*row,2*cell-4,row-4)
    local number=nil
    for _,order in ipairs(s.orders) do if order.orderId==selected then number=order.number end end
    submit.Text=if number then t("Serve").."  #"..number else t("Select")
    rect(hint,3,20+4*row,width-6,20)
    hint.Text=tip(heldItem,ready,heating,level,time)
end

local results=W.panel(root)
results.Visible=false
local resultTitle=text(results,t("Summary"),nil,nil,24)
local resultBody=text(results,"",W.paper,nil,18)
local back=text(results,t("Return"),W.orange,function() action("Return","") end)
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
    camera(not inLobby and state.round.difficulty or nil,layout(w,h),h)
    draw(state,time,selected)
    if inLobby then lobbyView(state,w,h,time)
    elseif gameView.Visible then kitchen(state,w,h,time)
    else resultView(state,w,h,time) end
end
net.StateSnapshot.OnClientEvent:Connect(function(snapshot)
    if not state or state.matchId~=snapshot.matchId then
        selected=nil
        clear=false
        mode="Flip"
        untilAt=0
        for _,prompt in pairs(gatePrompts) do prompt.Enabled=false end
    end
    state=snapshot
    if selected then
        local found=false
        for _,order in ipairs(snapshot.orders or {}) do if order.orderId==selected then found=true end end
        if not found then selected=nil end
    end
    refresh()
end)
net.ActionResult.OnClientEvent:Connect(function(_,ok,msg)
    if not ok or msg=="Served" or msg=="Discarded" then note(msg) end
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
