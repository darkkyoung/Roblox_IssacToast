-- A projection of the last authoritative snapshot, never a second inventory.
return function(world,catalog,cooking,config,I,F,customerFactory,players,actor,t,motionFactory,report,layout)
    report=report or warn
    local folder=Instance.new("Folder")
    folder.Name="ToastDisplay"
    folder.Parent=workspace
    local live,parts,reverse,grills={},{},{},{}
    local guideGlow=Instance.new("Highlight")
    guideGlow.Name="CoachTarget";guideGlow.FillTransparency=.72;guideGlow.OutlineColor=Color3.fromRGB(105,255,164)
    guideGlow.Enabled=false;guideGlow.Parent=workspace
    local pads={}
    local effects=Instance.new("Folder")
    effects.Name="ToastGestures";effects.Parent=workspace
    local motion=motionFactory(F,players,actor,effects)
    local gestureState,fault=nil,false
    local room,match,aimed
    local function badge(part,value,dy,range)
        local gui=Instance.new("BillboardGui")
        gui.Size=UDim2.fromOffset(106,22)
        gui.StudsOffsetWorldSpace=Vector3.new(0,dy,0)
        gui.MaxDistance=range
        gui.Adornee=part
        gui.Parent=part
        local label=Instance.new("TextLabel")
        label.Size=UDim2.fromScale(1,1)
        label.BackgroundColor3=Color3.fromRGB(43,48,54)
        label.BackgroundTransparency=.16
        label.TextColor3=Color3.fromRGB(255,241,211)
        label.Font=Enum.Font.GothamBold
        label.TextSize=14
        label.Text=value
        label.BorderSizePixel=0
        label.Parent=gui
        return label
    end
    local customers=customerFactory(F,folder,badge,layout and layout.route)
    local function prop(id,base,offset,scale,key)
        local v=F.create({definitionId=id})
        v.model:ScaleTo(scale)
        v.model:PivotTo(base.CFrame*offset*CFrame.new(0,(base.Size.Y+v.height*scale)/2,0))
        F.target(v.model,key)
        v.model.Parent=folder
        return v.model
    end
    local function setup(s)
        motion.clear();effects:ClearAllChildren();fault=false;gestureState=nil;table.clear(pads)
        guideGlow.Enabled=false;guideGlow.Adornee=nil
        customers.clear()
        folder:ClearAllChildren()
        table.clear(live)
        table.clear(reverse)
        table.clear(grills)
        room=nil
        match=nil
        if s.phase~="Playing" then return end
        if layout then
            room=layout;match=s.matchId;parts=layout.parts
            return
        end
        room=world:FindFirstChild(s.kitchen or s.round.difficulty)
        if not room then return end
        for path in pairs(I.targets()) do
            local p=room
            for name in path:gmatch("[^/]+") do p=p and p:FindFirstChild(name) end
            if not p then room=nil;return end
        end
        for _,name in ipairs({"Entrance","Exit","PaperRack","BinOpening","Customer01","Customer02","Customer03","Customer04","Customer05","Customer06"}) do
            if not room:FindFirstChild(name) then room=nil;return end
        end
        for _,grill in ipairs({room.GrillA,room.GrillB}) do
            if not grill:FindFirstChild("Lip") or not grill:FindFirstChild("Surface") then room=nil;return end
        end
        match=s.matchId
        parts=I.resolve(room)
        for key,d in pairs(I.targets()) do
            local part=parts[key]
            reverse[part]=key
            if d.ingredient then
                prop(d.ingredient,part,CFrame.new(),.52,key)
            elseif d.kind=="wrap" then
                prop("Paper",part,CFrame.new(.62,0,.05),.44,key)
            elseif d.kind=="grill" then continue end
        end
        reverse[room.BinOpening]="Trash"
        reverse[room.PaperRack]="WrapStation"
        for _,letter in ipairs({"A","B"}) do
            local base=room["Grill"..letter]
            grills[base.Surface]="Grill"..letter
            grills[base.Lip]="Grill"..letter
            prop("Spatula",base.Lip,CFrame.new(0,.04,0),.48,nil)
        end
    end
    local function meters(v)
        local label=badge(v.model.PrimaryPart,"",.61,11)
        label.Parent.Size=UDim2.fromOffset(86,28)
        label.Size=UDim2.fromOffset(86,16)
        label.TextSize=12
        v.label=label
        v.bars={}
        for i=1,2 do
            local track=Instance.new("Frame")
            track.Size=UDim2.fromOffset(86,5)
            track.Position=UDim2.fromOffset(0,16+(i-1)*6)
            track.BackgroundColor3=Color3.fromRGB(48,48,48)
            track.BorderSizePixel=0
            track.Parent=label.Parent
            local bar=Instance.new("Frame")
            bar.BorderSizePixel=0
            bar.Parent=track
            v.bars[i]=bar
        end
    end
    local function refresh(s,time,selected)
        if s.phase~="Playing" then
            if room then setup(s) end
            return
        end
        if match~=s.matchId then setup(s) end
        if not room or not match then return end
        customers.sync(s,room,time,selected)
        local level=config.levels[s.round.difficulty]
        gestureState=s.gestures
        for key in pairs(s.coated or {}) do
            if not pads[key] then
                local p=parts[key]
                if not p then continue end
                pads[key]=F.part(folder,"MargarineCoat",p.CFrame*CFrame.new(0,p.Size.Y/2+.012,0),1.38,.024,1.38,Color3.fromRGB(255,213,89))
                pads[key].Transparency=.26
            end
        end
        for key,p in pairs(pads) do
            if not s.coated[key] or not parts[key] then p:Destroy();pads[key]=nil
            elseif layout then p.CFrame=layout.frame(key)*CFrame.new(0,.012,0) end
        end
        local wanted={}
        for key,item in pairs(s.objects) do
            local id=item.itemId
            if not item.heldBy and not parts[key] then continue end
            wanted[id]=true
            local v=live[id]
            local phase
            if item.moldId then
                local d=catalog.ingredient(item.definitionId)
                local ratio=cooking.heat(item,time)/d.seconds
                phase=if ratio>=d.setAt then "set" elseif ratio>=d.setAt/2 then "setting" else "liquid"
            end
            if not v or v.mold~=item.moldId or v.phase~=phase or v.key~=key or v.state~=item.state or v.layers~=(item.layers and #item.layers) then
                if v then v.model:Destroy() end
                local display=table.clone(item);display.eggPhase=phase
                v=F.create(display);v.phase=phase;v.mold=item.moldId
                v.key,v.state,v.layers=key,item.state,item.layers and #item.layers
                v.actor=item.heldBy
                v.side=item.side or 1
                if v.actor then
                    v.model:ScaleTo(v.actor==actor and .32 or .61)
                else
                    F.target(v.model,key)
                    local base=parts[key]
                    v.model:ScaleTo(.61)
                    local top=if layout then layout.frame(key) else base.CFrame*CFrame.new(0,base.Size.Y/2,0)
                    v.at=top*CFrame.new(0,v.height*.61/2+.03,0)
                    v.model:PivotTo(v.at)
                    if item.since then
                        meters(v)
                        v.sizzle={}
                        for i=1,2 do
                            local speck=F.part(v.model,"Sizzle",top*CFrame.new(i==1 and -.65 or .65,.045,i*.47-.74),
                                .12,.055,.12,Color3.fromRGB(255,232,180))
                            table.insert(v.sizzle,speck)
                        end
                    end
                    if item.moldId then
                        local ring=F.create({definitionId="EggMold"})
                        ring.model:ScaleTo(.61)
                        ring.model:PivotTo(top*CFrame.new(0,ring.height*.61/2,0))
                        F.target(ring.model,key);ring.model.Parent=v.model
                    elseif item.layers and (if layout then layout.desc[key].kind=="grill" else key:find("/Slot")) then
                        F.part(v.model,"InsulatedBoard",top*CFrame.new(0,.03,0),1.49,.05,1.49,Color3.fromRGB(193,155,102))
                    end
                    v.model.Parent=folder
                end
                live[id]=v
            end
            if layout and not v.actor then
                local cf=layout.frame(key)*CFrame.new(0,v.height*.61/2+.03,0)
                if v.at~=cf then v.at=cf;v.placed=false end
            end
            if item.side and v.side~=item.side then
                v.side=item.side
                v.flip=time
            end
            if item.heat and catalog.ingredient(item.definitionId).seconds then
                local stage,a,b=cooking.evaluate(item,time,catalog.ingredient(item.definitionId),level)
                F.heat(v,a,b,level)
                for i,p in ipairs(v.sizzle or {}) do
                    p.Transparency=if stage=="Burnt" then 1 else .45+.53*math.sin(time*12+i*2)^2
                end
                if v.label then
                    v.label.Parent.Enabled=(guideGlow.Adornee==parts[key] or parts[key]==aimed)
                    v.label.Text=t(stage).." · "..item.side
                    for i,n in ipairs({a,b}) do
                        local bar=v.bars[i]
                        bar.Size=UDim2.fromScale(math.clamp(n/level.high,0,1),1)
                        bar.BackgroundColor3=if n>level.high then Color3.fromRGB(249,78,65)
                            elseif n>=level.low then Color3.fromRGB(99,239,141) else Color3.fromRGB(255,174,65)
                    end
                end
            end
        end
        for id,v in pairs(live) do
            if not wanted[id] then v.model:Destroy();live[id]=nil end
        end
    end
    local function firstPerson(camera)
        return camera and (players.LocalPlayer.CameraMaxZoomDistance==.5 or not camera.Focus or
            (camera.Focus.Position-camera.CFrame.Position).Magnitude<1)
    end
    local function drawGestures(time)
        if not room or fault or not workspace.CurrentCamera then return end
        motion.set(gestureState)
        motion.draw(time,workspace.CurrentCamera,firstPerson(workspace.CurrentCamera))
    end
    local function gestures(time)
        if fault then return end
        local ok,err=xpcall(drawGestures,debug.traceback,time)
        if not ok then
            fault=true;effects:ClearAllChildren()
            report("[TOAST] Optional hand animation disabled for this match: "..tostring(err))
        end
    end
    local function animate(time)
        if not room then return end
        customers.animate(room,time)
        local camera=workspace.CurrentCamera
        local close=firstPerson(camera)
        for _,v in pairs(live) do
            local cf=v.at
            local first=v.actor==actor and close
            if v.actor then
                local scale=if first then .57 else .76
                if v.scale~=scale then v.model:ScaleTo(scale);v.scale=scale end
            end
            if first then
                local cam=workspace.CurrentCamera
                if cam then
                    local ratio=math.min(1,cam.ViewportSize.X/math.max(1,cam.ViewportSize.Y))
                    cf=cam.CFrame*CFrame.new(.64*ratio,-.53,-1.98)*CFrame.Angles(.42,-.24,0)
                end
            elseif v.actor then
                local player=players:GetPlayerByUserId(tonumber(v.actor))
                local char=player and player.Character
                local palm=F.palm(char)
                if palm then cf=palm*CFrame.new(0,-.05,-.75) end
            elseif v.placed and not v.flip then continue end
            if cf then
                local angle=(v.side-1)*math.pi
                if v.flip then
                    local u=math.clamp((time-v.flip)/.27,0,1)
                    angle+=(v.side==2 and -1 or 1)*math.pi*(1-u)
                    cf=cf*CFrame.new(0,math.sin(math.pi*u)*1.35,0)
                    if u>=1 then v.flip=nil end
                end
                v.model:PivotTo(cf*CFrame.Angles(angle,0,0))
                v.placed=true
                if not v.model.Parent then v.model.Parent=folder end
            else v.model.Parent=nil end
        end
    end
    return {aim=function(part) aimed=part end,guide=function(key)
        guideGlow.Adornee=room and parts[key] or nil;guideGlow.Enabled=guideGlow.Adornee~=nil
    end,station=function(key) return room and parts[key] end,refresh=refresh,animate=animate,gestures=gestures,lookup=function(hit,point)
        if layout then return layout.lookup(hit,point) end
        local key=reverse[hit] or hit:GetAttribute("KitchenKey")
        if room and grills[hit] and point then
            -- Map gaps and the steel edge to the closest of the six real slots.
            local best=math.huge
            for i=1,6 do
                local id=grills[hit]..string.format("/Slot%02d",i)
                local at=parts[id].Position
                local delta=(at.X-point.X)^2+(at.Z-point.Z)^2
                if delta<best then best=delta;key=id end
            end
        end
        if room and key and parts[key] then return key,parts[key],hit:GetAttribute("Ticket") end
        return nil
    end}
end
