-- Visuals are made of anchored, non-queryable art. No avatar joints are edited.
local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local bank=RS:WaitForChild("Art")
local G=require(RS:WaitForChild("Game"))
local L=require(RS:WaitForChild("Layout")).setup(G)
local V={}
V.__index=V
local cf,ang,vec=CFrame.new,CFrame.Angles,Vector3.new
local heights={Bread=.215,Egg=.17,Ham=.10,Cheese=.055,Bacon=.095,Sauce=.055,Pickle=.10,Cabbage=.105}
-- Do not yield inside a render callback while the initial asset set streams in.
for _,kind in ipairs(G.ingredients) do
    bank:WaitForChild(kind)
    if G.times[kind] then for i=1,3 do bank:WaitForChild(kind..i) end end
end
for _,name in ipairs({"Parcel","SauceBottle","Glove","Spatula","Guest1","Guest2","Guest3","Guest4"}) do bank:WaitForChild(name) end
for _,k in ipairs(G.ingredients) do
    bank:WaitForChild("Raw"..k);bank:WaitForChild("Tub"..k)
    if k~="Bread" then bank:WaitForChild("Cut"..k) end
end
for _,k in ipairs({"ChillerDoor","PrepKnife","PrepWhisk"}) do bank:WaitForChild(k) end
local function blank()
    local m=Instance.new("Model")
    m.WorldPivot=CFrame.identity
    return m
end
-- Keep the full top piece. Buried slices retain the same outline and thickness.
local garnish={
    Bread={Heel=true,AirPocket=true},
    Egg={Sweetcorn=true,Glint=true,Scallions=true,Scallion=true,White=true},
    Ham={Underside=true,Marbling=true,Crosshatch=true},
    Cheese={Bubble=true,Glint=true},
    Cabbage={Shreds=true}, Pickle={Seed=true}, Bacon={Streak=true},
}
local templates={}
local function template(name)
    local source=templates[name]
    if not source then
        local kind=name:match("^Stock_(%a+)$")
        if kind then
            source=bank:WaitForChild(kind):Clone()
            source.Name=name
            for _,p in ipairs(source:GetChildren()) do
                if garnish[kind][p.Name:match("^%a+")] then p:Destroy() end
            end
        else
            source=bank:WaitForChild(name)
        end
        templates[name]=source
    end
    return source
end
-- Only immutable ingredient leaves are recyclable. Smoke, egg molds, wrappers
-- and customer attachments belong to the disposable parent, never the pool.
local pool={}
local idle=0
local function asset(name,parent,pos)
    local list=pool[name]
    local a
    if list and #list>0 then
        a=table.remove(list)
        idle-=1
    else
        a=template(name):Clone()
        a.WorldPivot=CFrame.identity
    end
    a:PivotTo(pos or CFrame.identity)
    a.Parent=parent
    return a
end
local function release(m)
    if idle<24 then
        for _,a in ipairs(m:GetChildren()) do
            if idle>=24 then break end
            local kind=a.Name:match("^(%a+)%d*$")
            if kind and (garnish[kind] or kind=="Sauce" or kind=="SauceBottle") and a:IsA("Model") then
                local list=pool[a.Name]
                if not list then list={};pool[a.Name]=list end
                if #list<4 then
                    a.Parent=nil
                    table.insert(list,a)
                    idle+=1
                end
            end
        end
    end
    m:Destroy()
end
local function slab(parent,size,color,at)
    local b=Instance.new("Part")
    b.Anchored=true;b.CanCollide=false;b.CanTouch=false;b.CanQuery=false;b.CastShadow=false
    b.Color=Color3.fromRGB(color[1],color[2],color[3])
    b.Material=Enum.Material.SmoothPlastic
    b.Size=size;b.CFrame=at;b.Parent=parent
    return b
end
local function stage(item,now)
    if not G.times[item.kind] then return "" end
    local status,a,b=G.status(item,now)
    if status=="burnt" then return "3" end
    if status=="ready" then return "2" end
    if math.max(a,b)>=G.times[item.kind] then return "1" end
    return ""
end
local function stack(m,layers,qualities)
    local height=0
    for i,kind in ipairs(layers) do
        local q=qualities and qualities[i] or "ready"
        local name=kind..(G.times[kind] and (q=="ready" and "2" or q=="flip" and "1" or q=="burnt" and "3" or "") or "")
        asset(name,m,cf(0,height,0)*ang(0,i%2==0 and .079 or -.045,0))
        height+=heights[kind]
    end
    return height
