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
local names=text(lobby,"")
local start=text(lobby,t("Start"),W.orange,function() action("Start",state.room) end)
local leave=text(lobby,t("Leave"),W.paper,function() action("Leave",state.room) end)
local replay=text(lobby,t("Replay"),W.paper,function() action(if state.profile=="SaveFailed" then "RetrySave" else "ReplayTutorial","") end)
local toggleView
local streetCamera=text(lobby,"V · "..t("View"),W.paper,function() if toggleView then toggleView() end end)
local street=require(child(script.Parent,"StreetView"))(W,child(world,"Lobby"),require(child(shared,"Stores")),t,function(id)
    if state and state.phase=="Lobby" and not state.room then action("Join",id) end
end)
local function lobbyView(s,w,h,time)
    local width=math.min(470,w-12)
    local height=if s.room then 154 else 83
    rect(lobby,(w-width)/2,if s.room then (h-height)*.53 else 3,width,height)
    rect(title,6,3,width-12,32)
    street(s)
    replay.Text=t(if s.profile=="SaveFailed" then "RetrySave" else "Replay")
    replay.Visible=not s.room
    streetCamera.Visible=not s.room
    rect(replay,6,36,width*.57-8,44);rect(streetCamera,width*.57,36,width*.43-6,44)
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
        title.Text=t(lane.difficulty).."   "..lane.count.."/"..lane.capacity.."   ·   "..t("ham_cheese")
        names.Text=table.concat(list,"   /   ")
        rect(names,8,41,width-16,44)
        local can=s.players[1]==actor and lane.phase=="Waiting"
        start.Text=if lane.depart then t("Countdown").." "..math.max(0,math.ceil(lane.depart-time)).."s" elseif can then t("Start") else t("Wait")
        start.Active=can
        start.Interactable=can
        start.BackgroundColor3=can and W.orange or W.steel
        rect(start,8,94,width*.65-12,52)
        rect(leave,width*.65,94,width*.35-8,52)
    elseif s.profile=="SaveFailed" or s.profile=="LoadFailed" or s.profile=="Saving" then
        title.Text=t(s.profile)
    else
        title.Text=if time<untilAt then feedback else t("StreetHint")
    end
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
local lessonOrigin,walked,switched=nil,false,false
local confirm,book,controls
local function setBook(open)
    if not state or state.phase~="Playing" or reading==open then return end
    reading=open
    action(if open then "BookOpen" else "BookClose","")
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
            if o.orderId==(ticket or selected) and (state.round.practice or now()<o.deadline) then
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
        elseif d.kind=="bin" and carry then reason="UseTray"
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
    blocked=blocked,command=function(id)
        if id=="Camera" then toggleView()
        elseif id=="Drop" and state and state.phase=="Playing" and held() then action("DropHeld","SelfHand") end
    end,lobby=function() return state and state.phase=="Lobby" end})
toggleView=function()
    if state and not reading then
        camera(state.phase=="Playing",false,true)
        if state.round and state.round.practice then switched=true end
    end
end
local changeCamera=text(gameView,"V · "..t("View"),W.paper,toggleView)
local drop=text(gameView,"Q · "..t("Drop"),W.paper,function()
    if not blocked() and held() then action("DropHeld","SelfHand") end
end)
local coach=text(gameView,"",W.green,nil,14)
local guide=require(child(shared,"PracticeGuide"))
local icons={Bread="🍞",Ham="🥩",CornEgg="🍳",Batter="🥛",Cheddar="🧀",SweetSauce="●",Greaser="🧈",EggMold="□",sandwich="🥪"}

