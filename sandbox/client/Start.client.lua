if not game:GetService("RunService"):IsStudio() then return end
local rs=game:GetService("ReplicatedStorage");local ps=game:GetService("Players");local player=ps.LocalPlayer
local input=game:GetService("UserInputService");local run=game:GetService("RunService")
local net=rs:WaitForChild("ToastSandboxNet",20);assert(net,"ToastSandboxNet missing; check server Output")
local rules=rs:WaitForChild("ToastRules");local core=script.Parent:WaitForChild("Core")
local function modules(folder,names)
    local out={}
    for n in names:gmatch("%S+") do out[n]=require(folder:WaitForChild(n)) end
    return out
end
local R=modules(rules,"Interaction Strings Catalog CookingRules Config Layout RecipeGuide")
local C=modules(core,"KitchenView FoodModels CustomerView WorkMotion Widgets CameraController InputController RecipeBook WorldInput")
for _,n in ipairs({"StateSnapshot","ActionRequest","ActionResult"}) do net:WaitForChild(n) end
local P=require(rs:WaitForChild("PropContract"));local interaction=R.Interaction
local S=R.Strings;local strings=if player.LocaleId:sub(1,2)=="ko" then S.ko else S.en
local function t(k) return strings[k] or k end
local cat=R.Catalog.new();local cooking=R.CookingRules;local cfg=R.Config
local index=require(script.Parent:WaitForChild("PropIndex"))(game:GetService("CollectionService"),P,cat)
local actor=tostring(player.UserId)
local view=C.KitchenView(workspace,cat,cooking,cfg,interaction,C.FoodModels,C.CustomerView,
    ps,actor,t,C.WorkMotion,warn,index)
local W=C.Widgets;local camera=C.CameraController(player)
local gui=W.make(player:WaitForChild("PlayerGui"),"ScreenGui",{Name="ToastWorkbench",ResetOnSpawn=false,ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets})
local root=W.panel(gui);root.BackgroundTransparency=1;root.Size=UDim2.fromScale(1,1)
local status=W.text(root,"",nil,nil,15);local hint=W.text(root,"",nil,nil,14);local hand=W.text(root,"",W.paper,nil,14)
local touch=input.TouchEnabled;local state,reading,mute,notice,expires=nil,false,0,"",0
local send=C.InputController(net,actor,interaction)
local function now() return workspace:GetServerTimeNow() end
local book
local function toggleBook()
    reading=not reading;mute=now()+.2;camera(true,reading)
    local size=root.AbsoluteSize;book.update(reading,R.Layout(size.X,size.Y),size.X,size.Y)
end
book=C.RecipeBook(W,root,t,cat,R.RecipeGuide,touch,toggleBook)
local function blocked(point)
    if reading or now()<mute or input:GetFocusedTextBox() then return true end
    if point then for _,o in ipairs(player.PlayerGui:GetGuiObjectsAtPosition(point.X,point.Y)) do
        if o:IsA("GuiButton") or o:IsA("ScrollingFrame") then return true end
    end end
    return false
end
local function command(name)
    if not state or blocked() then return end
    if name=="Camera" then camera(true,false,true)
    elseif name=="Drop" and state.objects["hand:"..actor] then send(state,"DropHeld","SelfHand") end
end
local function context(k,ticket)
    if not state then return end
    local d=index.desc[k];if not d then return end
    local held=state.objects["hand:"..actor];local item=state.objects[k]
    local def=held and cat.ingredient(held.definitionId);local td=item and cat.ingredient(item.definitionId)
    local level=cfg.levels.easy;local order=state.orders[1]
    local kind=if d.kind=="handoff" then "serve" else d.kind
    local id=order and (not ticket or ticket==order.orderId) and order.orderId
    local primary,op=interaction.intent(kind,held,item,def,def and cooking.evaluate(held,now(),def,level),id,{
        supply=d.ingredient,coated=state.coated[k],edge=cat.assembly.edge,ready=td and cooking.evaluate(item,now(),td,level)=="Ready",
        set=item and item.moldId and cooking.heat(item,now())>=td.seconds*td.setAt})
    if primary and not d.capabilities[primary] then primary=nil end
    if op and not d.capabilities[op] then op=nil end
    local reason=""
    if not primary and not op then
        if kind=="bin" and held then reason=t("UseTray")
        elseif kind=="grill" and held and def and def.process=="coat" and not item then reason=t("NeedGrease")
        elseif item and item.moldId then reason=t("WaitSet")
        elseif kind=="serve" then reason=t("NeedWrap")
        elseif kind=="wrap" and not item then reason=t("NeedClosed") end
    end
    return {key=k,move=primary,operate=op,order=id,title=d.ingredient and t(d.ingredient) or d.model.Name,reason=reason}