end
local function food(m,item,now)
    if G.Supply.hand(item) then
        asset((item.kind=="RawBundle" and "Raw" or "Tub")..item.ingredient,m)
        if item.units>8 then
            slab(m,vec(1.45,.065,1.16),{53,117,115},cf(0,-.03,0))
            for i=1,(item.units>12 and 2 or 1) do slab(m,vec(.09,.04,.85),{244,175,68},cf(-.72,.04*i,0)) end
        end
        return .82
    end
    if item.kind=="Parcel" then asset("Parcel",m);return .82 end
    if item.layers then return stack(m,item.layers,item.qualities) end
    local k=item.kind=="Sauce" and "SauceBottle" or item.kind
    asset(k..stage(item,now),m)
    return heights[k] or 1.16
end
function V.new()
    local self=setmetatable({objects={},guests={},carry={},anim={},origin=0,stamp=0},V)
    self.folder=Instance.new("Folder");self.folder.Name="DinerVisuals";self.folder.Parent=workspace
    return self
end
function V:reset(dx,dz)
    if self.tool and not self.tool.Parent then self.tool:Destroy() end
    self.tool=nil;self.outline=nil;self.prev=nil;self.hidden=nil;self.lastAim=nil
    self.door=nil;self.angle=0;self.blade=nil;self.bladeType=nil
    self.folder:ClearAllChildren();self.origin=dx;self.z=dz or 0
    self.objects={};self.guests={};self.carry={};self.anim={}
    self.arm=nil;self.pointer=nil;self.swing=nil;self.stamp=0
    self.resting=false;self.lastLift=nil;self.refreshAt=math.huge
    self.page=nil;self.nextGuest=0;self.poses={}
end
function V:at(key)
    local saved=self.poses[key]
    if saved then return saved end
    local p=L.targets[key] or L.shelves[key]
    local guest=tonumber(key:match("^Guest_(%d)$") or "")
    if guest then return cf(self.base+L.guestX(self.players,guest),p.y,p.z) end
    local pose=cf(p.x+self.origin,p.y,p.z+self.z)
    self.poses[key]=pose
    return pose
end
function V:item(key,tag,create)
    local old=self.objects[key]
    if old and old.tag==tag then return old end
    if old then release(old.model);self.objects[key]=nil end
    if not tag then return nil end
    local m=blank();m.Name=key
    local h=create(m) or 0
    m:PivotTo(self:at(key))
    m.Parent=self.folder
    local e={model=m,tag=tag,height=h}
    self.objects[key]=e
    return e
end
function V:height(key)
    local r=self.objects[key]
    return r and r.height or 0
end
function V:pantry(s,now,dt)
    if not self.door and s.supply then
        self.door=asset("ChillerDoor",self.folder,cf(self.origin+12.71,0,.25+self.z))
        self.angle=0
    end
    local goal=s.opened and 1 or 0
    if self.door and self.angle~=goal and dt>0 then
        self.angle+=math.clamp(goal-self.angle,-dt*3.8,dt*3.8)
        local a=self.angle
        self.door:PivotTo(cf(self.origin+12.71,0,.25+self.z)*ang(0,1.68*a*a*(3-2*a),0))
    end
    local job=s.places.Prep
    local tool=job and job.kind=="PrepJob" and G.Supply.process[job.ingredient][4]
    if tool~=self.bladeType then
        if self.blade then self.blade:Destroy();self.blade=nil end
        if tool then self.blade=asset("Prep"..tool,self.folder) end
        self.bladeType=tool
    end
    if tool then
        local t=math.clamp((now-job.started)/(job.readyAt-job.started),0,1)
        local p=t*math.pi*10
        local pose=if tool=="Whisk" then cf(.11*math.sin(p),.38,.11*math.cos(p))*ang(.14,p,.18)
            else cf(-.32+t*.7,.21+(.29*(1-t))+.39*(1+math.cos(p)),0)*ang(.09,.15,-.09)
        self.blade:PivotTo(self:at("Prep")*pose)
    end
