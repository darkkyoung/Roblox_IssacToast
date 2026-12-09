-- Render only committed server gestures, using server time so late snapshots cannot replay old work.
return function(F,players,actor,folder)
    local arm,gloves,tools=nil,{},{}
    local last={}
    local motions={Take={-.36,.1,-.4},Pick={-.48,.15,-.3},Place={.46,-.2,-.38},
        Mount={.38,-.18,-.42},Unmold={-.62,.28,-.2},Pour={-.2,.1,-.33,1.05},
        Flip={-.85,.24,-.52,-.4},Grease={.12,-.14,-.46,.38},Stack={.45,-.25,-.32},
        ApplySauce={.23,-.16,-.32,.86},Wrap={.32,-.2,-.26,-.62},Rest={.42,-.2,-.3},
        Serve={-.38,.18,-.66},ReturnTool={.31,-.17,-.34},Discard={.22,.02,-.42}}
    local function restore(id)
        if gloves[id] then gloves[id]:Destroy();gloves[id]=nil end
        if tools[id] then tools[id].model:Destroy();tools[id]=nil end
    end
    local function clear()
        for id in pairs(gloves) do restore(id) end
        for id in pairs(tools) do restore(id) end
        if arm then arm:Destroy();arm=nil end
        last={}
    end
    local function draw(time,camera,first)
        local basis=CFrame.new()
        if first then
            if not arm then
                arm=F.model("KitchenHands")
                F.part(arm,"Sleeve",CFrame.new(.08,-.14,.35),.31,.31,.64,Color3.fromRGB(231,117,56))
                F.part(arm,"Hand",CFrame.new(),.29,.25,.36,Color3.fromRGB(218,165,123))
                F.part(arm,"LeftGlove",CFrame.new(-1,-.04,.22),.27,.25,.35,Color3.fromRGB(218,165,123))
                F.part(arm,"LeftCuff",CFrame.new(-1.07,-.17,.47),.31,.30,.49,Color3.fromRGB(231,117,56))
                arm.Parent=folder
            end
        elseif arm then arm:Destroy();arm=nil end
        for id in pairs(gloves) do if not last[id] then restore(id) end end
        for id in pairs(tools) do if not last[id] then restore(id) end end
        for id,g in pairs(last) do
            local motion=motions[g.action]
            local u=(time-g.at)/.46
            if not motion or u<0 or u>=1 then restore(id);continue end
            local k=math.sin(u*math.pi)
            local cf=CFrame.new(0,motion[2]*k,motion[3]*k)*CFrame.Angles(motion[1]*k,0,(motion[4] or 0)*k)
            local p=players:GetPlayerByUserId(tonumber(id))
            local char=p and p.Character
            if id==actor and first then
                if gloves[id] then gloves[id]:Destroy();gloves[id]=nil end
                basis=cf
            else
                -- Motor6D and AJU AnimationConstraint rigs keep their native Animator.
                -- Only move a separate kitchen mitt; never read/write shoulder offsets.
                local palm=F.palm(char)
                if not palm then restore(id);continue end
                if not gloves[id] then
                    local mitt=F.model("WorkingMitt")
                    F.part(mitt,"Palm",CFrame.new(),.43,.3,.48,Color3.fromRGB(250,212,162))
                    F.part(mitt,"Cuff",CFrame.new(0,.08,.21),.45,.34,.22,Color3.fromRGB(214,113,63))
                    mitt.Parent=folder;gloves[id]=mitt
                end
                gloves[id]:PivotTo(palm*CFrame.new(0,-.01,-.25)*cf)
            end
            local tool=({Flip="Spatula",Pour="Batter",ApplySauce="SweetSauce"})[g.action]
            if tool then
                local v=tools[id]
                if not v or v.id~=tool then
                    if v then v.model:Destroy() end
                    v=F.create({definitionId=tool});v.model.Name="Working"..tool;tools[id]=v
                end
                local firstHand=id==actor and first
                local palm=F.palm(char)
                local at=if firstHand then camera.CFrame*CFrame.new(.58,-.62,-1.45)*cf elseif palm then palm*CFrame.new(0,-.11,-.55)*cf else nil
                if at then v.model:ScaleTo(firstHand and .37 or .68);v.model:PivotTo(at);v.model.Parent=folder end
            elseif tools[id] then tools[id].model:Destroy();tools[id]=nil end
        end
        if arm then arm:PivotTo(camera.CFrame*CFrame.new(.64,-.72,-1.34)*basis*CFrame.Angles(-.28,0,0)) end
        return basis
    end
    return {clear=clear,set=function(g) last=g or {} end,draw=draw}
end