end
local function act(info,secondary)
    if not info.near then notice=t("TooFar");expires=now()+1;return end
    local op=if secondary then info.operate else info.move
    if op then send(state,op,info.key,if op=="Serve" then info.order else nil) end
end
local controls=C.WorldInput(view,ps,P,context,act,{blocked=blocked,command=command})
local v=W.text(root,"V · "..t("View"),W.paper,function() command("Camera") end)
local q=W.text(root,"Q · "..t("Drop"),W.paper,function() command("Drop") end)
local e=W.text(root,"E · "..t("Pick"),W.orange,function() controls.use(true) end)
local reticle=W.panel(root,W.paper);reticle.Size=UDim2.fromOffset(4,4)
local aimGui=W.make(player.PlayerGui,"ScreenGui",{Name="WorkAim",ResetOnSpawn=false,ScreenInsets=Enum.ScreenInsets.None})
reticle.Parent=aimGui;reticle.Position=UDim2.new(.5,-2,.5,-2)
local function update()
    if not state then return end
    index.update();view.refresh(state,now(),nil)
    local size=root.AbsoluteSize;local w,h=size.X,size.Y
    local l=R.Layout(w,h);camera(true,reading)
    local info=controls.update(true);view.aim(info and info.part)
    local held=state.objects["hand:"..actor];local o=state.orders[1]
    status.Text=string.format("#%d  %s   ·   %s %d   ·   ✓ %d",o and o.number or 0,t("ham_cheese"),t("Team"),state.stats.points,state.stats.served)
    W.rect(status,5,3,math.min(w-62,390),38)
    q.Visible=touch and held~=nil and not reading;v.Visible=touch and not reading;e.Visible=touch and info~=nil and info.near and info.operate~=nil and not reading
    W.rect(v,w-53,54,48,44);W.rect(q,w-53,101,48,44);W.rect(e,w*.5-52,h-97,104,44)
    reticle.Visible=touch and not reading;hand.Visible=held~=nil and not reading
    if held then
        local def=cat.ingredient(held.definitionId)
        hand.Text=if held.layers then t("ham_cheese").." · "..t(held.state) else t(held.definitionId)..(if def.seconds then " · "..t(cooking.evaluate(held,now(),def,cfg.levels.easy)) else "")
    end
    W.rect(hand,w*.25,h-36,w*.5,30)
    local msg=if not next(state.gestures) then (if strings==S.ko then "재료통 클릭 → 철판에서 조리 · E 회수 · Q 비우기 · V 시점" else "Click a dispenser to begin · E recover · Q drop · V view") else ""
    if now()<expires then msg=notice elseif info then
        msg=if not info.near then t("TooFar") else info.title.."  "..(if info.move then "["..t(touch and "Tap" or "Left").."] "..t(info.move) else "")..
            (if info.operate then "  [E] "..t(info.operate) else "").."  "..info.reason
    end
    hint.Visible=not reading and msg~="";hint.Text=msg;W.rect(hint,5,math.max(53,h*.59),math.min(w-64,460),30)
    book.update(reading,l,w,h)
end
net.ActionResult.OnClientEvent:Connect(function(ok,msg) if not ok or msg=="Served" then notice=t(msg);expires=now()+1.2 end end)
net.StateSnapshot.OnClientEvent:Connect(function(s) state=s;update() end)
run:BindToRenderStep("ToastPropsFood",Enum.RenderPriority.Camera.Value+1,function() if state then view.animate(now()) end end)
run:BindToRenderStep("ToastPropsGesture",Enum.RenderPriority.Camera.Value+2,function() if state then view.gestures(now()) end end)
local dt=0;run.Heartbeat:Connect(function(step) dt+=step;if dt>=.08 then dt=0;update() end end)