end
function V:update(s,now,uid)
    self.stamp=now
    -- Model changes are discrete. Schedule the next heat or preparation boundary
    -- instead of rescanning every bin, slot, customer and hand at a fixed rate.
    self.refreshAt=math.huge
    for _,item in pairs(s.places) do
        if item.kind=="PrepJob" then
            local span=item.readyAt-item.started
            for _,ratio in ipairs({.31,.78}) do
                local at=item.started+ratio*span
                if at>now then self.refreshAt=math.min(self.refreshAt,at+.001) end
            end
        elseif item.since and not item.charred and G.times[item.kind] then
            local status,heat=G.status(item,now)
            if status~="burnt" then
                local boundary=G.times[item.kind]
                if heat>=boundary then boundary+=item.burn or G.burn end
                self.refreshAt=math.min(self.refreshAt,now+math.max(0,boundary-heat)+.001)
            end
        end
    end
    self.players,self.base=s.players or 1,s.base or self.origin
    self:pantry(s,now,0)
    if s.supply then
        for _,k in ipairs(G.ingredients) do
            local key="Cold_"..k
            local visible=s.opened and not s.supply.shelves[k]
            local name=((s.reserve[k] or 0)>0 and "Tub" or "Raw")..k
            self:item(key,visible and name or nil,function(m) asset(name,m);return .9 end)
        end
    end
    for _,k in ipairs(G.ingredients) do
        local n=s.bins[k]
        local count=math.min(k=="Sauce" and 1 or 5,math.ceil(n/4))
        local slot="Bin_"..k
        local old=self.objects[slot]
        if old and old.tag==count then continue end
        -- Index 1 is the detailed top. Extra pieces stay at their depth from
        -- the bottom, so a refill only moves the cap and adds the new layers.
        local function slice(i)
            return cf(0,-.067+(i-1)*heights[k],0)*ang(0,i%2==0 and .065 or -.05,0)
        end
        if old and count>0 and old.pieces then
            for i=old.tag,count+1,-1 do
                old.pieces[i]:Destroy();old.pieces[i]=nil
            end
            local base=self:at(slot)
            for i=old.tag+1,count do
                old.pieces[i]=asset("Stock_"..k,old.model,base*slice(i-1))
            end
            old.pieces[1]:PivotTo(base*slice(count))
            old.height=-.067+count*heights[k]
            old.tag=count
            continue
        end
        local pieces
        local entry=self:item(slot,count>0 and count or nil,function(m)
            if k=="Sauce" then asset("SauceBottle",m,cf(0,-.067,0));return 1.1 end
            pieces={asset(k,m,slice(count))}
            for i=2,count do pieces[i]=asset("Stock_"..k,m,slice(i-1)) end
            return -.067+count*heights[k]
        end)
        if entry then entry.pieces=pieces end
    end
    for key,t in pairs(L.targets) do
        if t.y>0 and not key:match("^Bin") then
            local item=s.places[key]
            if not G.active(s,key) then
                self:item(key,nil)
            elseif key=="Prep" and item then
                local step="Raw"
                if item.kind=="PreparedBundle" then step="Tub"
                elseif item.kind=="PrepJob" then
                    local progress=(now-item.started)/(item.readyAt-item.started)
                    if progress>=.78 then step="Tub" elseif progress>=.31 then step="Cut" end
                end
                local name=step..item.ingredient
                self:item(key,name,function(m) asset(name,m);return .65 end)
            elseif item then
                local appearance=stage(item,now)
                local tag=tostring((item.since and item.uid) or item.id)..":"..appearance
                if self.objects[key] and self.objects[key].tag==tag then continue end
                self:item(key,tag,function(m)
                    local h=food(m,item,now)
                    if item.kind=="Egg" and appearance=="" then
                        for _,sign in ipairs({1,-1}) do
                            slab(m,vec(1.38,.21,.036),{174,170,151},cf(0,.115,sign*.685))
                            slab(m,vec(.036,.21,1.39),{210,208,191},cf(sign*.685,.115,0))
                        end
                    end
                    if appearance=="3" then
                        local b=slab(m,vec(.1,.08,.1),{50,43,33},cf(0,h,0));b.Transparency=1
                        local smoke=Instance.new("Smoke")
                        smoke.Size=1.15;smoke.Opacity=.57;smoke.RiseVelocity=1.82
                        smoke.Color=Color3.fromRGB(69,56,55);smoke.Parent=b
                    end
                    return h
                end)
            else self:item(key,nil) end
        end
    end
    if not s.orders then return end -- remote worktop only
    if self.page~=s.page then
        for _,e in pairs(self.guests) do e.m:Destroy() end
        self.guests={}
        self.page=s.page
    end
    local active={}
    for i,order in ipairs(s.orders) do
        local key="Guest_"..i
        local entry=self.guests[order.id]
        if not entry then
            entry={m=asset("Guest"..order.guest,self.folder),born=now,key=key,cf=self:at(key)*cf(0,0,4)}
            self.guests[order.id]=entry
        end
        if entry.key~=key then entry.born=now end
        entry.key=key;active[order.id]=true
    end
    for k,e in pairs(self.guests) do
        if not active[k] and not e.left then
            e.left=now
            if s.served>(self.prev or 0) then asset("Parcel",e.m, e.m:GetPivot()*cf(0,3.16,-1.45)) end
        end
    end
    self.prev=s.served
    for k,e in pairs(self.carry) do
        if not s.hands[k] or s.hands[k].id~=e.id then release(e.m);self.carry[k]=nil end
    end
    for k,item in pairs(s.hands) do
        if not self.carry[k] then
            local m=blank();food(m,item,now);m.Parent=self.folder
            self.carry[k]={m=m,id=item.id}
        end
    end
    if (not s.cooks[uid] or s.mode[uid]) and self.arm then
        if not self.tool.Parent then self.tool:Destroy() end
        self.arm:Destroy();self.arm=nil;self.resting=false;self.tool=nil;self.swing=nil;self.pointer=nil
    end
