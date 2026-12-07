return function(player,world)
    local current,oldFov,controls
    task.spawn(function()
        local scripts=player:WaitForChild("PlayerScripts",10)
        local module=scripts and scripts:WaitForChild("PlayerModule",10)
        if module then
            local ok,value=pcall(function() return require(module):GetControls() end)
            if ok then
                controls=value
                if current then controls:Disable() end
            end
        end
    end)
    local function update(room,layout,height)
        local camera=workspace.CurrentCamera
        if not camera then return end
        if room then
            if not current then
                oldFov=camera.FieldOfView
                if controls then controls:Disable() end
            end
            current=room
            local kitchen=world[room]
            local target=kitchen.Focus.Position
            local delta=kitchen.CameraAnchor.Position-target
            local aspect=camera.ViewportSize.X/math.max(1,camera.ViewportSize.Y)
            camera.CameraType=Enum.CameraType.Scriptable
            camera.FieldOfView=57
            -- Keep the griddles in the clear region between tickets and the controls.
            local scale=math.max(1,1.18/aspect)
            local base=CFrame.lookAt(target+delta*scale,target)
            if not layout.side and layout.y>180 then
                local offset=math.clamp((height-81-layout.y)/height,0,.45)
                base=base*CFrame.Angles(-math.atan(offset*math.tan(math.rad(28.5))),0,0)
            end
            camera.CFrame=base
            camera.Focus=CFrame.new(target)
        elseif current then
            current=nil
            if controls then controls:Enable() end
            local human=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if human then camera.CameraSubject=human end
            camera.CameraType=Enum.CameraType.Custom
            camera.FieldOfView=oldFov or 70
        end
    end
    return update
end
