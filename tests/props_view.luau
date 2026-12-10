test("sandbox layout adapter follows moved slot/route; held/parked models do not depend on legacy room names",function()
    local h=harness()
    local key="RENAMED~2/Slot09";local serving="pickup~2/Slot01"
    local function marker(x) return {CFrame=h.frame(x,2,4),Position=h.frame(x,2,4),Size=h.frame(2,.1,2)} end
    local p=marker(33);local a,b,c=marker(3),marker(7),marker(12)
    for _,obj in ipairs({a,b,c}) do obj.CFrame.Rotation=h.frame() end
    local adapter={parts={[key]=p},desc={[key]={kind="rest"}},frame=function() return p.CFrame end,
        route=function() return a,b,c,serving end,lookup=function(hit) return hit:GetAttribute("KitchenKey") end}
    local view=h.module(loadKitchenView)({},D.Catalog.new(),D.CookingRules,D.Config,D.Interaction,h.F,h.module(loadCustomerView),
        h.players,"1",tostring,h.module(loadWorkMotion),error,adapter)
    local food={itemId="same",definitionId="Bread",kind="ingredient",heat={0,0},side=1}
    local customer={customerId="guest",orderId="ticket",slot=1,arrived=0,number=1}
    local s={phase="Playing",matchId="props",round={difficulty="easy"},objects={[key]=food},gestures={},coated={},servedAt={},orders={customer}}
    view.refresh(s,3,nil);view.animate(3)
    local display=h.find("same");assert(display.at.X==33 and view.lookup(h.find("Crust",display))==key)
    assert(view.lookup(h.find("Head",h.find("guest")))==serving and h.find("guest").at.X==12)
    p.CFrame=h.frame(72,3,6);c.Position=h.frame(19,2,4);view.refresh(s,4,nil);view.animate(4)
    assert(display.at.X==72 and h.find("guest").at.X==19)
    s.objects={[ "hand:1" ]=food};food.heldBy="1";view.refresh(s,5,nil);view.animate(5)
    assert(display.dead and h.find("same").at.Z<0)
    s.objects={};view.refresh(s,6,nil);view.animate(6);assert(not h.find("same"))
end)
print("PASS sandbox layout client projection (API doubles, NOT Studio)")
test("sandbox client entry mounts, renders an authoritative hand and sends V/Q through the same input path",function()
    local h=harness()
    local function sig() return {Connect=function(self,fn) self.fire=fn end} end
    local function obj(t) t.WaitForChild=function(self,k) return assert(self[k],k) end;return t end
    local heartbeat=sig();local draws={};local run={IsStudio=function() return true end,Heartbeat=heartbeat,
        BindToRenderStep=function(_,_,i,fn) draws[i]=fn end}
    local p=obj(h.players.LocalPlayer);p.UserId=1;p.LocaleId="ko";p.PlayerGui={GetGuiObjectsAtPosition=function() return {} end}
    local state,result=sig(),sig();local sent
    local net=obj({StateSnapshot={OnClientEvent=state},ActionResult={OnClientEvent=result},
        ActionRequest={FireServer=function(_,r) sent=r end}})
    local widgets={};local W={paper=1,orange=2,ink=3}
    function W.make(parent,cls,props) props.Parent=parent;table.insert(widgets,props);return props end
    function W.panel(parent) return W.make(parent,"Frame",{AbsoluteSize={X=900,Y=600}}) end
    function W.text(parent,t,_,cb) return W.make(parent,"Label",{Text=t,press=cb}) end
    function W.rect() end
    local adapter={parts={},desc={},update=function() end,lookup=function() end,route=function() end}
    local core=obj({Widgets=W,FoodModels=h.F,InputController=inputFactory,CameraController=h.module(loadCameraController),
        KitchenView=h.module(loadKitchenView),CustomerView=h.module(loadCustomerView),WorkMotion=h.module(loadWorkMotion),
        WorldInput=h.module(loadWorldInput),RecipeBook=function() return {update=function() end} end})
    local rs=obj({ToastRules=obj(table.clone(D)),PropContract=D.Interaction,ToastSandboxNet=net})
    h.ws.GetServerTimeNow=function() return 3 end;h.ws.Raycast=function() return nil end
    local services={RunService=run,Players=h.players,CollectionService={},UserInputService=h.input,ReplicatedStorage=rs}
    sandboxClient({GetService=function(_,n) return services[n] end},h.ws,{Parent=obj({Core=core,PropIndex=function() return adapter end})},
        {ScreenInsets={},RenderPriority={Camera={Value=100}}},{fromScale=h.frame,fromOffset=h.frame,new=h.frame},function(x) return x end,error)
    local s={matchId="workshop",phase="Playing",objects={["hand:1"]={itemId="real",heldBy="1",definitionId="Ham",kind="ingredient",heat={0,0},side=1}},
        versions={},orders={},round={difficulty="easy"},gestures={},coated={},stats={served=0,points=0}}
    state.fire(s);draws[101]();draws[102]();assert(h.find("real").Parent)
    local function hud() for _,w in ipairs(widgets) do if w.Text=="햄 · 생" then return w end end end
    assert(hud().Visible);h.input.InputBegan.fire({KeyCode=8},false);assert(p.CameraMinZoomDistance==6)
    h.input.InputBegan.fire({KeyCode=2},false);assert(sent.action=="DropHeld" and sent.target=="SelfHand" and sent.match=="workshop")
    s.objects={};state.fire(s);draws[101]();assert(not hud().Visible and not h.find("real"))
end)
print("PASS sandbox client boot/input/snapshot projection (API doubles, NOT Studio)")