end
function V:effect(fx,uid,now)
    if not fx or fx.key=="Prep" or not L.targets[fx.key] then return end
    if fx.op=="flip" or fx.op=="click" then
        if self.objects[fx.key] and not fx.key:match("^Bin") then
            self.anim[fx.key]={time=now,flip=fx.op=="flip",ref=self.objects[fx.key]}
        end
        if fx.user==uid then self.swing={key=fx.key,time=now,flip=fx.op=="flip",serving=fx.served} end
    end
end
local function sleeve(p,hand,elbow)
    local delta=hand-elbow
    p.Size=vec(.48,.45,math.max(.01,delta.Magnitude))
    if delta.Magnitude>.01 then p.CFrame=CFrame.lookAt((elbow+hand)*.5,hand) end
end
function V:arms(cam,now,dt,aim,hand)
    if not self.arm then
        local m=blank();m.Name="Gloves";m.Parent=self.folder;self.arm=m
        self.tool=asset("Spatula",m);self.right=asset("Glove",m);self.left=asset("Glove",m)
        self.ls=slab(m,vec(.45,.45,2),{38,95,90},cf())
        self.rs=slab(m,vec(.45,.45,2),{38,95,90},cf())
    end
    -- Reset the sleeves when the viewport moves, otherwise keep a resting pose.
    if self.resting and not self.swing and self.lastCam==cam.CFrame and
        self.lastHand==hand and (not hand or (self.lastTarget-aim).Magnitude<.0003) then return end
    self.lastHand=hand;self.lastTarget=aim;self.lastCam=cam.CFrame
    local idle=vec(self.origin+3.15,4.04,2.24+self.z)
    local pos=hand and aim+vec(.28,.43,.52) or idle
    local arc=0
    local showTool=not hand
    if self.swing and self.swing.serving then self.swing=nil end
    if self.swing then
        local k=self.swing.key
        local t=math.clamp((now-self.swing.time)/.44,0,1)
        arc=math.sin(math.pi*t)
        local endPos=self:at(k).Position
        if self.swing.flip then
            pos=pos:Lerp(endPos+vec(0,.08+.41*arc,-.43),math.min(1,arc*1.9))
        elseif not hand then
            pos=pos:Lerp(endPos+vec(.25,.3+self:height(k),.4),arc)
            showTool=false
        end
        if t>=1 then self.swing=nil end
    end
    self.pointer=(self.pointer or pos):Lerp(pos,1-math.exp(-dt*32))
    local toolPos=cf(self.pointer)*ang(-.06-arc*.22,.38,0)
    self.resting=not self.swing and (self.pointer-pos).Magnitude<.001
    local parent=showTool and self.arm or nil
    if self.tool.Parent~=parent then self.tool.Parent=parent end
    local r=if showTool then toolPos*cf(0,.37,1.72)*ang(-.22,0,.18) else cf(self.pointer)*ang(.1,.21,.05)
    if showTool then self.tool:PivotTo(toolPos) end
    self.right:PivotTo(r)
    local l=cf(self.origin-4.42,3.88+.028*math.sin(now*3),2.82+self.z)*ang(.19,-.25,.03)
    self.left:PivotTo(l)
    sleeve(self.ls,(l*cf(0,.17,.32)).Position,(cam.CFrame*cf(-3.2,-4.6,-3.2)).Position)
    sleeve(self.rs,(r*cf(0,.17,.32)).Position,(cam.CFrame*cf(3.2,-4.6,-3.2)).Position)
