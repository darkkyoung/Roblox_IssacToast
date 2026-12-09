-- Mouse cursor in either zoom; touch selects a point, recovery uses the center reticle.
-- TouchTap excludes camera drags, processed taps exclude the thumbstick and UI.
return function(view,players,I,context,perform,ui)
    local input=game:GetService("UserInputService")
    local outline=Instance.new("Highlight")
    outline.DepthMode=Enum.HighlightDepthMode.Occluded
    outline.OutlineColor=Color3.fromRGB(255,201,86)
    outline.FillTransparency=.91
    outline.FillColor=outline.OutlineColor
    outline.Enabled=false
    outline.Parent=workspace
    local query=RaycastParams.new()
    query.FilterType=Enum.RaycastFilterType.Exclude
    local mouseAim=not input.TouchEnabled
    local function trace(point)
        local camera=workspace.CurrentCamera
        local char=players.LocalPlayer.Character
        local root=char and char:FindFirstChild("HumanoidRootPart")
        if not camera or not root then return end
        local ignore={}
        for _,p in ipairs(players:GetPlayers()) do
            if p.Character then table.insert(ignore,p.Character) end
        end
        query.FilterDescendantsInstances=ignore
        local at=point or (mouseAim and input:GetMouseLocation()) or camera.ViewportSize*.5
        local ray=camera:ViewportPointToRay(at.X,at.Y)
        local hit=workspace:Raycast(ray.Origin,ray.Direction*36,query)
        if not hit then return end
        local key,base,ticket=view.lookup(hit.Instance,hit.Position)
        if not key then return end
        local info=context(key,ticket)
        if not info then return end
        info.near=I.within(root.Position,base)
        info.part=base
        return info
    end
    local playing=false
    local function use(functionKey,point)
        if not playing or ui.blocked(point) or input:GetFocusedTextBox() then return end
        local info=trace(point)
        if info then perform(info,functionKey) end
    end
    input.InputBegan:Connect(function(event,processed)
        if processed or input:GetFocusedTextBox() or ui.blocked() then return end
        if event.KeyCode and event.KeyCode==Enum.KeyCode.V and (playing or (ui.lobby and ui.lobby())) then
            if ui.command then ui.command("Camera") end;return
        end
        if not playing then return end
        if event.KeyCode and event.KeyCode==Enum.KeyCode.Q then
            if ui.command then ui.command("Drop") end;return
        end
        local binding=if event.UserInputType==Enum.UserInputType.MouseButton1 then "Primary"
            elseif event.KeyCode==Enum.KeyCode.E then "Recover" else nil
        if binding then
            mouseAim=true
            use(binding=="Recover",if binding=="Primary" then input:GetMouseLocation() else nil)
        end
    end)
    input.TouchTap:Connect(function(points,processed)
        if not processed and #points==1 then mouseAim=false;use(false,points[1]) end
    end)
    return {use=use,update=function(active)
        playing=active
        local info=active and not ui.blocked() and trace() or nil
        outline.Enabled=info~=nil and info.near
        outline.Adornee=info and info.part or nil
        return info
    end}
end
