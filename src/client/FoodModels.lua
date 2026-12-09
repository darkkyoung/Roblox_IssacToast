-- Build in local space about a fixed pivot. Only stationary, actionable surfaces
-- participate in picking; carried food, gauges and effects never intercept a ray.
local F={}
local rgb=Color3.fromRGB
local function part(model,name,cf,x,y,z,color,shape)
    local p=Instance.new("Part")
    p.Name=name
    p.Anchored=true
    p.CanCollide=false
    p.CanTouch=false
    p.CanQuery=false
    p.CastShadow=false
    p.Size=Vector3.new(x,y,z)
    p.CFrame=cf
    p.Color=color
    if shape then p.Shape=shape end
    p.Parent=model
    return p
end
F.part=part
-- Read limb transforms only. R6 locates its pivot halfway up the arm; R15 has a hand.
function F.palm(character)
    if not character then return nil end
    local hand=character:FindFirstChild("RightHand")
    if hand then return hand.CFrame*CFrame.new(0,-.27,0) end
    local arm=character:FindFirstChild("Right Arm")
    if arm then return arm.CFrame*CFrame.new(0,-.88,0) end
    local root=character:FindFirstChild("HumanoidRootPart")
    return root and root.CFrame*CFrame.new(.85,.12,-.35)
end
function F.model(name)
    local m=Instance.new("Model")
    m.Name=name
    local p=part(m,"Pivot",CFrame.new(),.05,.05,.05,rgb(0,0,0))
    p.Transparency=1
    m.PrimaryPart=p
    return m
end
function F.target(model,key,orderId)
    for _,p in ipairs(model:GetChildren()) do
        if p:IsA("BasePart") and p~=model.PrimaryPart then
            p.CanQuery=key~=nil
            p:SetAttribute("KitchenKey",key)
            p:SetAttribute("Ticket",orderId)
        end
    end
end
local function disk(m,name,x,y,z,d,h,color)
    return part(m,name,CFrame.new(x,y,z)*CFrame.Angles(0,0,math.pi/2),h,d,d,color,Enum.PartType.Cylinder)
end
local cream,crust,paper=rgb(255,234,179),rgb(193,106,44),rgb(255,246,211)
local colors={
    Bread={cream,rgb(255,212,138),rgb(205,119,48)},
    CornEgg={rgb(255,207,52),rgb(255,182,30),rgb(227,138,36)},
    Ham={rgb(246,144,157),rgb(234,110,118),rgb(174,68,61)},
}
local heights={Bread=.34,CornEgg=.27,Ham=.18,Cheddar=.1,SweetSauce=.08,Butter=.27,Paper=.06}
local function layer(m,id,y,faces,cooked)
    local h=heights[id]
    local function box(name,x,dy,z,w,b,d,c,angle)
        return part(m,name,CFrame.new(x,y+dy,z)*CFrame.Angles(0,angle or 0,0),w,b,d,c)
    end
    if id=="Cheddar" then
        box("Slice",0,0,0,1.95,h,1.95,rgb(255,149,14),.14)
        for i=1,3 do disk(m,"Dimple",i*.5-1,y+.051,.4-i%2,.19,.01,rgb(239,113,11)) end
    elseif id=="SweetSauce" then
        for i=-2,2 do box("Drizzle",i*.32,0,0,.12,h,1.5,rgb(255,235,152),.2*(-1)^i) end
    elseif id=="Butter" then
        box("Butter",0,0,0,1,h,.64,rgb(255,226,91))
    elseif id=="Paper" then
        box("Sheet",0,0,0,2.8,h,2.8,paper,.09)
        box("Fold",0,.036,.96,2.8,.02,.22,rgb(233,128,55),.09)
    else
        if id=="Bread" then
            box("Crust",0,0,.18,2,h,1.62,crust)
            for _,x in ipairs({-.46,.46}) do disk(m,"Crown",x,y,-.58,1.31,h,crust) end
        elseif id=="Ham" then
            disk(m,"Rind",0,y,0,2.03,h,rgb(175,67,74))
        else
            box("Omelette",0,0,0,2.04,h,1.87,rgb(235,132,34))
        end
        for side=1,2 do
            local sign=side==1 and -1 or 1
            local dy=sign*h/2
            local function paint(p)
                if not cooked then table.insert(faces[side],{part=p,base=p.Color}) end
            end
            local tint=colors[id][cooked and 3 or 1]
            if id=="Bread" then
                paint(box("Crumb",0,dy,.18,1.83,.026,1.45,tint))
                for _,x in ipairs({-.46,.46}) do paint(disk(m,"Crumb",x,y+dy,-.58,1.14,.026,tint)) end
            elseif id=="Ham" then
                paint(disk(m,"Ham",0,y+dy,0,1.88,.03,tint))
            else paint(box("Egg",0,dy,0,1.97,.035,1.81,tint)) end
            for i=1,6 do
                local x,z=math.cos(i*2.4)*.68,math.sin(i*2.4)*.68
                local c=if id=="CornEgg" then rgb(255,241,109) elseif id=="Ham" then rgb(255,181,177) else rgb(213,156,82)
                paint(disk(m,id=="CornEgg" and "Corn" or "Speck",x,y+dy+sign*.024,z,id=="CornEgg" and .22 or .105,.035,c))
            end
        end
    end
