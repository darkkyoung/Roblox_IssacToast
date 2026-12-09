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
            previous={mode=player.CameraMode,min=player.CameraMinZoomDistance,max=player.CameraMaxZoomDistance,fov=camera.FieldOfView,kind=camera.CameraType,
                icon=input.MouseIconEnabled,mouse=input.MouseBehavior}
            camera.CameraType=Enum.CameraType.Custom
            input.MouseIconEnabled=true
            player.CameraMode=Enum.CameraMode.Classic
            player.CameraMaxZoomDistance=11
            player.CameraMinZoomDistance=7 -- let the native camera enter the kitchen in third person
            previous.releaseZoom=true
            camera.FieldOfView=78
            local human=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if human then camera.CameraSubject=human end
        elseif playing and previous and previous.releaseZoom then
            player.CameraMinZoomDistance=.5
            previous.releaseZoom=false
        elseif not playing and previous then
            player.CameraMode=previous.mode
            player.CameraMaxZoomDistance=previous.max
            player.CameraMinZoomDistance=previous.min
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
