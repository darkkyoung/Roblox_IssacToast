-- Use native character tracking, touch orbit and occlusion in both views.
return function(player)
    local input=game:GetService("UserInputService")
    local phase,original,reader,first=nil,nil,nil,false
    return function(playing,open,toggle)
        local cam=workspace.CurrentCamera
        if not cam then return end
        if reader and (not open or not playing or reader.cam~=cam) then
            reader.cam.CameraType=reader.kind;input.MouseBehavior=reader.mouse;input.MouseIconEnabled=reader.icon;reader=nil
        end
        if not original then original={min=player.CameraMinZoomDistance or .5,max=player.CameraMaxZoomDistance or 30,
            mode=player.CameraMode,fov=cam.FieldOfView} end
        local change=phase~=playing or (toggle and not open)
        if phase~=playing then first=playing;phase=playing end
        if toggle and not open then first=not first end
        if change then
            player.CameraMode=Enum.CameraMode.Classic
            if first then
                player.CameraMinZoomDistance=.5;player.CameraMaxZoomDistance=.5
            else
                player.CameraMaxZoomDistance=playing and 11 or math.max(8,original.max)
                player.CameraMinZoomDistance=playing and 6 or 7
            end
            cam.CameraType=Enum.CameraType.Custom
            cam.FieldOfView=playing and 78 or original.fov
            input.MouseIconEnabled=true
            local human=player.Character and player.Character:FindFirstChildOfClass("Humanoid")
            if human then cam.CameraSubject=human end
        end
        if playing and open then
            reader=reader or {cam=cam,kind=cam.CameraType,icon=input.MouseIconEnabled,mouse=input.MouseBehavior}
            cam.CameraType=Enum.CameraType.Scriptable;input.MouseBehavior=Enum.MouseBehavior.Default;input.MouseIconEnabled=true
        end
        return first
    end
end
