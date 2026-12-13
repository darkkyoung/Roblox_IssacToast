-- Lightweight local models. The server owns every item and cooking timestamp.
local View={}
View.__index=View
local function slab(parent,name,size,offset,color)
    local p=Instance.new("Part")
    p.Name=name;p.Size=size;p.Color=color;p.Anchored=true;p.CanCollide=false;p.CanTouch=false;p.CanQuery=false
    p.CastShadow=false;p.Material=Enum.Material.SmoothPlastic;p.CFrame=CFrame.new(offset);p.Parent=parent
    return p
end
function View.new(config,rules,catalog)
    local self=setmetatable({c=config,rules=rules,catalog=catalog,models={}},View)
    self.folder=Instance.new("Folder");self.folder.Name="CounterFoodView";self.folder.Parent=workspace
    return self
end
local Storage=game:GetService("ReplicatedStorage")
local function asset(name)
    local folder=Storage:FindFirstChild("ToastVisualAssets")
    return folder and folder:FindFirstChild(name)
end
local function fit(model,cf,maxSize)
    local box,size=model:GetBoundingBox()
    local factor=maxSize/math.max(size.X,size.Y,size.Z,.01)
    model:ScaleTo(model:GetScale()*factor)
    box,size=model:GetBoundingBox()
    model:PivotTo(cf*box:ToObjectSpace(model:GetPivot()))
end
function View:hideArms()
    if self.armRig then self.armRig:Destroy();self.armRig=nil end
end
function View:arms(cam,target,flipping)
    if not self.armRig then
        local m=Instance.new("Model");m.Name="LocalCookingArms";m.Parent=self.folder
        self.armRig=m
        for _,name in ipairs({"Left","Right","LeftHand","RightHand"}) do
            local p=slab(m,name,Vector3.new(.3,.3,.8),Vector3.zero,Color3.fromRGB(226,181,146))
            p.Shape=Enum.PartType.Ball
        end
        local p=slab(m,"SpatulaFallback",Vector3.new(.45,.08,.65),Vector3.zero,Color3.fromRGB(160,169,173))
        self.toolReady=false;self.toolFitted=false
    end
    local m=self.armRig
    local tool=asset("Spatula")
    if tool and not self.toolReady then
        local copy=tool:Clone();copy.Name="SpatulaAsset";copy.Parent=m;self.toolReady=true
    end
    local startL=(cam.CFrame*CFrame.new(-.58,-.7,-.65)).Position
    local startR=(cam.CFrame*CFrame.new(.58,-.7,-.65)).Position
    local idleL=(cam.CFrame*CFrame.new(-.95,-1.25,-2.4)).Position
    local idleR=(cam.CFrame*CFrame.new(.95,-1.25,-2.4)).Position
    local endR=target or idleR
    local delta=endR-startR
    if delta.Magnitude>10 then endR=startR+delta.Unit*10 end
    -- Visual arm only: no Motor6D/AnimationConstraint mutation.
    local function pose(name,from,to)
        local part=m[name];local d=to-from
        part.Size=Vector3.new(.34,.34,math.max(.1,d.Magnitude))
        part.CFrame=CFrame.lookAt((from+to)/2,to)
        local hand=m[name.."Hand"]
        hand.Size=Vector3.new(.38,.28,.46);hand.CFrame=CFrame.lookAt(to,to+cam.CFrame.LookVector)
    end
    pose("Left",startL,idleL);pose("Right",startR,endR)
    local toolCF=CFrame.lookAt(endR,endR+cam.CFrame.LookVector)*CFrame.new(0,-.10,-.36)
    m.SpatulaFallback.Transparency=if flipping and not self.toolReady then 0 else 1
    m.SpatulaFallback.CFrame=toolCF
    local loaded=m:FindFirstChild("SpatulaAsset")
    if loaded then
        if flipping then
            if not self.toolFitted then fit(loaded,toolCF,1.25);self.toolFitted=true
            else loaded:PivotTo(toolCF) end
        end
        for _,p in ipairs(loaded:GetDescendants()) do if p:IsA("BasePart") then p.LocalTransparencyModifier=if flipping then 0 else 1 end end
    end