end
function F.create(item)
    local id=item.definitionId
    local m=F.model(item.itemId or id)
    local faces={{},{}}
    local h=heights[id]
    if item.state=="Wrapped" then
        h=1.4
        part(m,"Paper",CFrame.new(),2.35,h,2.44,paper)
        part(m,"Sleeve",CFrame.new(),.85,h+.04,2.48,rgb(228,95,39))
        disk(m,"Seal",0,.735,0,.55,.04,cream)
    elseif item.layers then
        h=0
        for _,key in ipairs(item.layers) do h+=heights[key] end
        local y=-h/2
        for _,key in ipairs(item.layers) do
            layer(m,key,y+heights[key]/2,faces,true)
            y+=heights[key]
        end
    elseif id=="EggMold" then
        h=.42
        for _,s in ipairs({-1,1}) do
            part(m,"MoldWall",CFrame.new(s*1.09,0,0),.12,h,2.16,rgb(159,177,184))
            part(m,"MoldWall",CFrame.new(0,0,s*1.03),2.26,h,.12,rgb(159,177,184))
        end
        part(m,"Grip",CFrame.new(1.47,.12,0),.68,.2,.25,crust)
    elseif id=="Batter" then
        h=1.25
        disk(m,"Pitcher",0,-.1,0,1.05,1,rgb(213,222,218))
        disk(m,"Liquid",0,.415,0,.91,.04,rgb(255,214,66))
        disk(m,"Corn",.18,.451,.15,.16,.04,cream)
        part(m,"Handle",CFrame.new(.64,.06,0),.35,.4,.16,crust)
    elseif id=="Greaser" or id=="Spatula" then
        h=.32
        part(m,"Grip",CFrame.new(0,.1,.58),.22,.2,.99,crust)
        part(m,id=="Greaser" and "Butter" or "Blade",CFrame.new(0,0,-.19),1,.15,.9,
            id=="Greaser" and rgb(251,216,82) or rgb(176,193,202))
    elseif id=="SweetSauce" then
        h=2
        disk(m,"Bottle",0,-.23,0,.84,1.54,rgb(255,205,107))
        disk(m,"Label",0,-.21,0,.86,.52,paper)
        disk(m,"Cap",0,.63,0,.68,.2,crust)
        disk(m,"Spout",0,.865,0,.19,.27,crust)
    elseif id=="CornEgg" and item.eggPhase and item.eggPhase~="set" then
        h=if item.eggPhase=="liquid" then .075 else .16
        local p=part(m,item.eggPhase,CFrame.new(),1.98,h,1.92,rgb(255,212,69))
        p.Transparency=if item.eggPhase=="liquid" then .28 else .08
        for i=1,4 do disk(m,"Corn",i*.35-.9,h/2,i%2-.5,.18,.035,cream) end
    else layer(m,id,0,faces,false) end
    return {model=m,height=h,faces=faces,id=id}
end
function F.heat(view,a,b,level)
    local burnt=false
    for side,value in ipairs({a,b}) do
        local stage=if value>level.high then 4 elseif value>=level.low then 3 elseif value>0 then 2 else 1
        local list=view.faces[side]
        if stage~=list.stage then
            list.stage=stage
            for _,piece in ipairs(list) do
                piece.part.Color=if stage==4 then rgb(40,31,32) elseif stage==1 then piece.base
                    else piece.base:Lerp(colors[view.id][stage],.88)
            end
        end
        burnt=burnt or stage==4
    end
    if burnt and not view.smoke then
        local smoke=Instance.new("Smoke")
        smoke.Color=rgb(64,56,55)
        smoke.Opacity=.32
        smoke.RiseVelocity=2
        smoke.Size=1
        smoke.Parent=view.model.PrimaryPart
        view.smoke=smoke
    end
    if view.smoke then view.smoke.Enabled=burnt end
end
return F
