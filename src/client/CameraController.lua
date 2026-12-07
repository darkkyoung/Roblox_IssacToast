-- During reading, release the cursor without changing zoom, player position or time.
return function(player)
    local input=game:GetService("UserInputService")
    local previous,reading
    return function(playing,open)
        local camera=workspace.CurrentCamera
        if not camera then return end
        if reading and (not playing or not open or reading.camera~=camera) then
            reading.camera.CameraType=reading.kind
            input.MouseIconEnabled=reading.icon
            input.MouseBehavior=reading.mouse
            reading=nil
        end
        if playing and not previous then
            previous={mode=player.CameraMode,fov=camera.FieldOfView,kind=camera.CameraType,
                icon=input.MouseIconEnabled,mouse=input.MouseBehavior}
            camera.CameraType=Enum.CameraType.Custom
            player.CameraMode=Enum.CameraMode.LockFirstPerson
            camera.FieldOfView=78
            local human=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if human then camera.CameraSubject=human end
            camera.CFrame=CFrame.new(camera.CFrame.Position)*CFrame.Angles(math.rad(-18),0,0)
        elseif not playing and previous then
            player.CameraMode=previous.mode
            camera.FieldOfView=previous.fov
            camera.CameraType=previous.kind
            input.MouseIconEnabled=previous.icon
            input.MouseBehavior=previous.mouse
            previous=nil
        end
        if playing and open then
            if not reading then
                reading={camera=camera,kind=camera.CameraType,icon=input.MouseIconEnabled,mouse=input.MouseBehavior}
            end
            camera.CameraType=Enum.CameraType.Scriptable
            input.MouseBehavior=Enum.MouseBehavior.Default
            input.MouseIconEnabled=true
        end
    end
end
