-- Loaded after the real client/server entry functions by verify.py.
local C=require("../shared/CounterConfig")
local catalog=require("../../src/shared/Catalog")
local rules=require("../../src/shared/CookingRules")
local counter=require("../server/Counter")
local bus=require("../../src/server/DomainEvents")
local function signal()
    local list={}
    return {Connect=function(_,f) table.insert(list,f) end,fire=function(...) for _,f in ipairs(list) do f(...) end end}
end
local function vec(x,y,z)
    local t={X=x or 0,Y=y or 0,Z=z or 0}
    t.Magnitude=math.sqrt(t.X^2+t.Y^2+t.Z^2)
    return setmetatable(t,{
        __sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end,
        __add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end,
        __mul=function(a,b) return vec(a.X*b,a.Y*b,a.Z*b) end,
        __div=function(a,b) return vec(a.X/b,a.Y/b,a.Z/b) end})
end
local vector={new=vec}
local function frame(a,b,c)
    local pos=if type(a)=="table" then a else vec(a,b,c)
    local f={Position=pos,UpVector=vec(0,1,0)}
    f.Rotation=f
    f.PointToObjectSpace=function(_,p) return p-pos end
    f.PointToWorldSpace=function(_,p) return p+pos end
    return setmetatable(f,{__mul=function(l,r) return frame(l.Position+r.Position) end})
end
local cf={new=frame,lookAt=frame}
local function obj(t)
    t.WaitForChild=function(self,k) return assert(self[k],k) end
    t.FindFirstChild=function(self,k) return self[k] end
    return t
end
local function copy(t)
    if type(t)~="table" then return t end
    local o={};for k,v in pairs(t) do o[k]=copy(v) end;return o
end
local now,aimKey=100,nil
local function player(id)
    local root={Position=vec(0,4,4)}
    local hum={Health=100,MoveDirection=vec(0,0,0)}
    local char=obj({HumanoidRootPart=root,RightHand=root})
    char.FindFirstChildOfClass=function() return hum end;char.GetPivot=function() return frame(root.Position) end
    return obj({UserId=id,Character=char,CharacterRemoving=signal(),CameraMode=1,CameraMinZoomDistance=1,PlayerGui={}})
end
local p1,p2,p3,p4,p5=player(12),player(15),player(-1),player(-2),player(20)
local players={LocalPlayer=p1,PlayerAdded=signal(),PlayerRemoving=signal()}
function players:GetPlayers() return {p1,p2,p3,p4,p5} end
function players:GetPlayerByUserId(id) for _,p in ipairs(self:GetPlayers()) do if p.UserId==id then return p end end end
local g=obj({})
local parts={}
local function part(n)
    local p={Name=n,Position=vec(0,3,0),Size=vec(2,.3,2),CFrame=frame(0,3,0),IsA=function(_,s) return s=="BasePart" end}
    parts[n]=p;return p
end
g.ViewAnchor=part("ViewAnchor")
for _,k in ipairs(C.ingredients) do part("Raw_"..k);part("Bin_"..k) end
for k in pairs(C.tip) do part(k) end
for i=1,8 do part("Hot_"..i) end
part("Rack_1");part("Rack_2")
local props=obj({Griddle=g,DescendantAdded=signal(),GetDescendants=function()
    local a={};for _,p in pairs(parts) do table.insert(a,p) end;return a
end})
local cam={ViewportSize=vec(1200,800),CFrame=frame(0,12,10),FieldOfView=70,
    ViewportPointToRay=function() return {Origin=vec(0,12,10),Direction=vec(0,-1,0)} end}
local ws=obj({FunctionalProps=props,CurrentCamera=cam,GetServerTimeNow=function() return now end,
    Raycast=function() local p=parts[aimKey];return p and {Instance=p,Position=p.Position} end})
local shared=obj({CounterConfig=C,CookingRules=rules,Catalog=catalog})
local store=obj({CounterShared=shared})
local sent,snapshots,hints={}, {},{}
local net={OnServerEvent=signal(),OnClientEvent=signal()}
function net:FireClient(pl,k,v) if k=="hint" then hints[pl]=v end;if pl==p1 then self.OnClientEvent.fire(k,copy(v)) end end
function net:FireAllClients(k,v) table.insert(snapshots,copy(v));self.OnClientEvent.fire(k,copy(v)) end
function net:FireServer(op,k,t) table.insert(sent,{op,k,t});self.OnServerEvent.fire(p1,op,k,t) end
local inst={new=function(kind) if kind=="RemoteEvent" then return net end;return {} end}
local ui={TouchEnabled=true,InputBegan=signal(),InputEnded=signal(),InputChanged=signal(),WindowFocusReleased=signal(),
    GetMouseLocation=function() return vec(560,420) end,GetLastInputType=function() return "mouse" end}