end
function V:aimMarker(key,s,uid)
    local lift=key and self:height(key) or 0
    if self.outline and self.lastAim==key and self.lastLift==lift then return end
    self.lastLift=lift
    if not self.outline then
        local m=blank()
        for sx=-1,1,2 do
            for sz=-1,1,2 do
                slab(m,vec(.24,.027,.052),{255,220,97},cf(sx*.637,0,sz*.728))
                slab(m,vec(.052,.027,.24),{255,220,97},cf(sx*.728,0,sz*.637))
            end
        end
        m.Name="Aim";m.Parent=self.folder;self.outline=m
    end
    if key and s.cooks[uid] and G.active(s,key) then
        self.outline:PivotTo(self:at(key)*cf(0,math.max(key:match("^Bin_") and .134 or .036,self:height(key)+.012),0))
    elseif self.lastAim~=nil or not self.hidden then
        self.outline:PivotTo(cf(0,-50,0));self.hidden=true
    end
    self.lastAim=key
end
function V:render(s,uid,cam,dt,now,aim,keyUnderMouse)
    local mode=s.mode[uid]
    self:aimMarker(not mode and keyUnderMouse or nil,s,uid)
    self:pantry(s,now,dt)
    if now>=self.refreshAt then self:update(s,now,uid) end
    for key,action in pairs(self.anim) do
        local t=math.min(1,(now-action.time)/.42)
        local obj=self.objects[key]
        if action.ref~=obj then self.anim[key]=nil
        elseif t>=1 then self.anim[key]=nil;obj.model:PivotTo(self:at(key))
        else
            local h=obj.height/2
            local lift=action.flip and .87*math.sin(t*math.pi) or .15*(1-t)^2
            obj.model:PivotTo(self:at(key)*cf(0,h+lift,0)*ang(0,0,action.flip and math.pi*(1-t) or 0)*cf(0,-h,0))
        end
    end
    local guestStep=now>=self.nextGuest
    if guestStep then self.nextGuest=now+1/12 end
    for id,entry in pairs(self.guests) do
        local t=entry.left and now-entry.left or 0
        if t>1.25 then entry.m:Destroy();self.guests[id]=nil
        elseif entry.left or now-entry.born<1.35 or (guestStep and not s.cooks[uid]) then
            local goal=self:at(entry.key)*cf(t*2.6,0,t*5)*ang(0,math.min(1,t*4)*-2.85,0)
            entry.cf=if not entry.left and now-entry.born>1.22 then goal else entry.cf:Lerp(goal,1-math.exp(-dt*4.5))
            local bob=(entry.left or now-entry.born<.8) and .12*math.abs(math.sin(now*11)) or .036*math.sin(now*3+id)
            entry.m:PivotTo(entry.cf*cf(0,bob,0))
        end
    end
    if s.cooks[uid] and not mode then self:arms(cam,now,dt,aim,s.hands[uid]) end
    for k,e in pairs(self.carry) do
        local pinned=k==uid and s.cooks[uid]
        if pinned and e.aim and e.mode==mode and (mode=="Prep" or (e.aim-aim).Magnitude<.0003) then continue end
        e.aim=pinned and aim or nil;e.mode=mode
        if k==uid and mode=="Prep" then
            e.m:PivotTo(self:at("Prep")*cf(1.14,.29,.65)*ang(0,-.3,0))
        elseif k==uid and s.cooks[uid] then
            e.m:PivotTo(cf(aim+vec(0,.22,0))*ang(0,.07,0))
        else
            local p=Players:GetPlayerByUserId(tonumber(k))
            local root=p and p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            if root then
                local first=k==uid and (cam.CFrame.Position-root.Position).Magnitude<2.3
                e.m:PivotTo(first and cam.CFrame*cf(.79,-1.12,-2.35) or root.CFrame*cf(.42,.06,-1.42))
            end
        end
    end
end
return V