end
function View:make(item,layers)
    local m=Instance.new("Model")
    m.Name=self.c.label[item.kind] or item.kind
    local parts={}
    local function piece(name,x,y,z,w,h,d,color)
        local p=slab(m,name,Vector3.new(w,h,d),Vector3.new(x,y,z),color);table.insert(parts,p);return p
    end
    local function rgb(k) return Color3.fromRGB(table.unpack(self.c.color[k])) end
    local function add(k,y,scale)
        local s=scale or 1
        if k=="Bread" then
            local crust=piece("Crust",0,y+.13,0,1.84*s,.26,1.51*s,Color3.fromRGB(164,100,58))
            local face=piece("Crumb",0,y+.273,0,1.61*s,.045,1.28*s,rgb(k))
            return face,crust
        elseif k=="CornEgg" then
            local egg=piece("Egg",0,y+.12,0,1.56*s,.24,1.22*s,rgb(k))
            for i=1,3 do piece("Corn",(i-2)*.34,y+.25,if i==2 then .24 else -.19,.14,.07,.13,Color3.fromRGB(255,236,152)) end
            return egg
        elseif k=="Ham" then
            local ham=piece("Ham",0,y+.1,0,1.58*s,.2,1.25*s,rgb(k))
            for i=1,3 do piece("Sear",(i-2)*.37,y+.206,0,.05,.018,.79,Color3.fromRGB(183,109,100)) end
            return ham
        elseif k=="Cheddar" then return piece("Cheese",.04,y+.06,.03,1.6*s,.12,1.38*s,rgb(k))
        else return piece("Sauce",0,y+.05,0,1.08*s,.10,.55*s,rgb(k)) end
    end
    local face,bottom
    local rawAsset=if item.form=="raw" and item.kind=="Bread" then asset("Bread") else nil
    if rawAsset then
        local copy=rawAsset:Clone();copy.Parent=m;fit(copy,CFrame.new(0,.35,0),1.7)
    elseif item.kind=="Parcel" then
        piece("Paper",0,.28,0,1.94,.55,1.53,rgb("Parcel"))
        piece("Band",0,.57,0,.41,.045,1.55,Color3.fromRGB(77,125,99))
    elseif item.form=="batch" or item.form=="raw" or item.form=="unprepped" then
        piece("Tray",0,.08,0,1.93,.16,1.60,Color3.fromRGB(89,112,107))
        add(item.kind,.16,.85)
        if item.form=="batch" then add(item.kind,.4,.76) end
    else
        local count=item.layers or 1
        for i=1,count do
            local p=add(if item.layers then layers[i] else item.kind,(i-1)*.22)
            if i==1 then face=p end
        end
    end
    local def=self.catalog.ingredient(item.kind)
    if item.form=="piece" and not item.layers and def and def.seconds then
        bottom=piece("Bottom",0,.008,0,if item.kind=="Bread" then 1.61 else 1.43,.035,1.14,rgb(item.kind))
    end
    m.WorldPivot=CFrame.new();m.Parent=self.folder
    return {model=m,face=face,bottom=bottom,base=face and face.Color}
end
function View:draw(key,item,cf,now,layers,seen)
    seen[key]=true
    local sig=table.concat({item.id,item.kind,item.form,item.layers or 0,if item.form=="raw" and item.kind=="Bread" and asset("Bread") then 1 else 0},"/")
    local obj=self.models[key]
    if not obj or obj.sig~=sig then
        if obj then obj.model:Destroy() end
        obj=self:make(item,layers);obj.sig=sig;self.models[key]=obj
    end
    local def=self.catalog.ingredient(item.kind)
    local rot,lift,pivotY=0,0,0
    if def and def.seconds and item.form=="piece" and not item.layers then
        local a,b=self.rules.heat(item,now)
        local golden=Color3.fromRGB(163,100,57)
        local charcoal=Color3.fromRGB(52,43,37)
        local function shade(seconds)
            local ratio=seconds/def.seconds
            if ratio>self.c.heat.high then return charcoal end
            return obj.base:Lerp(golden,math.clamp(ratio*.76,0,1))
        end
        if obj.face then obj.face.Color=shade(b) end
        if obj.bottom then obj.bottom.Color=shade(a) end
        local crust=obj.model:FindFirstChild("Crust")
        if crust then crust.Color=Color3.fromRGB(175,116,71):Lerp(charcoal,math.clamp(math.max(a,b)/def.seconds*.24,0,1)) end
        rot=if item.side==2 then math.pi else 0
        pivotY=if item.kind=="Bread" then .15 else .12
        if obj.side and obj.side~=item.side then obj.turnedAt=now end
        obj.side=item.side
        if obj.turnedAt then
            local phase=math.clamp((now-obj.turnedAt)/.24,0,1)
            rot=if item.side==2 then phase*math.pi else (1-phase)*math.pi
            lift=math.sin(phase*math.pi)*.8
        end
    end
    local transform=cf*CFrame.new(0,lift+pivotY,0)*CFrame.Angles(0,0,rot)*CFrame.new(0,-pivotY,0)
    if obj.transform~=transform then obj.model:PivotTo(transform);obj.transform=transform end
end
function View:prune(seen)
    for key,obj in pairs(self.models) do
        if not seen[key] then obj.model:Destroy();self.models[key]=nil end
    end
end
return View