local aux=text(gameView,"",W.orange,function() controls.use(true) end)
local function kitchen(s,w,h,time,info)
    local l=layout(w,h)
    local left=math.max(0,math.ceil(s.round.finish-time))
    local stats=s.stats
    status.Text=string.format("%d:%02d  ·  %d %s  ·  %s %d/%d",math.floor(left/60),left%60,
        stats.points,t("Team"),t("Target"),stats.served,s.round.target)
    rect(status,4,1,l.stats,l.short and 44 or 26)
    if s.round.practice then status.Text=t("ClassTitle") end
    orderView(s,time,info and info.order or selected,l)
    book.update(reading,l,w,h,not info)
    changeCamera.Visible=touch and not reading
    drop.Visible=touch and not reading and held()~=nil
    local toolsY=if l.short then 51 else 80
    rect(changeCamera,w-51,toolsY,47,44);rect(drop,if l.short then w-101 else w-51,if l.short then toolsY else toolsY+46,47,44)
    coach.Visible=s.round.practice and not reading
    if coach.Visible then
        local step,key=guide(s,actor,time,catalog,cooking,config.levels[s.round.difficulty])
        local what=targets[key]
        coach.Text=t(step)..(what and what.ingredient and (" · "..t(what.ingredient)) or "")
        if not next(s.gestures) then
            local char=player.Character;local hrp=char and char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local p=hrp.Position;lessonOrigin=lessonOrigin or p
                walked=walked or ((p.X-lessonOrigin.X)^2+(p.Z-lessonOrigin.Z)^2>=1.5^2)
            end
            if not walked or not switched then coach.Text=t("GuideStart") end
        end
        if s.profile=="LoadFailed" then coach.Text=t("LoadFailed").." · "..coach.Text end
        local cw=math.min(w-(touch and (l.short and 111 or 65) or 16),450)
        rect(coach,5,toolsY,cw,44)
        view.guide(key)
    elseif view.guide then view.guide(nil) end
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
        local label=if item.layers then t("ham_cheese").." · "..t(item.state) else t(item.definitionId)
        hand.Text=(if item.state=="Wrapped" then "📦" else icons[item.definitionId] or "◆").."  "..label..stage
        local span=math.min(258,w*(touch and .49 or .83))
        rect(hand,(w-span)/2,h-35,span,31)
    end
    if touch and info and info.near and info.operate then
        aux.Visible=true
        aux.Text=t(info.operate)
        rect(aux,w/2-57,h-83,114,45)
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
    if view.aim then view.aim(info and info.part) end
    if inLobby then lobbyView(state,w,h,time)
    elseif gameView.Visible then kitchen(state,w,h,time,info)
    else resultView(state,w,h,time) end
end
net.StateSnapshot.OnClientEvent:Connect(function(snapshot)
    if not state or state.matchId~=snapshot.matchId then
        lessonOrigin,walked,switched=nil,false,false
        selected=nil
        reading=false
        ignoreUntil=0
        confirm=nil
        untilAt=0
    end
    if state and state.round and state.round.practice and snapshot.phase=="Lobby" then
        note("LessonDone")
    elseif state and state.profile=="Saving" and snapshot.profile=="Saved" then note("ProfileSaved") end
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
    if not ok or msg=="Served" or msg=="Discarded" or msg=="Returned" then note(msg) end
end)
game:GetService("RunService"):BindToRenderStep("ToastRushHands",Enum.RenderPriority.Camera.Value+1,function()
    if gameView.Visible then view.animate(now()) end
end)
game:GetService("RunService"):BindToRenderStep("ToastRushGestures",Enum.RenderPriority.Camera.Value+2,function()
    if gameView.Visible then view.gestures(now()) end
end)
local elapsed,resync=0,0
game:GetService("RunService").Heartbeat:Connect(function(dt)
    elapsed+=dt
    resync+=dt
    if resync>2 and state and state.phase=="Playing" and state.reading~=nil and state.reading~=reading then
        resync=0;action(if reading then "BookOpen" else "BookClose","")
    elseif resync>10 or (not state and resync>2) then resync=0;action("Sync","") end
    if elapsed>=.08 then elapsed=0;refresh() end
end)
action("Sync","")
print("[TOAST] Client connected")