local run={BindToRenderStep=function(self,_,_,f) self.render=f end}
local svc={ReplicatedStorage=store,Players=players,UserInputService=ui,RunService=run}
local game={GetService=function(_,k) return svc[k] end}
local task={spawn=function() end,defer=function(f) f() end}
local identity=function(x) return x end
serverMain(game,ws,{Parent={DomainEvents=bus,Counter=counter}},identity,inst,vector,task,error)
assert(net.Parent==store and parts.Hot_4.CanQuery and not parts.Hot_5.CanQuery)
store.CounterActions=net
local panel={gui={},book={Activated=signal()},recipe={Visible=false},order={},help={},note={},cross={},
    label=function() return {Parent={}} end,hint=function() end,untilTime=0}
panel.buttons={}
for _,key in ipairs({"action","exit","discard","view"}) do panel.buttons[key]={Activated=signal()} end
local view={drawn={},draw=function(self,k) self.drawn[k]=true end,prune=function() end}
local clientModules={FoodView={new=function() return view end},Panel={new=function() return panel end}}
local enum={RaycastFilterType={Include=1},HighlightDepthMode={Occluded=1},CameraMode={Classic=1,LockFirstPerson=2},
    CameraType={Custom=1,Scriptable=2},MouseBehavior={Default=1},RenderPriority={Camera={Value=100}},
    KeyCode={W="w",A="a",S="s",D="d",Up="up",Down="down",Left="left",Right="right",E="e",V="v",Q="q"},
    UserInputType={MouseButton1="click",Touch="touch"}}
clientMain(game,ws,{Parent=clientModules},identity,inst,enum,vector,vector,cf,{fromRGB=function() return 1 end},{new=function() return {} end},task)
local function focused(k) aimKey=k;run.render() end
local function key(k) ui.InputBegan.fire({KeyCode=k},false) end
local function press() ui.InputBegan.fire({UserInputType="click"},false) end
local function release() ui.InputEnded.fire({UserInputType="click"}) end
local function latest() return snapshots[#snapshots] end
focused("Focus");assert(sent[#sent][1]=="sync");assert(cam.CameraType~=2)
key("e");assert(sent[#sent][1]=="enter" and cam.CameraType==2 and latest().modes["12"])
focused("Bin_Ham");press();run.render();assert(latest().hands["12"].item.kind=="Ham" and view.drawn["hand/12"])
focused("Hot_1");release();assert(latest().places.Hot_1.kind=="Ham");now+=3
key("e");assert(latest().places.Hot_1.side==2 and sent[#sent][1]=="flip")
press();focused("Hot_2");release();assert(latest().places.Hot_2.heat[1]==3)
focused("Hot_2");press();key("w");assert(not latest().modes["12"] and latest().places.Hot_2 and cam.CameraType==1)
key("v");assert(p1.CameraMode==2);key("v");assert(p1.CameraMode==1)
focused("Bin_Bread");press();key("q");release();assert(not latest().hands["12"])
print("PASS real client + server entry with API doubles: sync, proximity alone, E camera, hold/render/release, flip, cooked move, exit, V, Q")
p2.Character.HumanoidRootPart.Position=vec(90,4,4)
net.OnServerEvent.fire(p2,"enter","Focus",0);assert(not latest().modes["15"])
net.OnServerEvent.fire(p5,"take","Bin_Ham",1);assert(hints[p5] and not latest().hands["20"])
players.PlayerRemoving.fire(p2)
net.OnServerEvent.fire(p5,"take","Bin_Cheddar",2);assert(latest().hands["20"])
p5.CharacterRemoving.fire();assert(not latest().hands["20"] and latest().bins.Cheddar==1)
print("PASS real transport with API doubles: distance, four active seats, waitlist promotion, respawn rollback")

focused("Focus");panel.buttons.action.Activated.fire();assert(latest().modes["12"])
local finger={UserInputType="touch",Position=vec(520,360)}
focused("Bin_Bread");ui.InputBegan.fire(finger,false)
finger.Position=vec(540,380);ui.InputChanged.fire(finger);run.render()
assert(latest().hands["12"].item.kind=="Bread");focused("Hot_3");ui.InputEnded.fire(finger)
assert(latest().places.Hot_3.kind=="Bread")
ui.InputBegan.fire(finger,false);ui.InputEnded.fire(finger);panel.buttons.action.Activated.fire()
assert(latest().places.Hot_3.side==2);panel.buttons.exit.Activated.fire();assert(not latest().modes["12"])
print("PASS real touch routing with API doubles: drag from basket, lift onto grill, tap target, flip button, exit")
