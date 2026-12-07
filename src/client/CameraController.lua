-- Roblox PlayerModule owns mouse look, touch drag, jump, walking and respawn.
return function(player)
    local previous
    return function(playing)
        local camera=workspace.CurrentCamera
        if not camera then return end
        if playing and not previous then
            previous={mode=player.CameraMode,fov=camera.FieldOfView}
            camera.CameraType=Enum.CameraType.Custom
            player.CameraMode=Enum.CameraMode.LockFirstPerson
            camera.FieldOfView=78
            local human=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if human then camera.CameraSubject=human end
            -- Face the two griddles once, then leave look input entirely to Roblox.
            camera.CFrame=CFrame.new(camera.CFrame.Position)*CFrame.Angles(math.rad(-18),0,0)
        elseif not playing and previous then
            player.CameraMode=previous.mode
            camera.FieldOfView=previous.fov
            previous=nil
        end
    end
end
